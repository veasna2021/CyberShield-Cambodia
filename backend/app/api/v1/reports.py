import json
import secrets
from typing import Annotated

from fastapi import APIRouter, Depends, File, Form, Header, Request, UploadFile
from pydantic import ValidationError
from sqlalchemy import select

from ...core.config import get_settings
from ...core.errors import ApiError, not_found
from ...integrations import storage
from ...models import FraudReport, ReportEvidence, ReportStatusHistory, UserConsent
from ...repositories import audit
from ...schemas import ReportIn
from ...security.crypto import keyed_hash, new_token
from ...security.ratelimit import client_ip, hit, limit
from ...services.file_inspect import detect_type
from ...workers import clamav
from ..deps import CurrentUser, Db, MaybeUser, Paging, ok
from ..uploads import clean_filename, read_limited

router = APIRouter(prefix="/reports", tags=["reports"])
MIME = {"png": "image/png", "jpeg": "image/jpeg", "webp": "image/webp", "pdf": "application/pdf"}
_ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"


def public_view(r: FraudReport) -> dict:
    """What a reporter sees. Contact and free text are not repeated here."""
    return {"tracking_id": r.tracking_id, "category": r.category, "status": r.status,
            "created_at": r.created_at.isoformat(), "updated_at": r.updated_at.isoformat(),
            "evidence_count": len(r.evidence),
            "history": [{"status": h.status, "note": h.public_note, "at": h.created_at.isoformat()} for h in r.history]}


@router.post("", status_code=201, dependencies=[Depends(limit("report", 5))])
def create(request: Request, db: Db, user: MaybeUser, report: Annotated[str, Form(description="ReportIn as JSON")],
           files: Annotated[list[UploadFile] | None, File()] = None):
    hit("report-hour", client_ip(request), 15, 3600)
    try:
        body = ReportIn.model_validate(json.loads(report))
    except ValidationError as e:
        details = [{"field": ".".join(map(str, x["loc"])), "message": x["msg"]} for x in e.errors()]
        raise ApiError(422, "validation_error", "Some fields are not valid", details) from e
    except ValueError as e:
        raise ApiError(422, "validation_error", "The report is not valid JSON") from e
    s = get_settings()
    files = files or []
    if len(files) > s.max_evidence_files:
        raise ApiError(422, "too_many_files", f"Attach up to {s.max_evidence_files} files")
    checked = []
    for f in files:
        data, sha = read_limited(f, s.max_image_bytes)
        kind = detect_type(data)
        if kind not in MIME:
            raise ApiError(415, "unsupported_file", "Attach PNG, JPEG, WebP or PDF files")
        av = clamav.scan(data)
        if av["status"] == "infected":
            raise ApiError(422, "infected_file", "One attachment contains a virus and was not accepted")
        checked.append((data, sha, clean_filename(f.filename), MIME[kind], av["status"]))
    owner = None if body.anonymous else user
    secret = new_token(18)
    row = FraudReport(
        tracking_id="CS-" + "-".join("".join(secrets.choice(_ALPHABET) for _ in range(4)) for _ in range(3)),
        secret_hash=keyed_hash(secret), user_id=owner.id if owner else None,
        **body.model_dump(exclude={"anonymous", "contact"}), contact=None if body.anonymous else body.contact)
    row.history = [ReportStatusHistory(status="submitted")]
    db.add(row)
    db.flush()
    stored = []
    try:
        for data, sha, name, mime, av_status in checked:
            key = storage.put_evidence(data, str(row.id))
            stored.append(key)
            row.evidence.append(ReportEvidence(object_key=key, filename=name, sha256=sha, size=len(data), mime=mime,
                                               av_status=av_status))
        if body.share_consent:
            db.add(UserConsent(user_id=row.user_id, kind="report_sharing", version="2026-12", granted=True,
                               reference=str(row.id)))
        # An anonymous report leaves no network identifier in the audit trail.
        audit.record(db, "report.created", row.user_id, row, None if body.anonymous else request)
        db.commit()
    except Exception:
        for key in stored:
            storage.delete(s.bucket_evidence, key)
        raise
    return ok(public_view(row) | {"tracking_secret": secret})


@router.get("")
def mine(db: Db, user: CurrentUser, page: Paging):
    return page.run(db, select(FraudReport).where(FraudReport.user_id == user.id)
                    .order_by(FraudReport.created_at.desc()), public_view)


@router.get("/{tracking_id}", dependencies=[Depends(limit("track", 10, 60, True))])
def track(tracking_id: str, db: Db, user: MaybeUser, x_tracking_secret: Annotated[str | None, Header()] = None):
    """A tracking ID alone is not enough: the owner's session or the secret is required. Failures look identical."""
    row = db.scalars(select(FraudReport).where(FraudReport.tracking_id == tracking_id.strip().upper())).first()
    owner = row and user and row.user_id == user.id
    holder = row and x_tracking_secret and secrets.compare_digest(row.secret_hash, keyed_hash(x_tracking_secret.strip()))
    if not (owner or holder):
        raise not_found("Report")
    return ok(public_view(row))
