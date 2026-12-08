from datetime import datetime, timezone
from fastapi import Depends, HTTPException, Request
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.orm import Session
from .db import get_db
from .models import User, AdminUser
from .security import decode_token

bearer = HTTPBearer(auto_error=False)


def current_user(cred: HTTPAuthorizationCredentials | None = Depends(bearer), db: Session = Depends(get_db)) -> User:
    data = decode_token(cred.credentials) if cred else None
    if not data or data.get("role") != "user":
        raise HTTPException(401, "Not authenticated")
    user = db.get(User, int(data["sub"]))
    if not user:
        raise HTTPException(401, "Not authenticated")
    if not user.is_active:
        raise HTTPException(403, "Account suspended")
    user.last_seen = datetime.now(timezone.utc)
    db.commit()
    return user


def current_admin(cred: HTTPAuthorizationCredentials | None = Depends(bearer), db: Session = Depends(get_db)) -> AdminUser:
    data = decode_token(cred.credentials) if cred else None
    if not data or data.get("role") != "admin":
        raise HTTPException(401, "Not authenticated")
    admin = db.get(AdminUser, int(data["sub"]))
    if not admin or not admin.is_active:
        raise HTTPException(401, "Not authenticated")
    return admin


def client_ip(request: Request) -> str:
    return request.client.host if request.client else "?"
