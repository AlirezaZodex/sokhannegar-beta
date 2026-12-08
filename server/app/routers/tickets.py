from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session
from ..db import get_db
from ..deps import current_user
from ..models import Ticket, TicketMessage, User

router = APIRouter(prefix="/api/tickets", tags=["tickets"])
CATEGORIES = {"bug", "q", "ad", "idea", "acc", "vid"}


class NewTicket(BaseModel):
    category: str
    subject: str = Field(min_length=3, max_length=120)
    message: str = Field(min_length=3, max_length=4000)
    priority: str = "mid"
    app_version: str = Field(default="", max_length=40)
    device: str = Field(default="", max_length=120)


class Reply(BaseModel):
    message: str = Field(min_length=1, max_length=4000)


def tdict(t: Ticket, full=False):
    d = {"id": t.id, "code": f"SN-{1000 + t.id}", "category": t.category, "subject": t.subject, "priority": t.priority,
         "status": t.status, "created_at": t.created_at.isoformat(), "updated_at": t.updated_at.isoformat()}
    if full:
        d["messages"] = [{"author": m.author, "body": m.body, "created_at": m.created_at.isoformat()} for m in t.messages]
    return d


def _own(db, user, tid) -> Ticket:
    t = db.get(Ticket, tid)
    if not t or t.user_id != user.id:
        raise HTTPException(404, "Ticket not found")
    return t


@router.post("")
def create(body: NewTicket, user: User = Depends(current_user), db: Session = Depends(get_db)):
    if body.category not in CATEGORIES or body.priority not in ("low", "mid", "high"):
        raise HTTPException(422, "Invalid category or priority")
    if db.query(Ticket).filter(Ticket.user_id == user.id, Ticket.status != "closed").count() >= 10:
        raise HTTPException(429, "Too many open tickets")
    t = Ticket(user_id=user.id, category=body.category, subject=body.subject.strip(), priority=body.priority,
               app_version=body.app_version, device=body.device)
    t.messages.append(TicketMessage(author="user", body=body.message.strip()))
    db.add(t)
    db.commit()
    return tdict(t, True)


@router.get("")
def mine(user: User = Depends(current_user), db: Session = Depends(get_db)):
    rows = db.query(Ticket).filter(Ticket.user_id == user.id).order_by(Ticket.updated_at.desc()).all()
    return [tdict(t) for t in rows]


@router.get("/{tid}")
def one(tid: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return tdict(_own(db, user, tid), True)


@router.post("/{tid}/reply")
def reply(tid: int, body: Reply, user: User = Depends(current_user), db: Session = Depends(get_db)):
    t = _own(db, user, tid)
    if t.status == "closed":
        raise HTTPException(409, "Ticket is closed")
    t.messages.append(TicketMessage(author="user", body=body.message.strip()))
    t.status = "open"
    db.commit()
    return tdict(t, True)


@router.post("/{tid}/close")
def close(tid: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    t = _own(db, user, tid)
    t.status = "closed"
    db.commit()
    return tdict(t)
