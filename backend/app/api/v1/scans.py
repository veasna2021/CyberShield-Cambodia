import base64
import uuid
from typing import Annotated

import httpx
from fastapi import APIRouter, Depends, File, Form, Header, Request, UploadFile
from sqlalchemy import delete, select

try:
    from celery.exceptions import CeleryError
except ImportError:
    class CeleryError(Exception):
        pass

from ...core.config import get_settings
from ...core.errors import ApiError, not_found
from ...integrations import storage
from ...integrations.ai.registry import active_provider
from ...models import FileAnalysis, ScanRequest, User, UserConsent
from ...schemas import Envelope, HashScanIn, MessageScanIn, QrScanIn, ScanOut, UrlScanIn
from ...security.crypto import keyed_hash
from ...security.netguard import safe_client
from ...security.ratelimit import client_ip, hit, limit
from ...services import file_inspect, scans, url_analysis
from ...services.file_inspect import detect_type
from ..deps import CurrentUser, Db, MaybeUser, Paging, ok
from ..uploads import clean_filename, read_limited

router = APIRouter(prefix="/scan", tags=["scan"])
CONSENT_VERSION = "2026-12"


def _throttle(request: Request, user: User | None, bucket: str, guest: int, member: int) -> None:
    hit(bucket, str(user.id) if user else client_ip(request), member if user else guest, 3600)


@router.get("/options")
def options(db: Db):
    """Lets the app explain, before asking for consent, whether text would leave our servers."""
    p = active_provider(db)
    s = get_settings()
    return ok({"ai_available": p is not None, "ai_external": bool(p and p.external), "ai_provider": p.slug if p else None,
               "max_upload_bytes": s.max_upload_bytes})


@router.post("/message", response_model=Envelope[ScanOut], dependencies=[Depends(limit("scan", 30))])
def scan_message(body: MessageScanIn, request: Request, db: Db, user: MaybeUser):
    _throttle(request, user, "scan-message", 60, 200)
    req, token = scans.new_request(db, "message", user, body.text, body.source)
    if body.allow_external_ai:
        db.add(UserConsent(user_id=user.id if user else None, kind="external_ai", version=CONSENT_VERSION, granted=True,
                           reference=str(req.id)))
    db.commit()  # do not hold a transaction open during provider calls
    result = scans.analyze_message(db, body.text, body.allow_external_ai)
    scans.save_result(db, req, result)
    db.commit()
    return ok(scans.view(req, token))


def _ocr_via_groq(data: bytes, img_kind: str) -> str:
    s = get_settings()
    if not s.groq_api_key:
        raise ApiError(503, "ocr_unavailable", "Text reading is not available in serverless mode. Please paste the message.")
    mime = {"png": "image/png", "jpeg": "image/jpeg", "webp": "image/webp"}[img_kind]
    data_url = f"data:{mime};base64,{base64.b64encode(data).decode('ascii')}"
    body = {
        "model": s.groq_vision_model,
        "temperature": 0.0,
        "max_tokens": 2048,
        "messages": [
            {
                "role": "user",
                "content": [
                    {
                        "type": "text",
                        "text": (
                            "Extract and transcribe all visible text from this screenshot accurately "
                            "(preserving Khmer and English text, URLs, and phone numbers). "
                            "Return ONLY the raw extracted text with no commentary or markdown."
                        ),
                    },
                    {"type": "image_url", "image_url": {"url": data_url}},
                ],
            }
        ],
    }
    try:
        with safe_client(25.0) as client:
            r = client.post(
                "https://api.groq.com/openai/v1/chat/completions",
                json=body,
                headers={"Authorization": f"Bearer {s.groq_api_key}"},
            )
            r.raise_for_status()
            payload = r.json()
        return (payload["choices"][0]["message"]["content"] or "").strip()[:10000]
    except (httpx.HTTPError, KeyError, IndexError, ValueError) as e:
        raise ApiError(503, "ocr_unavailable", "Text reading is not available now. Please type the message.") from e


@router.post("/message/ocr", dependencies=[Depends(limit("ocr", 6))])
def ocr(request: Request, user: MaybeUser, image: Annotated[UploadFile, File()], consent: Annotated[bool, Form()]):
    """Reads text from a screenshot. The user reviews it before analysis, and the image is deleted at once."""
    if not consent:
        raise ApiError(422, "consent_required", "Please agree to upload the image")
    _throttle(request, user, "ocr", 20, 60)
    data, _ = read_limited(image, get_settings().max_image_bytes)
    img_kind = detect_type(data)
    if img_kind not in ("png", "jpeg", "webp"):
        raise ApiError(415, "unsupported_file", "Use a PNG, JPEG or WebP image")
    try:
        from ...workers.isolated import ocr as task
    except ImportError:
        text = _ocr_via_groq(data, img_kind)
        if not text:
            raise ApiError(422, "unreadable_image", "We could not read this image") from None
        return ok({"text": text})
    key = storage.put(get_settings().bucket_quarantine, data)
    try:
        text = task.apply_async((key,), expires=60).get(timeout=70)["text"]
    except (CeleryError, OSError, TimeoutError) as e:
        raise ApiError(503, "ocr_unavailable", "Text reading is not available now. Please type the message.") from e
    finally:
        storage.delete(get_settings().bucket_quarantine, key)
    if text is None:
        raise ApiError(422, "unreadable_image", "We could not read this image")
    return ok({"text": text})


