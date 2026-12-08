import hashlib, json, os, shutil, sqlite3, subprocess, time
from datetime import datetime, timedelta, timezone
from fastapi import APIRouter, Depends, File, Form, HTTPException, Request, UploadFile
from pydantic import BaseModel
import psutil
from sqlalchemy import func
from sqlalchemy.orm import Session
from .. import settings_store
from ..config import (DATA_DIR, AUDIO_DIR, UPDATES_DIR, ADS_DIR, BACKUP_DIR, DATABASE_URL, MAX_APK_MB, ACCESS_MINUTES)
from ..db import get_db
from ..deps import current_admin, client_ip
from ..logic import sniff_image, looks_like_apk, safe_filename
from ..models import (User, UserSession, Job, Ticket, TicketMessage, Ad, AppVersion, AuditLog, AdminUser)
from ..security import verify_password, make_token, verify_totp, limiter
from .tickets import tdict

router = APIRouter(prefix="/api/admin", tags=["admin"])
BOOT = time.time()


def audit(db, admin, text):
    db.add(AuditLog(admin=admin.username, action=text[:300]))
    db.commit()


class AdminLogin(BaseModel):
    username: str
    password: str
    code: str | None = None


@router.post("/login")
def login(body: AdminLogin, request: Request, db: Session = Depends(get_db)):
    if not limiter.allow("adm:" + client_ip(request), 8, 60):
        raise HTTPException(429, "Too many attempts")
    a = db.query(AdminUser).filter(AdminUser.username == body.username.strip()).first()
    if not a or not a.is_active or not verify_password(body.password, a.password_hash):
        raise HTTPException(401, "Wrong username or password")
    if a.totp_secret:
        if not body.code:
            raise HTTPException(401, "code_required")
        if not verify_totp(a.totp_secret, body.code):
            raise HTTPException(401, "Wrong code")
    audit(db, a, "Login")
    return {"access_token": make_token(str(a.id), "admin", minutes=60), "expires_in": 3600, "username": a.username}


def _gpu():
    exe = shutil.which("nvidia-smi")
    if not exe:
        return None
    try:
        r = subprocess.run([exe, "--query-gpu=name,utilization.gpu,memory.used,memory.total", "--format=csv,noheader,nounits"],
                           capture_output=True, text=True, timeout=5)
        n, u, mu, mt = [x.strip() for x in r.stdout.strip().splitlines()[0].split(",")]
        return {"name": n, "util": int(u), "mem_used_mb": int(mu), "mem_total_mb": int(mt)}
    except Exception:
        return None


def _dir_size(p):
    return sum(f.stat().st_size for f in p.rglob("*") if f.is_file()) if p.exists() else 0


def _worker_state(db):
    hb = settings_store.get_raw(db, "worker_heartbeat", 0)
    return {"online": (time.time() - hb) < 30 if hb else False, "last_beat": hb}


@router.get("/dashboard")
def dashboard(admin=Depends(current_admin), db: Session = Depends(get_db)):
    now = datetime.now(timezone.utc)
    day = now - timedelta(hours=24)
    cnt = lambda q: q.scalar() or 0  # noqa: E731
    jobs_by = dict(db.query(Job.status, func.count(Job.id)).group_by(Job.status).all())
    series = []
    for i in range(6, -1, -1):
        a, b = (now - timedelta(days=i + 1)), (now - timedelta(days=i))
        series.append({"day": b.date().isoformat(),
                       "total": cnt(db.query(func.count(Job.id)).filter(Job.created_at >= a, Job.created_at < b)),
                       "failed": cnt(db.query(func.count(Job.id)).filter(Job.created_at >= a, Job.created_at < b, Job.status == "failed"))})
    du = psutil.disk_usage(str(DATA_DIR))
    vm = psutil.virtual_memory()
    return {
        "users_total": cnt(db.query(func.count(User.id))),
        "users_active_24h": cnt(db.query(func.count(User.id)).filter(User.last_seen >= day)),
        "users_new_7d": cnt(db.query(func.count(User.id)).filter(User.created_at >= now - timedelta(days=7))),
        "jobs_total": sum(jobs_by.values()), "jobs_done": jobs_by.get("ready", 0), "jobs_failed": jobs_by.get("failed", 0),
        "queue": jobs_by.get("queued", 0) + jobs_by.get("processing", 0) + jobs_by.get("transcribing", 0),
        "series": series,
        "cpu": psutil.cpu_percent(interval=0.2), "ram": vm.percent, "disk": du.percent, "gpu": _gpu(),
        "uptime_sec": int(time.time() - psutil.boot_time()), "worker": _worker_state(db),
    }


