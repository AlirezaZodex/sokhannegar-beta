import json
from sqlalchemy.orm import Session
from .models import Setting
from .config import MODEL_SIZE, MAX_DURATION_SEC

DEFAULTS = {
    "model_size": MODEL_SIZE,          # tiny | base | small | medium
    "device": "auto",                  # auto | cpu | cuda
    "multilingual": True,              # per-sentence language detection (FA + EN)
    "translation_enabled": False,      # not implemented in beta
    "worker_concurrency": 2,
    "max_duration_sec": MAX_DURATION_SEC,
    "cleanup_hours": 24,
    "max_queue": 50,
}


def get_all(db: Session) -> dict:
    out = dict(DEFAULTS)
    for s in db.query(Setting).all():
        try:
            out[s.key] = json.loads(s.value)
        except Exception:
            pass
    return out


def set_many(db: Session, values: dict):
    for k, v in values.items():
        if k not in DEFAULTS:
            continue
        row = db.get(Setting, k)
        if row:
            row.value = json.dumps(v)
        else:
            db.add(Setting(key=k, value=json.dumps(v)))
    db.commit()


def put_raw(db: Session, key: str, value):
    row = db.get(Setting, key)
    if row:
        row.value = json.dumps(value)
    else:
        db.add(Setting(key=key, value=json.dumps(value)))
    db.commit()


def get_raw(db: Session, key: str, default=None):
    row = db.get(Setting, key)
    return json.loads(row.value) if row else default
