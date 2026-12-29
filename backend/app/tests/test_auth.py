import pyotp
from sqlalchemy import select, text

from app.core.cache import get_redis
from app.models import FraudReport, ScanRequest, User

from .conftest import PASSWORD, bearer, code_from

A = "/api/v1/auth"


def test_register_verify_login_and_profile(client, citizen):
    email, tokens = citizen()
    me = client.get("/api/v1/users/me", headers=bearer(tokens)).json()["data"]
    assert me["email"] == email and me["locale"] == "km" and me["roles"] == []
    assert client.post(f"{A}/login", json={"email": email.upper(), "password": PASSWORD}).status_code == 200


def test_registration_does_not_reveal_accounts(client, citizen, fakes):
    email, _ = citizen()
    body = {"password": PASSWORD, "accept_terms": True}
    known = client.post(f"{A}/register", json=body | {"email": email})
    new = client.post(f"{A}/register", json=body | {"email": "someone-new@example.com"})
    assert (known.status_code, known.json()) == (new.status_code, new.json())


def test_login_failures_look_the_same(client, citizen):
    email, _ = citizen()
    a = client.post(f"{A}/login", json={"email": email, "password": "wrong-password-1"})
    b = client.post(f"{A}/login", json={"email": "nobody@example.com", "password": "wrong-password-1"})
    assert a.status_code == b.status_code == 401
    assert a.json()["error"]["code"] == b.json()["error"]["code"] == "invalid_credentials"


def test_weak_password_and_validation_do_not_echo_input(client):
    r = client.post(f"{A}/register", json={"email": "x@example.com", "password": "password123", "accept_terms": True})
    assert r.json()["error"]["code"] == "weak_password"
    r = client.post(f"{A}/register", json={"email": "bad", "password": "s3cret-value", "accept_terms": True})
    assert r.status_code == 422 and "s3cret-value" not in r.text


def test_refresh_rotation_and_reuse_detection(client, citizen):
    _, t1 = citizen()
    t2 = client.post(f"{A}/refresh", json={"refresh_token": t1["refresh_token"]}).json()["data"]
    assert t2["refresh_token"] != t1["refresh_token"]
    assert client.post(f"{A}/refresh", json={"refresh_token": t1["refresh_token"]}).status_code == 401
    # Reuse ends the whole chain, including the newest tokens.
    assert client.post(f"{A}/refresh", json={"refresh_token": t2["refresh_token"]}).status_code == 401
    assert client.get("/api/v1/users/me", headers=bearer(t2)).status_code == 401


def test_logout_revokes_immediately(client, citizen):
    _, t = citizen()
    assert client.post(f"{A}/logout", headers=bearer(t)).status_code == 200
    assert client.get("/api/v1/users/me", headers=bearer(t)).status_code == 401


def test_password_reset_ends_sessions(client, citizen, fakes):
    email, t = citizen()
    client.post(f"{A}/forgot-password", json={"email": email})
    code = code_from(fakes.outbox, email)
    new = "another-long-passphrase"
    wrong = "000000" if code != "000000" else "111111"
    assert client.post(f"{A}/reset-password", json={"email": email, "code": wrong, "new_password": new}).status_code == 400
    assert client.post(f"{A}/reset-password", json={"email": email, "code": code, "new_password": new}).status_code == 200
    assert client.post(f"{A}/reset-password", json={"email": email, "code": code, "new_password": new}).status_code == 400
    assert client.get("/api/v1/users/me", headers=bearer(t)).status_code == 401
    assert client.post(f"{A}/login", json={"email": email, "password": new}).status_code == 200


def test_code_attempts_are_limited(client, citizen, fakes):
    email, _ = citizen()
    client.post(f"{A}/forgot-password", json={"email": email})
    code = code_from(fakes.outbox, email)
    wrong = "000000" if code != "000000" else "111111"
    for _ in range(5):
        client.post(f"{A}/reset-password", json={"email": email, "code": wrong, "new_password": "another-long-pass"})
    assert client.post(f"{A}/reset-password", json={"email": email, "code": code, "new_password": "another-long-pass"}).status_code == 400


def test_login_rate_limit(client):
    codes = [client.post(f"{A}/login", json={"email": "a@example.com", "password": "x"}).status_code for _ in range(12)]
    assert codes[-1] == 429


def test_mfa_enrolment_and_replay(client, citizen):
    email, t = citizen()
    secret = client.post(f"{A}/mfa/setup", headers=bearer(t)).json()["data"]["secret"]
    code = pyotp.TOTP(secret).now()
    assert client.post(f"{A}/mfa/enable", json={"code": code}, headers=bearer(t)).status_code == 200
    r = client.post(f"{A}/login", json={"email": email, "password": PASSWORD})
    assert r.json()["error"]["code"] == "mfa_required"
    r = client.post(f"{A}/login", json={"email": email, "password": PASSWORD, "totp_code": code})
    assert r.json()["error"]["code"] == "invalid_mfa_code"  # already used


def test_social_login_needs_configuration(client):
    assert client.post(f"{A}/social/google", json={"id_token": "x"}).status_code == 503


def test_account_deletion(client, citizen, db):
    email, t = citizen()
    client.post("/api/v1/scan/url", json={"url": "https://example.com"}, headers=bearer(t))
    import json
    r = client.post("/api/v1/reports", headers=bearer(t), data={"report": json.dumps(
        {"category": "other", "description": "Synthetic report used for a test", "contact": "012 000 000"})})
    tracking = r.json()["data"]["tracking_id"]
    uid = db.scalar(select(User.id).where(User.email == email))
    assert client.request("DELETE", "/api/v1/users/me", json={"confirm": "DELETE", "password": "nope"}, headers=bearer(t)).status_code == 403
    assert client.request("DELETE", "/api/v1/users/me", json={"confirm": "DELETE", "password": PASSWORD}, headers=bearer(t)).status_code == 200
    db.expire_all()
    assert db.get(User, uid) is None
    assert not db.scalars(select(ScanRequest).where(ScanRequest.user_id == uid)).all()
    report = db.scalars(select(FraudReport).where(FraudReport.tracking_id == tracking)).one()
    assert report.user_id is None and report.contact is None
    assert client.get("/api/v1/users/me", headers=bearer(t)).status_code == 401


def test_sensitive_columns_are_encrypted(client, db):
    import json
    client.post("/api/v1/reports", data={"report": json.dumps({"category": "other", "description": "PLAINTEXT-MARKER in a report"})})
    raw = db.execute(text("select description from fraud_reports order by created_at desc limit 1")).scalar()
    assert b"PLAINTEXT-MARKER" not in bytes(raw)


def test_audit_log_is_append_only(client, citizen, db):
    import pytest
    from sqlalchemy.exc import DBAPIError
    citizen()
    with pytest.raises(DBAPIError):
        db.execute(text("update audit_logs set action = 'x'"))
    db.rollback()


def test_rate_limiter_fails_closed_for_auth(client, monkeypatch):
    import redis

    from app.security import ratelimit

    class Down:
        def pipeline(self):
            raise redis.ConnectionError
    monkeypatch.setattr(ratelimit, "get_redis", lambda: Down())
    assert client.post(f"{A}/login", json={"email": "a@example.com", "password": "x"}).status_code == 503
    assert client.post("/api/v1/scan/message", json={"text": "hello there friend"}).status_code == 200
    get_redis()
