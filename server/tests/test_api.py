"""API integration tests (need requirements installed): pytest tests/test_api.py
Uses ENGINE=fake so no AI model is needed. NOT executed in the authoring sandbox (FastAPI was unavailable offline)."""
import os, sys, tempfile, time, io
os.environ.update(DATA_DIR=tempfile.mkdtemp(), ENGINE="fake", ENVIRONMENT="development")
os.environ["DATABASE_URL"] = "sqlite:///" + os.path.join(os.environ["DATA_DIR"], "t.db").replace("\\", "/")
sys.path.insert(0, os.path.dirname(os.path.dirname(__file__)))
from fastapi.testclient import TestClient
from app.main import app
from app.db import SessionLocal, Base, engine
from app.models import AdminUser
from app.security import hash_password
import worker

Base.metadata.create_all(engine)
c = TestClient(app)


def auth(tok):
    return {"Authorization": f"Bearer {tok}"}


def register(email="a@b.com"):
    r = c.post("/api/auth/register", json={"email": email, "password": "password123", "name": "Ali"})
    assert r.status_code == 200, r.text
    return r.json()


def test_auth_and_rotation():
    d = register()
    assert c.get("/api/auth/me", headers=auth(d["access_token"])).json()["email"] == "a@b.com"
    assert c.post("/api/auth/register", json={"email": "a@b.com", "password": "password123", "name": "x"}).status_code == 409
    assert c.post("/api/auth/login", json={"email": "a@b.com", "password": "bad"}).status_code == 401
    r1 = c.post("/api/auth/refresh", json={"refresh_token": d["refresh_token"]})
    assert r1.status_code == 200
    assert c.post("/api/auth/refresh", json={"refresh_token": d["refresh_token"]}).status_code == 401  # rotated token reuse
    assert c.get("/api/jobs").status_code == 401


def test_job_flow_audio_deleted():
    t = register("j@b.com")["access_token"]
    r = c.post("/api/jobs/transcribe", headers=auth(t), files={"audio": ("a.m4a", io.BytesIO(b"x" * 2000))}, data={"duration_sec": "20"})
    assert r.status_code == 200, r.text
    jid = r.json()["id"]
    assert c.post("/api/jobs/transcribe", headers=auth(t), files={"audio": ("a.m4a", io.BytesIO(b"x"))}, data={"duration_sec": "5"}).status_code == 429
    assert c.post("/api/jobs/transcribe", headers=auth(register("k@b.com")["access_token"]), files={"audio": ("a", io.BytesIO(b"x"))}, data={"duration_sec": "700"}).status_code == 422
    with worker.SessionLocal() as db:
        job = worker.claim(db)
    worker.process(job.id)
    j = c.get(f"/api/jobs/{jid}", headers=auth(t)).json()
    assert j["status"] == "ready" and {s["lang"] for s in j["segments"]} == {"fa", "en"}
    assert not any(f.suffix == ".bin" for f in worker.AUDIO_DIR.iterdir())      # audio removed
    other = register("o@b.com")["access_token"]
    assert c.get(f"/api/jobs/{jid}", headers=auth(other)).status_code == 404    # not another user's job


def test_tickets_ads_update_admin():
    t = register("t@b.com")["access_token"]
    r = c.post("/api/tickets", headers=auth(t), json={"category": "bug", "subject": "Broken", "message": "details here"})
    assert r.status_code == 200
    assert c.post("/api/tickets", headers=auth(t), json={"category": "zzz", "subject": "Broken", "message": "details"}).status_code == 422
    with SessionLocal() as db:
        db.add(AdminUser(username="root", password_hash=hash_password("adminpass123")))
        db.commit()
    assert c.get("/api/admin/users", headers=auth(t)).status_code == 401       # user token cannot use admin API
    at = c.post("/api/admin/login", json={"username": "root", "password": "adminpass123"}).json()["access_token"]
    assert c.get("/api/admin/dashboard", headers=auth(at)).status_code == 200
    assert c.post("/api/admin/tickets/1/reply", headers=auth(at), json={"message": "ok"}).status_code == 200
    assert c.get("/api/tickets/1", headers=auth(t)).json()["status"] == "answered"
    assert c.get("/api/app/ads/active").json() == {"ad": None}
    assert c.get("/api/app/update/check", params={"version_code": 1}).json()["update_available"] is False
    assert c.get("/api/health").json()["status"] == "ok"
