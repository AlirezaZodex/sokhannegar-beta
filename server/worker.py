"""Background worker: claims queued jobs, transcribes the (temporary) audio, ALWAYS deletes the audio, stores only subtitle text."""
import json, logging, os, signal, threading, time
from datetime import datetime, timedelta, timezone
from logging.handlers import RotatingFileHandler
from sqlalchemy import update
from app import settings_store
from app.config import ENGINE, LOG_DIR, AUDIO_DIR
from app.db import Base, engine, SessionLocal
from app.engine import make_engine
from app.models import Job, UserSession

h = RotatingFileHandler(LOG_DIR / "worker.log", maxBytes=5_000_000, backupCount=5, encoding="utf-8")
h.setFormatter(logging.Formatter("%(asctime)s %(levelname)s %(message)s"))
logging.basicConfig(level=logging.INFO, handlers=[h, logging.StreamHandler()])
log = logging.getLogger("worker")
STOP = threading.Event()
eng = make_engine(ENGINE)


def utcnow():
    return datetime.now(timezone.utc)


def claim(db):
    row = db.query(Job).filter(Job.status == "queued").order_by(Job.created_at).first()
    if not row:
        return None
    res = db.execute(update(Job).where(Job.id == row.id, Job.status == "queued").values(status="processing", started_at=utcnow(), attempts=Job.attempts + 1))
    db.commit()
    return db.get(Job, row.id) if res.rowcount == 1 else None


def is_cancelled(job_id):
    with SessionLocal() as s:
        j = s.get(Job, job_id)
        return (not j) or j.status == "cancelled"


def process(job_id):
    with SessionLocal() as db:
        job = db.get(Job, job_id)
        path, dur, lang = job.audio_path, job.duration_sec, job.language_hint
        cfg = settings_store.get_all(db)
        job.status = "transcribing"
        db.commit()
    last = [0.0]

    def prog(p):
        if time.time() - last[0] < 1:
            return
        last[0] = time.time()
        with SessionLocal() as s:
            s.query(Job).filter(Job.id == job_id, Job.status == "transcribing").update({"progress": min(99, p)})
            s.commit()

    try:
        segs = eng.transcribe(path, dur, cfg, lang, prog, lambda: is_cancelled(job_id))
        with SessionLocal() as db:
            job = db.get(Job, job_id)
            if segs is None or job.status == "cancelled":
                job.status = "cancelled"
            elif not segs:
                job.status, job.error = "failed", "No speech detected"
            else:
                job.status, job.progress, job.result_json = "ready", 100, json.dumps(segs, ensure_ascii=False)
            job.finished_at = utcnow()
            db.commit()
    except Exception as e:  # noqa
        log.exception("job %s failed", job_id)
        with SessionLocal() as db:
            job = db.get(Job, job_id)
            job.status, job.error, job.finished_at = "failed", str(e)[:300], utcnow()
            db.commit()
    finally:
        # privacy: audio never stays on the server
        try:
            if path and os.path.exists(path):
                os.remove(path)
        except OSError:
            log.warning("could not delete %s", path)
        with SessionLocal() as db:
            db.query(Job).filter(Job.id == job_id).update({"audio_path": None})
            db.commit()


def cleanup():
    with SessionLocal() as db:
        cfg = settings_store.get_all(db)
        now = utcnow()
        hours = int(cfg["cleanup_hours"])
        # results: delete text 1h after delivery or `cleanup_hours` after finish
        for j in db.query(Job).filter(Job.result_json.isnot(None)).all():
            fin = (j.finished_at or j.created_at).replace(tzinfo=timezone.utc)
            dl = j.delivered_at.replace(tzinfo=timezone.utc) if j.delivered_at else None
            if (dl and now - dl > timedelta(hours=1)) or now - fin > timedelta(hours=hours):
                j.result_json = None
        db.query(UserSession).filter(UserSession.expires_at < now - timedelta(days=1)).delete()
        db.commit()
    # orphan audio files (crash leftovers) older than 2h
    for f in AUDIO_DIR.glob("*.bin"):
        with SessionLocal() as db:
            active = db.query(Job).filter(Job.audio_path == str(f), Job.status.in_(("queued", "processing", "transcribing"))).first()
        if not active and time.time() - f.stat().st_mtime > 7200:
            f.unlink(missing_ok=True)


def recover():
    """After a crash/restart: jobs left in 'processing' go back to queue if audio still exists (max 2 attempts), else fail."""
    with SessionLocal() as db:
        for j in db.query(Job).filter(Job.status.in_(("processing", "transcribing"))).all():
            if j.audio_path and os.path.exists(j.audio_path) and j.attempts < 2:
                j.status = "queued"
            else:
                j.status, j.error = "failed", "Interrupted by server restart"
        db.commit()


def main():
    Base.metadata.create_all(engine)
    recover()
    signal.signal(signal.SIGINT, lambda *_: STOP.set())
    signal.signal(signal.SIGTERM, lambda *_: STOP.set())
    log.info("worker started (engine=%s)", ENGINE)
    running: dict[str, threading.Thread] = {}
    last_clean = 0
    while not STOP.is_set():
        with SessionLocal() as db:
            settings_store.put_raw(db, "worker_heartbeat", time.time())
            limit = int(settings_store.get_all(db)["worker_concurrency"])
            for k in [k for k, t in running.items() if not t.is_alive()]:
                running.pop(k)
            while len(running) < limit:
                job = claim(db)
                if not job:
                    break
                t = threading.Thread(target=process, args=(job.id,), daemon=True)
                running[job.id] = t
                t.start()
        if time.time() - last_clean > 600:
            cleanup()
            last_clean = time.time()
        STOP.wait(2)
    for t in running.values():
        t.join(timeout=30)
    log.info("worker stopped")


if __name__ == "__main__":
    main()
