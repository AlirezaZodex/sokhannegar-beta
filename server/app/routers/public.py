from datetime import datetime, timezone
from fastapi import APIRouter, Depends, HTTPException, Query
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session
from .. import SERVER_VERSION, APP_NAME
from ..config import UPDATES_DIR, ADS_DIR
from ..db import get_db
from ..logic import update_info
from ..models import AppVersion, Ad
from ..security import make_token, decode_token

router = APIRouter(tags=["public"])


@router.get("/api/health")
def health(db: Session = Depends(get_db)):
    db.execute(__import__("sqlalchemy").text("SELECT 1"))
    return {"status": "ok", "name": APP_NAME, "version": SERVER_VERSION}


def _latest(db):
    return db.query(AppVersion).filter(AppVersion.published == True).order_by(AppVersion.version_code.desc()).first()  # noqa: E712


def _vdict(v: AppVersion):
    t = make_token("apk", "apk", minutes=30, typ="apk", extra={"v": v.id})
    return {"version_name": v.version_name, "version_code": v.version_code, "minimum_supported_version": v.min_supported_code,
            "release_notes": v.notes, "apk_url": f"/api/app/update/download/{v.id}?t={t}", "apk_sha256": v.sha256,
            "size": v.size, "published_at": v.published_at.isoformat() if v.published_at else None}


@router.get("/api/app/update/latest")
def latest(db: Session = Depends(get_db)):
    v = _latest(db)
    if not v:
        raise HTTPException(404, "No release")
    return {**_vdict(v), "mandatory": v.mandatory}


@router.get("/api/app/update/check")
def check(version_code: int = Query(..., ge=0), db: Session = Depends(get_db)):
    v = _latest(db)
    if not v:
        return {"update_available": False, "mandatory": False}
    flags = update_info({"version_code": v.version_code, "min_supported_code": v.min_supported_code, "mandatory": v.mandatory}, version_code)
    return {**flags, **(_vdict(v) if flags["update_available"] else {})}


@router.get("/api/app/update/download/{vid}")
def download(vid: int, t: str, db: Session = Depends(get_db)):
    data = decode_token(t, "apk")
    v = db.get(AppVersion, vid)
    if not data or data.get("v") != vid or not v or not v.published:
        raise HTTPException(403, "Invalid or expired link")
    path = UPDATES_DIR / v.apk_file
    if not path.exists():
        raise HTTPException(404, "File missing")
    return FileResponse(path, media_type="application/vnd.android.package-archive", filename=f"SokhanNegar-{v.version_name}.apk")


def _active_ad(db):
    now = datetime.now(timezone.utc)
    for a in db.query(Ad).filter(Ad.active == True).order_by(Ad.id.desc()).all():  # noqa: E712
        s = a.starts_at.replace(tzinfo=timezone.utc) if a.starts_at else None
        e = a.ends_at.replace(tzinfo=timezone.utc) if a.ends_at else None
        if (not s or s <= now) and (not e or e >= now):
            return a
    return None


@router.get("/api/app/ads/active")
def active_ad(db: Session = Depends(get_db)):
    a = _active_ad(db)
    if not a:
        return {"ad": None}
    return {"ad": {"id": a.id, "title": a.title, "link": a.link, "image_url": f"/api/app/ads/{a.id}/image"}}


@router.get("/api/app/ads/{aid}/image")
def ad_image(aid: int, db: Session = Depends(get_db)):
    a = db.get(Ad, aid)
    if not a or not (ADS_DIR / a.image_file).exists():
        raise HTTPException(404)
    return FileResponse(ADS_DIR / a.image_file, headers={"Cache-Control": "public, max-age=300"})