# ---------------- users
@router.get("/users")
def users(q: str = "", admin=Depends(current_admin), db: Session = Depends(get_db)):
    qs = db.query(User)
    if q:
        like = f"%{q}%"
        qs = qs.filter((User.email.ilike(like)) | (User.name.ilike(like)))
    out = []
    for u in qs.order_by(User.id.desc()).limit(200).all():
        out.append({"id": u.id, "name": u.name, "email": u.email, "is_active": u.is_active, "max_concurrent_jobs": u.max_concurrent_jobs,
                    "created_at": u.created_at.isoformat(), "jobs": db.query(func.count(Job.id)).filter(Job.user_id == u.id).scalar()})
    return out


class UserPatch(BaseModel):
    is_active: bool | None = None
    max_concurrent_jobs: int | None = None


@router.patch("/users/{uid}")
def patch_user(uid: int, body: UserPatch, admin=Depends(current_admin), db: Session = Depends(get_db)):
    u = db.get(User, uid)
    if not u:
        raise HTTPException(404)
    if body.is_active is not None:
        u.is_active = body.is_active
        if not body.is_active:
            db.query(UserSession).filter(UserSession.user_id == uid).update({"revoked": True})
        audit(db, admin, ("Restore " if body.is_active else "Suspend ") + u.email)
    if body.max_concurrent_jobs is not None:
        u.max_concurrent_jobs = max(1, min(5, body.max_concurrent_jobs))
        audit(db, admin, f"Set job limit {u.max_concurrent_jobs} for {u.email}")
    db.commit()
    return {"ok": True}


# ---------------- jobs
@router.get("/jobs")
def jobs(status: str = "", admin=Depends(current_admin), db: Session = Depends(get_db)):
    qs = db.query(Job)
    if status:
        qs = qs.filter(Job.status == status)
    return [{"id": j.id, "user": j.user.email, "status": j.status, "progress": j.progress, "duration_sec": j.duration_sec, "error": j.error,
             "created_at": j.created_at.isoformat()} for j in qs.order_by(Job.created_at.desc()).limit(200).all()]


@router.post("/jobs/{jid}/cancel")
def cancel_job(jid: str, admin=Depends(current_admin), db: Session = Depends(get_db)):
    j = db.get(Job, jid)
    if not j:
        raise HTTPException(404)
    if j.status in ("queued", "processing", "transcribing"):
        j.status = "cancelled"
        db.commit()
        audit(db, admin, f"Cancel job {jid[:8]}")
    return {"ok": True}


# ---------------- tickets
@router.get("/tickets")
def tickets(category: str = "", status: str = "", admin=Depends(current_admin), db: Session = Depends(get_db)):
    qs = db.query(Ticket)
    if category:
        qs = qs.filter(Ticket.category == category)
    if status:
        qs = qs.filter(Ticket.status == status)
    return [{**tdict(t), "user": t.user.name, "email": t.user.email} for t in qs.order_by(Ticket.updated_at.desc()).limit(200).all()]


@router.get("/tickets/{tid}")
def ticket(tid: int, admin=Depends(current_admin), db: Session = Depends(get_db)):
    t = db.get(Ticket, tid)
    if not t:
        raise HTTPException(404)
    return {**tdict(t, True), "user": t.user.name, "email": t.user.email, "app_version": t.app_version, "device": t.device}


class AdminReply(BaseModel):
    message: str


@router.post("/tickets/{tid}/reply")
def ticket_reply(tid: int, body: AdminReply, admin=Depends(current_admin), db: Session = Depends(get_db)):
    t = db.get(Ticket, tid)
    if not t or not body.message.strip():
        raise HTTPException(404)
    t.messages.append(TicketMessage(author="admin", body=body.message.strip()[:4000]))
    t.status = "answered"
    db.commit()
    audit(db, admin, f"Reply to ticket SN-{1000 + t.id}")
    return {"ok": True}


class StatusIn(BaseModel):
    status: str


@router.post("/tickets/{tid}/status")
def ticket_status(tid: int, body: StatusIn, admin=Depends(current_admin), db: Session = Depends(get_db)):
    t = db.get(Ticket, tid)
    if not t or body.status not in ("open", "review", "answered", "closed"):
        raise HTTPException(422)
    t.status = body.status
    db.commit()
    audit(db, admin, f"Ticket SN-{1000 + t.id} -> {body.status}")
    return {"ok": True}


# ---------------- ads
def _dt(s):
    return datetime.fromisoformat(s).replace(tzinfo=timezone.utc) if s else None