@router.post("/url", response_model=Envelope[ScanOut], dependencies=[Depends(limit("scan", 30))])
def scan_url(body: UrlScanIn, request: Request, db: Db, user: MaybeUser):
    _throttle(request, user, "scan-url", 60, 200)
    try:
        parsed = url_analysis.parse_url(body.url)
    except url_analysis.InvalidUrl as e:
        raise ApiError(422, "invalid_url", "This is not a valid web address") from e
    req, token = scans.new_request(db, "url", user, parsed.lookup_url)
    db.commit()
    scans.save_result(db, req, scans.assess_url(db, parsed))
    db.commit()
    return ok(scans.view(req, token))


@router.post("/qr", response_model=Envelope[ScanOut], dependencies=[Depends(limit("scan", 30))])
def scan_qr(body: QrScanIn, request: Request, db: Db, user: MaybeUser):
    _throttle(request, user, "scan-qr", 60, 200)
    req, token = scans.new_request(db, "qr", user, body.payload)
    db.commit()
    scans.save_result(db, req, scans.analyze_qr(db, body.payload))
    db.commit()
    return ok(scans.view(req, token))


@router.post("/file/hash", response_model=Envelope[ScanOut], dependencies=[Depends(limit("scan", 30))])
def scan_hash(body: HashScanIn, request: Request, db: Db, user: MaybeUser):
    """Fingerprint check. The file stays on the phone."""
    _throttle(request, user, "scan-hash", 60, 200)
    sha = body.sha256.lower()
    req, token = scans.new_request(db, "file", user, sha)
    db.add(FileAnalysis(request_id=req.id, sha256=sha, size=body.size))
    db.commit()
    scans.save_result(db, req, scans.build_file_result(db, clean_filename(body.filename), body.size, sha, None))
    db.commit()
    return ok(scans.view(req, token))


@router.post("/file", status_code=202, response_model=Envelope[ScanOut], dependencies=[Depends(limit("upload", 6))])
def scan_file(request: Request, db: Db, user: MaybeUser, file: Annotated[UploadFile, File()],
              consent: Annotated[bool, Form()]):
    if not consent:
        raise ApiError(422, "consent_required", "Please agree to upload the file")
    _throttle(request, user, "scan-file", 10, 40)
    s = get_settings()
    data, sha = read_limited(file, s.max_upload_bytes)
    name = clean_filename(file.filename)
    req, token = scans.new_request(db, "file", user, sha)
    db.add(UserConsent(user_id=user.id if user else None, kind="file_upload", version=CONSENT_VERSION, granted=True,
                       reference=str(req.id)))
    try:
        from ...workers.isolated import analyze_file
        from ...workers.tasks import fail_file_scan, finish_file_scan
    except ImportError:
        # Serverless mode (no Celery/ClamAV worker): run pure-Python static inspection + VirusTotal hash lookup.
        static = file_inspect.inspect(name, data)
        static["antivirus"] = {"status": "unavailable", "signature": None}
        static["yara"] = []
        row = FileAnalysis(request_id=req.id, sha256=sha, size=len(data), detected_type=static["detected_type"],
                           antivirus_status="unavailable", yara_matches=[])
        db.add(row)
        db.commit()
        scans.save_result(db, req, scans.build_file_result(db, name, len(data), sha, static))
        db.commit()
        return ok(scans.view(req, token))
    row = FileAnalysis(request_id=req.id, sha256=sha, size=len(data), object_key=storage.put(s.bucket_quarantine, data))
    db.add(row)
    db.commit()
    try:
        analyze_file.apply_async((row.object_key, name, sha), link=finish_file_scan.s(str(req.id), name),
                                 link_error=fail_file_scan.s(request_id=str(req.id)))
    except (CeleryError, OSError) as e:
        fail_file_scan(request_id=str(req.id))
        raise ApiError(503, "scanner_unavailable", "The file scanner is not available now") from e
    return ok(scans.view(req, token))


@router.get("/results/{scan_id}", response_model=Envelope[ScanOut])
def get_result(scan_id: uuid.UUID, db: Db, user: MaybeUser, x_result_token: Annotated[str | None, Header()] = None):
    req = db.get(ScanRequest, scan_id)
    owner = req and req.user_id and user and req.user_id == user.id
    guest = req and req.guest_token_hash and x_result_token and req.guest_token_hash == keyed_hash(x_result_token)
    if not (owner or guest):
        raise not_found("Result")
    return ok(scans.view(req))


@router.get("/history", response_model=Envelope[list[ScanOut]])
def history(db: Db, user: CurrentUser, page: Paging, kind: str | None = None):
    stmt = select(ScanRequest).where(ScanRequest.user_id == user.id).order_by(ScanRequest.created_at.desc())
    if kind:
        stmt = stmt.where(ScanRequest.kind == kind)
    return page.run(db, stmt, scans.view)


@router.delete("/history")
def clear_history(db: Db, user: CurrentUser):
    n = db.execute(delete(ScanRequest).where(ScanRequest.user_id == user.id, ScanRequest.status != "pending")).rowcount
    db.commit()
    return ok({"deleted": n})
