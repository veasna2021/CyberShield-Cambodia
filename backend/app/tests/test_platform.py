import json
import uuid

import pytest
from sqlalchemy import select

from app.integrations import feeds, push
from app.models import (
    Course,
    Device,
    FraudReport,
    Notification,
    Organization,
    OrganizationMember,
    ScanRequest,
    ThreatIndicator,
    ThreatSource,
    User,
)
from app.models.mixins import utcnow
from app.repositories.indicators import upsert_many
from app.workers import clamav, tasks

from .conftest import bearer

V = "/api/v1"
PNG = b"\x89PNG\r\n\x1a\n" + b"\0" * 32


def send_report(client, headers=None, files=None, **extra):
    body = {"category": "telegram_scam", "description": "Synthetic report: someone asked for my code."} | extra
    return client.post(f"{V}/reports", data={"report": json.dumps(body)}, files=files or None, headers=headers or {})


# --- Reports
def test_anonymous_report_and_tracking(client, db, staff, fakes):
    r = send_report(client, files=[("files", ("chat.png", PNG, "image/png"))], anonymous=True, contact="012 000 000",
                    loss_amount="25.50", loss_currency="USD", province="Kandal")
    assert r.status_code == 201, r.text
    d = r.json()["data"]
    url = f"{V}/reports/{d['tracking_id']}"
    denied = client.get(url)
    missing = client.get(f"{V}/reports/CS-AAAA-BBBB-CCCC")
    assert denied.status_code == missing.status_code == 404
    assert denied.json()["error"]["message"] == missing.json()["error"]["message"]
    assert client.get(url, headers={"X-Tracking-Secret": "wrong"}).status_code == 404
    seen = client.get(url, headers={"X-Tracking-Secret": d["tracking_secret"]}).json()["data"]
    assert seen["status"] == "submitted" and seen["evidence_count"] == 1
    row = db.scalars(select(FraudReport).where(FraudReport.tracking_id == d["tracking_id"])).one()
    assert row.user_id is None and row.contact is None
    assert PNG not in fakes.objects.values()  # encrypted before storage

    analyst = staff("security_analyst")
    detail = client.get(f"{V}/admin/reports/{row.id}", headers=analyst).json()["data"]
    assert "asked for my code" in detail["description"]
    ev = client.get(f"{V}/admin/reports/{row.id}/evidence/{detail['evidence'][0]['id']}", headers=analyst)
    assert ev.content == PNG and "attachment" in ev.headers["content-disposition"]
    client.post(f"{V}/admin/reports/{row.id}/status", headers=analyst,
                json={"status": "investigating", "public_note": "We are checking", "internal_note": "SECRET-NOTE"})
    seen = client.get(url, headers={"X-Tracking-Secret": d["tracking_secret"]})
    assert seen.json()["data"]["status"] == "investigating" and "SECRET-NOTE" not in seen.text


def test_other_users_cannot_read_a_report(client, citizen):
    _, a = citizen()
    _, b = citizen()
    tid = send_report(client, bearer(a)).json()["data"]["tracking_id"]
    assert client.get(f"{V}/reports/{tid}", headers=bearer(a)).status_code == 200
    assert client.get(f"{V}/reports/{tid}", headers=bearer(b)).status_code == 404


def test_report_validation(client, monkeypatch):
    assert send_report(client, description="short").status_code == 422
    assert send_report(client, incident_date="2999-01-01").status_code == 422
    assert send_report(client, files=[("files", ("a.png", b"MZ\0\0", "image/png"))]).status_code == 415
    monkeypatch.setattr(clamav, "scan", lambda d: {"status": "infected", "signature": "x"})
    assert send_report(client, files=[("files", ("a.png", PNG, "image/png"))]).json()["error"]["code"] == "infected_file"


# --- Access control
ADMIN_GETS = ["stats", "health", "audit", "users", "reports", "indicators", "feeds", "rules", "alerts", "contacts", "courses",
              "ai-providers", "organizations", "settings/retention"]


def test_admin_requires_staff(client, citizen):
    _, t = citizen()
    for path in ADMIN_GETS:
        assert client.get(f"{V}/admin/{path}").status_code == 401, path
        assert client.get(f"{V}/admin/{path}", headers=bearer(t)).status_code == 403, path


