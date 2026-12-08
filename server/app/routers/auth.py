import re
from datetime import datetime, timedelta, timezone
from fastapi import APIRouter, Depends, HTTPException, Request
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session
from ..db import get_db
from ..models import User, UserSession
from ..security import hash_password, verify_password, make_token, new_refresh_token, sha256_hex, limiter
from ..config import ACCESS_MINUTES, REFRESH_DAYS
from ..deps import current_user, client_ip

router = APIRouter(prefix="/api/auth", tags=["auth"])
EMAIL = re.compile(r"^[^@\s]{1,64}@[^@\s]+\.[^@\s]{2,}$")


class RegisterIn(BaseModel):
    email: str = Field(max_length=190)
    password: str = Field(min_length=8, max_length=128)
    name: str = Field(min_length=1, max_length=80)
    device: str = Field(default="", max_length=120)


class LoginIn(BaseModel):
    email: str
    password: str
    device: str = Field(default="", max_length=120)


class RefreshIn(BaseModel):
    refresh_token: str


class ProfileIn(BaseModel):
    name: str = Field(min_length=1, max_length=80)


def _issue(db: Session, user: User, device: str = ""):
    raw, h = new_refresh_token()
    db.add(UserSession(user_id=user.id, token_hash=h, device=device,
                       expires_at=datetime.now(timezone.utc) + timedelta(days=REFRESH_DAYS)))
    db.commit()
    return {"access_token": make_token(str(user.id), "user"), "refresh_token": raw,
            "expires_in": ACCESS_MINUTES * 60,
            "user": {"id": user.id, "name": user.name, "email": user.email}}


@router.post("/register")
def register(body: RegisterIn, request: Request, db: Session = Depends(get_db)):
    if not limiter.allow("reg:" + client_ip(request), 5, 300):
        raise HTTPException(429, "Too many attempts")
    email = body.email.strip().lower()
    if not EMAIL.match(email):
        raise HTTPException(422, "Invalid email")
    if db.query(User).filter(User.email == email).first():
        raise HTTPException(409, "Email already registered")
    user = User(email=email, name=body.name.strip(), password_hash=hash_password(body.password))
    db.add(user)
    db.commit()
    return _issue(db, user, body.device)


@router.post("/login")
def login(body: LoginIn, request: Request, db: Session = Depends(get_db)):
    if not limiter.allow("login:" + client_ip(request), 10, 60):
        raise HTTPException(429, "Too many attempts")
    user = db.query(User).filter(User.email == body.email.strip().lower()).first()
    if not user or not verify_password(body.password, user.password_hash):
        raise HTTPException(401, "Wrong email or password")
    if not user.is_active:
        raise HTTPException(403, "Account suspended")
    return _issue(db, user, body.device)


@router.post("/refresh")
def refresh(body: RefreshIn, db: Session = Depends(get_db)):
    s = db.query(UserSession).filter(UserSession.token_hash == sha256_hex(body.refresh_token)).first()
    now = datetime.now(timezone.utc)
    if not s or s.revoked or s.expires_at.replace(tzinfo=timezone.utc) < now:
        # reuse of a rotated token => revoke all sessions of that user (theft signal)
        if s:
            db.query(UserSession).filter(UserSession.user_id == s.user_id).update({"revoked": True})
            db.commit()
        raise HTTPException(401, "Invalid refresh token")
    user = db.get(User, s.user_id)
    if not user or not user.is_active:
        raise HTTPException(401, "Invalid refresh token")
    s.revoked = True  # rotation
    db.commit()
    return _issue(db, user, s.device)


@router.post("/logout")
def logout(body: RefreshIn, db: Session = Depends(get_db)):
    s = db.query(UserSession).filter(UserSession.token_hash == sha256_hex(body.refresh_token)).first()
    if s:
        s.revoked = True
        db.commit()
    return {"ok": True}


@router.get("/me")
def me(user: User = Depends(current_user)):
    return {"id": user.id, "name": user.name, "email": user.email, "created_at": user.created_at.isoformat()}


@router.put("/me")
def update_me(body: ProfileIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    user.name = body.name.strip()
    db.commit()
    return {"id": user.id, "name": user.name, "email": user.email}