def _ad(a):
    return {"id": a.id, "title": a.title, "link": a.link, "active": a.active, "image_url": f"/api/app/ads/{a.id}/image",
            "starts_at": a.starts_at.isoformat() if a.starts_at else None, "ends_at": a.ends_at.isoformat() if a.ends_at else None}


@router.get("/ads")
def ads(admin=Depends(current_admin), db: Session = Depends(get_db)):
    return [_ad(a) for a in db.query(Ad).order_by(Ad.id.desc()).all()]


@router.post("/ads")
def create_ad(title: str = Form(...), link: str = Form(...), starts_at: str | None = Form(None), ends_at: str | None = Form(None),
              publish: bool = Form(True), image: UploadFile = File(...), admin=Depends(current_admin), db: Session = Depends(get_db)):
    if not link.startswith(("http://", "https://")):
        raise HTTPException(422, "Link must start with http:// or https://")
    data = image.file.read(2 * 1024 * 1024 + 1)
    if len(data) > 2 * 1024 * 1024:
        raise HTTPException(413, "Image must be under 2 MB")
    ext = sniff_image(data[:16])
    if not ext:
        raise HTTPException(422, "Only PNG, JPEG or WebP images")
    name = f"{int(time.time())}_{os.urandom(4).hex()}.{ext}"
    (ADS_DIR / name).write_bytes(data)
    if publish:
        db.query(Ad).update({"active": False})
    a = Ad(title=title[:120], link=link[:500], image_file=name, starts_at=_dt(starts_at), ends_at=_dt(ends_at), active=publish)
    db.add(a)
    db.commit()
    audit(db, admin, f"Create ad {title}")
    return _ad(a)


class ActiveIn(BaseModel):
    active: bool


@router.post("/ads/{aid}/active")
def ad_active(aid: int, body: ActiveIn, admin=Depends(current_admin), db: Session = Depends(get_db)):
    a = db.get(Ad, aid)
    if not a:
        raise HTTPException(404)
    if body.active:
        db.query(Ad).update({"active": False})
    a.active = body.active
    db.commit()
    audit(db, admin, f"Ad {a.title} active={body.active}")
    return _ad(a)


@router.delete("/ads/{aid}")
def del_ad(aid: int, admin=Depends(current_admin), db: Session = Depends(get_db)):
    a = db.get(Ad, aid)
    if a:
        (ADS_DIR / a.image_file).unlink(missing_ok=True)
        db.delete(a)
        db.commit()
        audit(db, admin, f"Delete ad {a.title}")
    return {"ok": True}


# ---------------- app updates
def _ver(v):
    return {"id": v.id, "version_name": v.version_name, "version_code": v.version_code, "min_supported_code": v.min_supported_code,
            "mandatory": v.mandatory, "notes": v.notes, "sha256": v.sha256, "size": v.size, "published": v.published,
            "published_at": v.published_at.isoformat() if v.published_at else None, "created_at": v.created_at.isoformat()}


@router.get("/updates")
def updates(admin=Depends(current_admin), db: Session = Depends(get_db)):
    return [_ver(v) for v in db.query(AppVersion).order_by(AppVersion.version_code.desc()).all()]


@router.post("/updates")
def upload_update(version_name: str = Form(...), version_code: int = Form(...), min_supported_code: int = Form(1),
                  mandatory: bool = Form(False), notes: str = Form(""), publish: bool = Form(False),
                  apk: UploadFile = File(...), admin=Depends(current_admin), db: Session = Depends(get_db)):
    top = db.query(func.max(AppVersion.version_code)).scalar() or 0
    if version_code <= top:
        raise HTTPException(422, f"version_code must be greater than {top}")
    tmp = UPDATES_DIR / f"tmp_{os.urandom(6).hex()}.apk"
    h, size = hashlib.sha256(), 0
    try:
        with open(tmp, "wb") as out:
            while chunk := apk.file.read(1024 * 1024):
                size += len(chunk)
                if size > MAX_APK_MB * 1024 * 1024:
                    raise HTTPException(413, "APK too large")
                h.update(chunk)
                out.write(chunk)
        if not looks_like_apk(str(tmp)):
            raise HTTPException(422, "File is not a valid APK")
        final = f"sokhannegar-{safe_filename(version_name)}-{version_code}.apk"
        os.replace(tmp, UPDATES_DIR / final)
    finally:
        tmp.unlink(missing_ok=True)
    v = AppVersion(version_name=version_name[:40], version_code=version_code, min_supported_code=min_supported_code, mandatory=mandatory,
                   notes=notes[:4000], apk_file=final, sha256=h.hexdigest(), size=size)
    db.add(v)
    db.commit()
    if publish:
        _publish(db, v)
    audit(db, admin, f"Upload version {version_name} ({version_code})")
    return _ver(v)