def test_role_boundaries(client, staff):
    editor, auditor = staff("content_editor"), staff("auditor")
    assert client.get(f"{V}/admin/courses", headers=editor).status_code == 200
    assert client.get(f"{V}/admin/reports", headers=editor).status_code == 403
    assert client.get(f"{V}/admin/audit", headers=auditor).status_code == 200
    assert client.get(f"{V}/admin/reports", headers=auditor).status_code == 403
    assert client.get(f"{V}/admin/settings/retention", headers=staff("admin")).status_code == 403


def test_staff_without_mfa_is_blocked(client, citizen, db):
    from app.models import Role
    email, t = citizen()
    user = db.scalars(select(User).where(User.email == email)).one()
    user.roles = [db.scalars(select(Role).where(Role.name == "admin")).one()]
    db.commit()
    r = client.get(f"{V}/admin/stats", headers=bearer(t))
    assert r.status_code == 403 and r.json()["error"]["code"] == "mfa_enrollment_required"


def test_admin_cannot_escalate(client, staff, citizen, db):
    admin = staff("admin")
    email, _ = citizen()
    target = db.scalar(select(User.id).where(User.email == email))
    assert client.put(f"{V}/admin/users/{target}/roles", json={"roles": ["super_admin"]}, headers=admin).status_code == 403
    assert client.put(f"{V}/admin/users/{target}/roles", json={"roles": ["auditor"]}, headers=admin).status_code == 200
    boss = staff("super_admin")
    boss_id = client.get(f"{V}/users/me", headers=boss).json()["data"]["id"]
    assert client.put(f"{V}/admin/users/{boss_id}/active", json={"is_active": False}, headers=admin).status_code == 403


# --- Tenant isolation
@pytest.fixture
def tenants(client, staff, citizen, db):
    admin = staff("super_admin")
    out = {"admin": admin}
    for key in ("a", "b"):
        out[key] = client.post(f"{V}/admin/organizations", headers=admin, json={
            "name": f"Org {key} {uuid.uuid4().hex[:6]}", "kind": "bank", "agreement_reference": "TEST-AGREEMENT"}).json()["data"]["id"]
        out[f"{key}_user"] = staff("institutional_analyst")
        uid = client.get(f"{V}/users/me", headers=out[f"{key}_user"]).json()["data"]["id"]
        db.add(OrganizationMember(organization_id=uuid.UUID(out[key]), user_id=uuid.UUID(uid), role="analyst"))
    db.commit()
    return out


def refer(client, t, org, consent=True):
    tid = send_report(client, share_consent=consent).json()["data"]["tracking_id"]
    rows = client.get(f"{V}/admin/reports", headers=t["admin"]).json()["data"]
    rid = next(r["id"] for r in rows if r["tracking_id"] == tid)
    return client.post(f"{V}/admin/reports/{rid}/referrals", headers=t["admin"],
                       json={"organization_id": t[org], "summary": "Synthetic summary without personal data"})


def test_tenant_isolation(client, tenants):
    t = tenants
    ref = refer(client, t, "a").json()["data"]["id"]
    ok = client.get(f"{V}/organizations/{t['a']}/referrals", headers=t["a_user"])
    assert [r["id"] for r in ok.json()["data"]] == [ref]
    for path in ("referrals", "dashboard", "advisories"):
        assert client.get(f"{V}/organizations/{t['a']}/{path}", headers=t["b_user"]).status_code == 404
    # A member of B naming A's referral under B's own address finds nothing.
    assert client.patch(f"{V}/organizations/{t['b']}/referrals/{ref}", json={"status": "closed"}, headers=t["b_user"]).status_code == 404
    assert client.get(f"{V}/admin/reports", headers=t["a_user"]).status_code == 403


def test_private_advisory_stays_in_tenant(client, tenants):
    t = tenants
    body = {"category": "banking_scam", "severity": "high", "title_en": "Internal only", "title_km": "ផ្ទៃក្នុង",
            "summary_en": "Synthetic internal text", "summary_km": "អត្ថបទសាកល្បងផ្ទៃក្នុង"}
    aid = client.post(f"{V}/organizations/{t['a']}/advisories", json=body, headers=t["a_user"]).json()["data"]["id"]
    assert aid not in client.get(f"{V}/alerts").text
    assert client.get(f"{V}/alerts/{aid}").status_code == 404
    assert aid not in client.get(f"{V}/organizations/{t['b']}/advisories", headers=t["b_user"]).text


