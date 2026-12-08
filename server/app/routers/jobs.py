import json, shutil, subprocess
from datetime import datetime, timezone
from fastapi import APIRouter, Depends, File, Form, HTTPException, Request, UploadFile
from sqlalchemy.orm import Session
from ..config import AUDIO_DIR, MAX_AUDIO_MB, ENGINE
from ..db import get_db
from ..deps import current_user, client_ip
from ..models import Job, User, uid
from ..security import limiter
from .. import settings_store

router = APIRouter(prefix="/api/jobs", tags=["jobs"])
ACTIVE = ("queued", "processing", "transcribing")


def probe(path: str):
    """Return (duration_sec, has_audio) using ffprobe. Raises ValueError if unreadable."""
    exe = shutil.which("ffprobe")
    if not exe:
        raise RuntimeError("ffprobe not installed")
    r = subprocess.run([exe, "-v", "error", "-show_entries", "format=duration:stream=codec_type", "-of", "json", path],
                       capture_output=True, text=True, timeout=30)
    if r.returncode != 0:
        raise ValueError("unreadable media")
    info = json.loads(r.stdout or "{}")
    has_audio = any(s.get("codec_type") == "audio" for s in info.get("streams", []))
    return float(info.get("format", {}).get("duration", 0) or 0), has_audio


def job_dict(j: Job, with_result=False):
    d = {"id": j.id, "status": j.status, "progress": j.progress, "duration_sec": j.duration_sec,
         "error": j.error, "created_at": j.created_at.isoformat()}
    if with_result and j.status == "ready" and j.result_json:
        d["segments"] = json.loads(j.result_json)
    return d


@router.post("/transcribe")
def create_job(request: Request, audio: UploadFile = File(...), duration_sec: float = Form(...),
               language: str | None = Form(None), user: User = Depends(current_user), db: Session = Depends(get_db)):
    if not limiter.allow(f"up:{user.id}", 10, 60):
        raise HTTPException(429, "Too many uploads")
    cfg = settings_store.get_all(db)
    max_dur = int(cfg["max_duration_sec"])
    if duration_sec > max_dur + 2:
        raise HTTPException(422, "Video duration must not exceed %d minutes." % (max_dur // 60))
    if db.query(Job).filter(Job.status.in_(ACTIVE)).count() >= int(cfg["max_queue"]):
        raise HTTPException(503, "Server is busy, try again later")
    if db.query(Job).filter(Job.user_id == user.id, Job.status.in_(ACTIVE)).count() >= user.max_concurrent_jobs:
        raise HTTPException(429, "You already have a job in progress")
    if language not in (None, "", "fa", "en"):
        raise HTTPException(422, "Unsupported language")
    job_id = uid()
    path = AUDIO_DIR / f"{job_id}.bin"
    limit = MAX_AUDIO_MB * 1024 * 1024
    size = 0
    try:
        with open(path, "wb") as out:
            while chunk := audio.file.read(1024 * 1024):
                size += len(chunk)
                if size > limit:
                    raise HTTPException(413, "Audio file too large")
                out.write(chunk)
        if size == 0:
            raise HTTPException(422, "Empty file")
        if ENGINE != "fake":
            try:
                dur, has_audio = probe(str(path))
            except ValueError:
                raise HTTPException(422, "Unreadable or malformed media")
            if not has_audio:
                raise HTTPException(422, "No audio track found")
            if dur > max_dur + 2:
                raise HTTPException(422, "Video duration must not exceed %d minutes." % (max_dur // 60))
            duration_sec = dur
    except Exception:
        path.unlink(missing_ok=True)
        raise
    job = Job(id=job_id, user_id=user.id, status="queued", duration_sec=duration_sec,
              language_hint=language or None, audio_path=str(path))
    db.add(job)
    db.commit()
    return job_dict(job)


def _own(db, user, job_id) -> Job:
    j = db.get(Job, job_id)
    if not j or j.user_id != user.id:
        raise HTTPException(404, "Job not found")
    return j


@router.get("")
def my_jobs(user: User = Depends(current_user), db: Session = Depends(get_db)):
    rows = db.query(Job).filter(Job.user_id == user.id).order_by(Job.created_at.desc()).limit(20).all()
    return [job_dict(j) for j in rows]


@router.get("/{job_id}")
def get_job(job_id: str, user: User = Depends(current_user), db: Session = Depends(get_db)):
    j = _own(db, user, job_id)
    d = job_dict(j, with_result=True)
    if j.status == "ready" and not j.delivered_at:
        j.delivered_at = datetime.now(timezone.utc)
        db.commit()
    return d


@router.post("/{job_id}/cancel")
def cancel(job_id: str, user: User = Depends(current_user), db: Session = Depends(get_db)):
    j = _own(db, user, job_id)
    if j.status in ACTIVE:
        j.status = "cancelled"
        db.commit()
    return job_dict(j)
