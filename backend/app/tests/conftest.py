import re
import uuid

import pyotp
import pytest
from alembic import command
from alembic.config import Config
from fastapi.testclient import TestClient
from sqlalchemy import select, text

from app.core.cache import get_redis
from app.core.database import SessionLocal, engine
from app.integrations import mailer, storage
from app.main import app
from app.models import Role, User
from app.models.mixins import utcnow
from app.security.passwords import hash_password
from app.seed.run import run
from app.workers.celery_app import celery

PASSWORD = "river-lamp-mango-train"


@pytest.fixture(scope="session", autouse=True)
def database():
    with engine.begin() as c:
        c.execute(text("DROP SCHEMA public CASCADE; CREATE SCHEMA public"))
    command.upgrade(Config("alembic.ini"), "head")
    with SessionLocal() as db:
        run(db)
        run(db)  # seeding twice must be harmless
        db.commit()


@pytest.fixture(autouse=True)
def fakes(monkeypatch):
    celery.conf.update(task_always_eager=True, task_store_eager_result=False)
    get_redis().flushdb()
    objects = {}
    monkeypatch.setattr(storage, "put", lambda b, d: objects.setdefault((b, k := uuid.uuid4().hex), d) and k)
    monkeypatch.setattr(storage, "get", lambda b, k: objects[(b, k)])
    monkeypatch.setattr(storage, "delete", lambda b, k: objects.pop((b, k), None))
    monkeypatch.setattr(storage, "ensure_buckets", lambda: None)
    outbox = []
    monkeypatch.setattr(mailer, "send", lambda to, s, b: outbox.append((to, b)) or True)
    return type("Fakes", (), {"objects": objects, "outbox": outbox})


@pytest.fixture
def client():
    with TestClient(app) as c:
        yield c


@pytest.fixture
def db():
    with SessionLocal() as s:
        yield s


def bearer(tokens):
    return {"Authorization": f"Bearer {tokens['access_token']}"}


def code_from(outbox, email):
    return re.search(r"\b(\d{6})\b", [b for to, b in outbox if to == email][-1]).group(1)


@pytest.fixture
def citizen(client, fakes):
    def make():
        email = f"u{uuid.uuid4().hex[:10]}@example.com"
        r = client.post("/api/v1/auth/register", json={"email": email, "password": PASSWORD, "display_name": "Test",
                                                       "accept_terms": True})
        assert r.status_code == 202, r.text
        r = client.post("/api/v1/auth/verify-email", json={"email": email, "code": code_from(fakes.outbox, email)})
        assert r.status_code == 200, r.text
        get_redis().flushdb()
        return email, r.json()["data"]
    return make


@pytest.fixture
def staff(client):
    """Creates a staff member and signs in with a real TOTP code."""
    def make(role):
        email, secret = f"{role}{uuid.uuid4().hex[:8]}@example.com", pyotp.random_base32()
        with SessionLocal() as s:
            s.add(User(email=email, password_hash=hash_password(PASSWORD), email_verified_at=utcnow(), mfa_secret=secret,
                       mfa_enabled=True, roles=[s.scalars(select(Role).where(Role.name == role)).one()]))
            s.commit()
        r = client.post("/api/v1/auth/login", json={"email": email, "password": PASSWORD,
                                                    "totp_code": pyotp.TOTP(secret).now()})
        assert r.status_code == 200, r.text
        get_redis().flushdb()
        return bearer(r.json()["data"])
    return make