def test_referral_needs_consent_and_agreement(client, tenants, db):
    assert refer(client, tenants, "a", consent=False).json()["error"]["code"] == "consent_missing"
    db.get(Organization, uuid.UUID(tenants["b"])).agreement_reference = None
    db.commit()
    assert refer(client, tenants, "b").json()["error"]["code"] == "agreement_missing"


# --- Threat intelligence
def test_feed_parsers():
    kev = feeds.parse_kev(json.dumps({"vulnerabilities": [{
        "cveID": "CVE-2099-0001", "vulnerabilityName": "Demo", "shortDescription": "Demo.", "vendorProject": "V",
        "product": "P", "dateAdded": "2026-01-02"}]}).encode())
    assert kev[0]["type"] == "cve" and kev[0]["first_seen"].year == 2026
    assert len(feeds.parse_openphish(b"https://a.example.com/x\n\nhttps://b.example.com\n")) == 2
    fox = feeds.parse_threatfox(json.dumps({"data": [{"ioc_type": "ip:port", "ioc": "203.0.113.5:443", "first_seen": "2026-01-01 10:00:00 UTC"}]}).encode())
    assert fox[0]["value"] == "203.0.113.5" and fox[0]["first_seen"]
    assert feeds.parse_threatfox(b'{"query_status":"no_result","data":"none"}') == []


def test_dedup_protection_revocation(client, db, staff):
    a, b = (db.scalars(select(ThreatSource).where(ThreatSource.slug == s)).one() for s in ("openphish", "urlhaus"))
    rows = [{"type": "url", "value": "https://Dup.example.org/x/"}, {"type": "url", "value": "http://dup.example.org/x"},
            {"type": "domain", "value": "ababank.com"}, {"type": "domain", "value": "mef.gov.kh"}, {"type": "url", "value": "not a url"}]
    assert upsert_many(db, a, rows) == 1
    upsert_many(db, b, rows[:1])
    db.commit()
    row = db.scalars(select(ThreatIndicator).where(ThreatIndicator.value == "dup.example.org/x")).one()
    assert {s.slug for s in row.sources} == {"openphish", "urlhaus"}
    analyst = staff("threat_analyst")
    client.patch(f"{V}/admin/indicators/{row.id}", json={"revoked": True}, headers=analyst)
    upsert_many(db, a, rows[:1])
    db.commit()
    db.refresh(row)
    assert row.revoked


def test_public_view_hides_private_and_defangs(client, staff):
    analyst = staff("threat_analyst")
    for value, public in (("public-bad.example.net", True), ("private-bad.example.net", False)):
        r = client.post(f"{V}/admin/indicators", headers=analyst, json={"type": "domain", "value": value, "is_public": public})
        assert r.status_code == 201, r.text
    text = client.get(f"{V}/threats", params={"q": "bad.example.net"}).text
    assert "public-bad[.]example[.]net" in text and "private-bad" not in text and "public-bad.example" not in text
    r = client.post(f"{V}/admin/indicators", headers=analyst, json={"type": "domain", "value": "www.acledabank.com.kh"})
    assert r.json()["error"]["code"] == "protected_indicator"
    stix = client.get(f"{V}/admin/indicators/export", headers=analyst).json()
    assert stix["type"] == "bundle" and any("domain-name:value" in o.get("pattern", "") for o in stix["objects"])


def test_failed_feed_is_recorded(db, monkeypatch):
    def broken():
        raise feeds.FeedError("HTTP 500")
    monkeypatch.setitem(feeds.FEEDS, "nvd", broken)
    assert tasks.sync_feed("nvd") == {"status": "error", "count": 0, "error": "HTTP 500"}


# --- Alerts and notifications
ALERT = {"category": "telegram_scam", "severity": "high", "title_en": "Synthetic alert", "title_km": "ការព្រមានសាកល្បង",
         "summary_en": "A synthetic alert for tests", "summary_km": "ការព្រមានសម្រាប់ការសាកល្បង"}


