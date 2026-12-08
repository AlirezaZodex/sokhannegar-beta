import os, secrets
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def _load_env():
    p = ROOT / ".env"
    if p.exists():
        for line in p.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            os.environ.setdefault(k.strip(), v.strip().strip('"'))


_load_env()


def env(key, default=None):
    return os.environ.get(key, default)


ENVIRONMENT = env("ENVIRONMENT", "development")
DATA_DIR = Path(env("DATA_DIR", str(ROOT / "data")))
AUDIO_DIR = DATA_DIR / "audio"
UPDATES_DIR = DATA_DIR / "updates"
ADS_DIR = DATA_DIR / "ads"
BACKUP_DIR = DATA_DIR / "backups"
MODELS_DIR = Path(env("MODELS_DIR", str(ROOT / "models")))
LOG_DIR = ROOT / "logs"
for _d in (AUDIO_DIR, UPDATES_DIR, ADS_DIR, BACKUP_DIR, MODELS_DIR, LOG_DIR):
    _d.mkdir(parents=True, exist_ok=True)

DATABASE_URL = env("DATABASE_URL") or f"sqlite:///{(DATA_DIR / 'sokhannegar.db').as_posix()}"

JWT_SECRET = env("JWT_SECRET")
if not JWT_SECRET or JWT_SECRET == "__GENERATED__":
    if ENVIRONMENT == "production":
        raise RuntimeError("JWT_SECRET is not set. Run scripts/setup_environment.ps1")
    JWT_SECRET = secrets.token_urlsafe(48)  # dev only: tokens die on restart

ACCESS_MINUTES = int(env("ACCESS_MINUTES", "30"))
REFRESH_DAYS = int(env("REFRESH_DAYS", "30"))
MAX_DURATION_SEC = int(env("MAX_DURATION_SEC", "600"))  # 10 minutes (beta)
MAX_AUDIO_MB = int(env("MAX_AUDIO_MB", "40"))
MAX_QUEUE = int(env("MAX_QUEUE", "50"))
MAX_APK_MB = int(env("MAX_APK_MB", "200"))
ENGINE = env("ENGINE", "whisper")
MODEL_SIZE = env("MODEL_SIZE", "small")
PUBLIC_BASE_URL = env("PUBLIC_BASE_URL", "")
