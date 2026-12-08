import base64, hashlib, hmac, os, secrets, struct, time, threading
from datetime import datetime, timedelta, timezone
import jwt
from .config import JWT_SECRET, ACCESS_MINUTES

_N, _R, _P = 2 ** 14, 8, 1


def hash_password(password: str) -> str:
    salt = os.urandom(16)
    dk = hashlib.scrypt(password.encode(), salt=salt, n=_N, r=_R, p=_P, dklen=32)
    return "scrypt$%d$%d$%d$%s$%s" % (_N, _R, _P, salt.hex(), dk.hex())


def verify_password(password: str, stored: str) -> bool:
    try:
        _, n, r, p, salt, h = stored.split("$")
        dk = hashlib.scrypt(password.encode(), salt=bytes.fromhex(salt), n=int(n), r=int(r), p=int(p), dklen=32)
        return hmac.compare_digest(dk.hex(), h)
    except Exception:
        return False


def sha256_hex(s: str) -> str:
    return hashlib.sha256(s.encode()).hexdigest()


def new_refresh_token():
    t = secrets.token_urlsafe(48)
    return t, sha256_hex(t)


def make_token(sub: str, role: str = "user", minutes: int | None = None, typ: str = "access", extra: dict | None = None) -> str:
    exp = datetime.now(timezone.utc) + timedelta(minutes=minutes if minutes is not None else ACCESS_MINUTES)
    payload = {"sub": sub, "role": role, "typ": typ, "exp": exp}
    if extra:
        payload.update(extra)
    return jwt.encode(payload, JWT_SECRET, algorithm="HS256")


def decode_token(token: str, typ: str = "access") -> dict | None:
    try:
        data = jwt.decode(token, JWT_SECRET, algorithms=["HS256"])
        return data if data.get("typ") == typ else None
    except jwt.PyJWTError:
        return None


# ---- TOTP (RFC 6238, SHA1, 30s, 6 digits) -- stdlib only
def new_totp_secret() -> str:
    return base64.b32encode(os.urandom(10)).decode().rstrip("=")


def _hotp(secret: str, counter: int) -> str:
    key = base64.b32decode(secret + "=" * (-len(secret) % 8), casefold=True)
    h = hmac.new(key, struct.pack(">Q", counter), hashlib.sha1).digest()
    o = h[-1] & 0x0F
    code = (struct.unpack(">I", h[o:o + 4])[0] & 0x7FFFFFFF) % 1000000
    return "%06d" % code


def totp_now(secret: str, at: float | None = None) -> str:
    return _hotp(secret, int((at or time.time()) // 30))


def verify_totp(secret: str, code: str, at: float | None = None) -> bool:
    t = int((at or time.time()) // 30)
    return any(hmac.compare_digest(_hotp(secret, t + d), code.strip()) for d in (-1, 0, 1))


# ---- tiny in-memory rate limiter (per process)
class RateLimiter:
    def __init__(self):
        self.hits: dict[str, list[float]] = {}
        self.lock = threading.Lock()

    def allow(self, key: str, limit: int, window: int = 60) -> bool:
        now = time.time()
        with self.lock:
            arr = [t for t in self.hits.get(key, []) if now - t < window]
            if len(arr) >= limit:
                self.hits[key] = arr
                return False
            arr.append(now)
            self.hits[key] = arr
            return True


limiter = RateLimiter()