def test_alert_approval_and_push(client, staff, citizen, db, monkeypatch):
    email, t = citizen()
    _, muted = citizen()
    client.put(f"{V}/notifications/preferences", headers=bearer(muted), json={"muted_categories": ["telegram_scam"]})
    client.post(f"{V}/devices/register", headers=bearer(t), json={"platform": "android", "push_token": "t" * 40, "locale": "en"})
    sent = []
    monkeypatch.setattr(push, "send_many", lambda m: sent.extend(m) or ["t" * 40])
    editor, analyst = staff("content_editor"), staff("security_analyst")
    aid = client.post(f"{V}/admin/alerts", json=ALERT, headers=editor).json()["data"]["id"]
    assert aid not in client.get(f"{V}/alerts").text
    assert client.post(f"{V}/admin/alerts/{aid}/publish", headers=editor).status_code == 403
    assert client.post(f"{V}/admin/alerts/{aid}/publish", headers=analyst).status_code == 200
    alert = client.get(f"{V}/alerts/{aid}").json()["data"]
    assert alert["verification"] == "unverified" and alert["title"]["km"] == ALERT["title_km"]
    n = client.get(f"{V}/notifications", headers=bearer(t)).json()
    assert n["meta"]["unread"] == 1
    assert client.get(f"{V}/notifications", headers=bearer(muted)).json()["meta"]["total"] == 0
    assert sent == [("t" * 40, "Security alert", "Synthetic alert", {"type": "advisory", "id": aid})]
    assert not db.scalars(select(Device).where(Device.push_token == "t" * 40)).all()  # dead token removed
    client.post(f"{V}/notifications/read", headers=bearer(t))
    assert client.get(f"{V}/notifications", headers=bearer(t)).json()["meta"]["unread"] == 0
    tasks.broadcast_advisory(aid)
    uid = db.scalar(select(User.id).where(User.email == email))
    assert len(db.scalars(select(Notification).where(Notification.user_id == uid)).all()) == 1


def test_verified_alert_needs_source(client, staff):
    r = client.post(f"{V}/admin/alerts", json=ALERT | {"verification": "verified"}, headers=staff("content_editor"))
    assert r.json()["error"]["code"] == "source_required"


# --- Academy
def test_course_completion_and_certificate(client, citizen, db):
    _, t = citizen()
    h = bearer(t)
    listing = client.get(f"{V}/courses").json()["data"]
    assert len(listing) == 12
    c = client.get(f"{V}/courses/{listing[0]['id']}").json()["data"]
    assert "correct_index" not in json.dumps(c)
    answers = {str(q.id): q.correct_index for q in db.get(Course, uuid.UUID(c["id"])).quiz.questions}
    fail = client.post(f"{V}/quizzes/submit", headers=h, json={"quiz_id": c["quiz"]["id"], "answers": {}}).json()["data"]
    assert fail["passed"] is False and fail["certificate"] is None
    for lesson in c["lessons"]:
        client.post(f"{V}/lessons/{lesson['id']}/complete", headers=h)
    again = client.post(f"{V}/lessons/{c['lessons'][0]['id']}/complete", headers=h).json()["data"]
    assert again["xp"] == 20
    done = client.post(f"{V}/quizzes/submit", headers=h, json={"quiz_id": c["quiz"]["id"], "answers": answers}).json()["data"]
    assert done["passed"] and done["xp"] == 70 and done["certificate"]
    client.post(f"{V}/quizzes/submit", headers=h, json={"quiz_id": c["quiz"]["id"], "answers": answers})
    me = client.get(f"{V}/academy/me", headers=h).json()["data"]
    assert me["xp"] == 70 and len(me["certificates"]) == 1
    check = client.get(f"{V}/certificates/{done['certificate']}").json()["data"]
    assert check["valid"] and "holder_name" not in check


# --- Assistant and emergency
@pytest.mark.parametrize("question,locale,slug", [
    ("I shared my OTP code with someone", "en", "otp-shared"), ("My telegram was hacked", "en", "telegram-stolen"),
    ("ខ្ញុំបានផ្ទេរប្រាក់ឱ្យជនបោកប្រាស់", "km", "money-sent"), ("ខ្ញុំបានប្រាប់លេខកូដទៅគេ", "km", "otp-shared"),
])
def test_assistant_without_ai(client, question, locale, slug):
    d = client.post(f"{V}/assistant/chat", json={"messages": [{"role": "user", "content": question}], "locale": locale}).json()["data"]
    assert d["mode"] == "guidance" and d["sources"][0]["slug"] == slug and d["notice"]