def _publish(db, v):
    db.query(AppVersion).update({"published": False})
    v.published, v.published_at = True, datetime.now(timezone.utc)
    db.commit()


@router.post("/updates/{vid}/publish")
def publish(vid: int, admin=Depends(current_admin), db: Session = Depends(get_db)):
    v = db.get(AppVersion, vid)
    if not v:
        raise HTTPException(404)
    _publish(db, v)
    audit(db, admin, f"Publish version {v.version_name}")
    return _ver(v)


@router.post("/updates/{vid}/unpublish")
def unpublish(vid: int, admin=Depends(current_admin), db: Session = Depends(get_db)):
    v = db.get(AppVersion, vid)
    if not v:
        raise HTTPException(404)
    v.published = False
    db.commit()
    audit(db, admin, f"Unpublish version {v.version_name}")
    return _ver(v)


@router.delete("/updates/{vid}")
def delete_update(vid: int, admin=Depends(current_admin), db: Session = Depends(get_db)):
    v = db.get(AppVersion, vid)
    if not v or v.published:
        raise HTTPException(409, "Unpublish first")
    (UPDATES_DIR / v.apk_file).unlink(missing_ok=True)
    db.delete(v)
    db.commit()
    audit(db, admin, f"Delete version {v.version_name}")
    return {"ok": True}


# ---------------- AI settings
@router.get("/ai")
def ai_get(admin=Depends(current_admin), db: Session = Depends(get_db)):
    return settings_store.get_all(db)


@router.put("/ai")
def ai_put(body: dict, admin=Depends(current_admin), db: Session = Depends(get_db)):
    rules = {"model_size": lambda v: v in ("tiny", "base", "small", "medium"), "device": lambda v: v in ("auto", "cpu", "cuda"),
             "multilingual": lambda v: isinstance(v, bool), "translation_enabled": lambda v: v is False,
             "worker_concurrency": lambda v: isinstance(v, int) and 1 <= v <= 4,
             "max_duration_sec": lambda v: isinstance(v, int) and 30 <= v <= 3600,
             "cleanup_hours": lambda v: isinstance(v, int) and 1 <= v <= 720, "max_queue": lambda v: isinstance(v, int) and 1 <= v <= 500}
    clean = {}
    for k, v in body.items():
        if k not in rules or not rules[k](v):
            raise HTTPException(422, f"Invalid value for {k}")
        clean[k] = v
    settings_store.set_many(db, clean)
    audit(db, admin, "Update AI settings: " + ", ".join(clean))
    return settings_store.get_all(db)


# ---------------- system
@router.get("/system")
def system(admin=Depends(current_admin), db: Session = Depends(get_db)):
    try:
        db.execute(__import__("sqlalchemy").text("SELECT 1"))
        dbok = True
    except Exception:
        dbok = False
    backups = sorted(BACKUP_DIR.glob("*.db"), key=lambda p: p.stat().st_mtime, reverse=True)
    return {"database": {"ok": dbok, "kind": DATABASE_URL.split(":")[0]}, "worker": _worker_state(db),
            "storage": {"audio_tmp": _dir_size(AUDIO_DIR), "updates": _dir_size(UPDATES_DIR), "ads": _dir_size(ADS_DIR), "backups": _dir_size(BACKUP_DIR)},
            "disk": psutil.disk_usage(str(DATA_DIR))._asdict(), "last_backup": backups[0].stat().st_mtime if backups else None}


@router.post("/system/backup")
def backup(admin=Depends(current_admin)):
    if not DATABASE_URL.startswith("sqlite"):
        raise HTTPException(501, "Use pg_dump (scripts/backup_database.ps1) for PostgreSQL")
    src_path = DATABASE_URL.replace("sqlite:///", "")
    dst = BACKUP_DIR / f"sokhannegar_{datetime.now().strftime('%Y%m%d_%H%M%S')}.db"
    src, out = sqlite3.connect(src_path), sqlite3.connect(dst)
    with out:
        src.backup(out)
    src.close()
    out.close()
    for old in sorted(BACKUP_DIR.glob("*.db"), key=lambda p: p.stat().st_mtime, reverse=True)[14:]:
        old.unlink(missing_ok=True)
    return {"file": dst.name}


@router.get("/audit")
def audit_list(admin=Depends(current_admin), db: Session = Depends(get_db)):
    return [{"admin": a.admin, "action": a.action, "created_at": a.created_at.isoformat()}
            for a in db.query(AuditLog).order_by(AuditLog.id.desc()).limit(200).all()]