def test_assistant_admits_uncertainty(client):
    d = client.post(f"{V}/assistant/chat", json={"messages": [{"role": "user", "content": "best noodle recipe"}], "locale": "en"}).json()["data"]
    assert d["uncertain"] and not d["sources"]


def test_emergency_contacts_are_verified_only(client, staff):
    rows = client.get(f"{V}/emergency/contacts").json()["data"]
    assert rows and all(r["source_url"] and r["verified_at"] for r in rows)
    assert "ABA Bank" not in [r["name"]["en"] for r in rows]
    admin = staff("admin")
    aba = next(c for c in client.get(f"{V}/admin/contacts", headers=admin).json()["data"] if c["name_en"] == "ABA Bank")
    assert client.post(f"{V}/admin/contacts/{aba['id']}/verify", headers=admin).json()["error"]["code"] == "source_required"
    assert len(client.get(f"{V}/emergency/guides").json()["data"]) == 8


# --- Statistics and retention
def test_small_provinces_are_hidden(client, staff):
    for _ in range(3):
        send_report(client, province="Kep")
    d = client.get(f"{V}/admin/stats", headers=staff("auditor")).json()["data"]
    assert "Kep" not in [p["province"] for p in d["provinces"]] and d["provinces_suppressed"] >= 1


def test_retention(client, db):
    sid = client.post(f"{V}/scan/url", json={"url": "https://example.com"}).json()["data"]["id"]
    from datetime import timedelta
    db.get(ScanRequest, uuid.UUID(sid)).created_at = utcnow() - timedelta(days=8)
    db.commit()
    assert tasks.enforce_retention()["guest_scans"] >= 1
    db.expire_all()
    assert db.get(ScanRequest, uuid.UUID(sid)) is None


def test_rule_editing_changes_detection(client, staff):
    analyst = staff("security_analyst")
    rule = next(r for r in client.get(f"{V}/admin/rules", headers=analyst).json()["data"] if r["code"] == "secrecy")
    bad = client.patch(f"{V}/admin/rules/{rule['id']}", json={"groups": [["(a+)+$"]]}, headers=analyst)
    assert bad.json()["error"]["code"] == "invalid_rule"
    text = {"text": "please keep it secret from everyone"}
    assert client.post(f"{V}/admin/rules/test", json=text, headers=analyst).json()["data"]["hits"]
    client.patch(f"{V}/admin/rules/{rule['id']}", json={"enabled": False}, headers=analyst)
    assert not client.post(f"{V}/admin/rules/test", json=text, headers=analyst).json()["data"]["hits"]
    client.patch(f"{V}/admin/rules/{rule['id']}", json={"enabled": True}, headers=analyst)


def test_openapi_lists_required_endpoints(client):
    paths = client.get("/api/openapi.json").json()["paths"]
    for method, path in [("post", "auth/register"), ("post", "auth/login"), ("post", "auth/refresh"), ("post", "auth/logout"),
                         ("get", "users/me"), ("delete", "users/me"), ("post", "scan/message"), ("post", "scan/url"),
                         ("post", "scan/qr"), ("post", "scan/file"), ("get", "scan/history"), ("get", "scan/results/{scan_id}"),
                         ("post", "reports"), ("get", "reports/{tracking_id}"), ("get", "threats"), ("get", "alerts"), ("get", "courses"),
                         ("get", "courses/{course_id}"), ("post", "quizzes/submit"), ("post", "assistant/chat"),
                         ("get", "notifications"), ("post", "devices/register"), ("get", "emergency/contacts")]:
        assert method in paths[f"/api/v1/{path}"]


def test_config_refuses_unsafe_production(monkeypatch):
    from app.core.config import Settings
    good = {"jwt_secret": "x" * 40, "hash_pepper": "y" * 40, "data_encryption_key": "z", "environment": "production",
            "public_base_url": "https://example.com"}
    Settings(**good)
    for change in ({"ai_provider": "mock"}, {"jwt_secret": "change-me"}, {"public_base_url": "http://example.com"}):
        with pytest.raises(ValueError):
            Settings(**(good | change))
