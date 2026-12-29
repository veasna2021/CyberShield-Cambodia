from fastapi import APIRouter, Depends, Request

from ...core.errors import ApiError
from ...models import UserConsent
from ...models.mixins import utcnow
from ...repositories import audit
from ...schemas import (
    CodeIn,
    DeleteAccountIn,
    EmailIn,
    Envelope,
    LoginIn,
    ProfileIn,
    RefreshIn,
    RegisterIn,
    ResetIn,
    SocialIn,
    TokenOut,
    VerifyIn,
)
from ...security.crypto import keyed_hash
from ...security.passwords import hash_password, password_problem, verify_password
from ...security.ratelimit import hit, limit
from ...services import auth
from ..deps import CurrentPrincipal, CurrentUser, Db, ok

import pyotp  # isort: skip

router = APIRouter()
TERMS_VERSION = "2026-12"
_strict = [Depends(limit("auth", 20, 60, fail_closed=True))]


def _ua(request: Request) -> str:
    return request.headers.get("user-agent", "")


def _check_password(password: str, email: str) -> None:
    problem = password_problem(password, email)
    if problem:
        raise ApiError(422, "weak_password", problem)


def me_view(user) -> dict:
    return {"id": str(user.id), "email": user.email, "display_name": user.display_name, "locale": user.locale,
            "xp": user.xp, "mfa_enabled": user.mfa_enabled, "has_password": user.password_hash is not None,
            "roles": [r.name for r in user.roles], "permissions": sorted(user.permission_codes),
            "created_at": user.created_at.isoformat()}


@router.post("/auth/register", status_code=202, dependencies=_strict, tags=["auth"])
def register(body: RegisterIn, request: Request, db: Db):
    """Always answers the same way, so nobody can test which emails have accounts."""
    _check_password(body.password, body.email)
    hit("register", auth.norm_email(body.email), 5, 3600, True)
    auth.register(db, body.email, body.password, body.display_name, body.locale)
    db.commit()
    return ok({"status": "verification_required"})


@router.post("/auth/verify-email", dependencies=_strict, tags=["auth"], response_model=Envelope[TokenOut])
def verify_email(body: VerifyIn, request: Request, db: Db):
    user = auth.use_code(db, auth.find_user(db, body.email), "verify_email", body.code)
    first = user.email_verified_at is None
    user.email_verified_at = user.email_verified_at or utcnow()
    if user.mfa_enabled or not first:
        db.commit()
        raise ApiError(409, "already_verified", "Your email is verified. Please sign in.")
    db.add(UserConsent(user_id=user.id, kind="terms_and_privacy", version=TERMS_VERSION, granted=True))
    tokens = auth.issue(db, user, _ua(request))
    audit.record(db, "auth.email_verified", user.id, user, request)
    db.commit()
    return ok(tokens)


@router.post("/auth/login", dependencies=_strict, tags=["auth"], response_model=Envelope[TokenOut])
def login(body: LoginIn, request: Request, db: Db):
    hit("login-account", auth.norm_email(body.email), 10, 900, True)
    try:
        user, tokens = auth.login(db, body.email, body.password, body.totp_code, _ua(request))
    except ApiError as e:
        if e.code in ("invalid_credentials", "invalid_mfa_code"):
            audit.record(db, "auth.login_failed", None, None, request, account=keyed_hash(auth.norm_email(body.email))[:16],
                         reason=e.code)
            db.commit()
        raise
    audit.record(db, "auth.login", user.id, user, request)
    db.commit()
    return ok(tokens)


@router.post("/auth/social/{provider}", dependencies=_strict, tags=["auth"], response_model=Envelope[TokenOut])
def social(provider: str, body: SocialIn, request: Request, db: Db):
    if provider not in ("google", "apple"):
        raise ApiError(404, "not_found", "Unknown provider")
    claims = auth.verify_social(provider, body.id_token, body.nonce)
    user, tokens = auth.social_login(db, provider, claims, body.display_name, body.locale, _ua(request))
    audit.record(db, f"auth.login_{provider}", user.id, user, request)
    db.commit()
    return ok(tokens)


@router.post("/auth/refresh", dependencies=[Depends(limit("refresh", 60, 60, True))], tags=["auth"],
             response_model=Envelope[TokenOut])
def refresh(body: RefreshIn, request: Request, db: Db):
    tokens = auth.rotate(db, body.refresh_token, _ua(request))
    db.commit()
    return ok(tokens)


@router.post("/auth/logout", tags=["auth"])
def logout(p: CurrentPrincipal, request: Request, db: Db, everywhere: bool = False):
    if everywhere:
        auth.revoke_all(db, p.user.id)
    else:
        auth.revoke_family(db, p.session.family_id)
    audit.record(db, "auth.logout", p.user.id, p.user, request, everywhere=everywhere)
    db.commit()
    return ok({"status": "signed_out"})


@router.post("/auth/forgot-password", status_code=202, dependencies=_strict, tags=["auth"])
def forgot(body: EmailIn, db: Db):
    hit("forgot", auth.norm_email(body.email), 4, 3600, True)
    user = auth.find_user(db, body.email)
    if user and user.is_active and user.email_verified_at:
        auth.send_code(db, user, "reset_password")
    return ok({"status": "sent_if_registered"})


@router.post("/auth/reset-password", dependencies=_strict, tags=["auth"])
def reset(body: ResetIn, request: Request, db: Db):
    _check_password(body.new_password, body.email)
    user = auth.use_code(db, auth.find_user(db, body.email), "reset_password", body.code)
    user.password_hash = hash_password(body.new_password)
    auth.revoke_all(db, user.id)
    audit.record(db, "auth.password_reset", user.id, user, request)
    db.commit()
    return ok({"status": "password_changed"})


@router.post("/auth/mfa/setup", dependencies=_strict, tags=["auth"])
def mfa_setup(user: CurrentUser, db: Db):
    if user.mfa_enabled:
        raise ApiError(409, "mfa_already_enabled", "Two-factor authentication is already on")
    user.mfa_secret = pyotp.random_base32()
    db.commit()
    return ok({"secret": user.mfa_secret,
               "otpauth_url": pyotp.TOTP(user.mfa_secret).provisioning_uri(user.email, issuer_name="CyberShield KH")})


@router.post("/auth/mfa/enable", dependencies=_strict, tags=["auth"], response_model=Envelope[TokenOut])
def mfa_enable(body: CodeIn, p: CurrentPrincipal, request: Request, db: Db):
    hit("mfa", str(p.user.id), 10, 900, True)
    if p.user.mfa_enabled or not auth.check_totp(db, p.user, body.code):
        raise ApiError(400, "invalid_mfa_code", "The authenticator code is not correct")
    p.user.mfa_enabled = True
    auth.revoke_all(db, p.user.id)
    tokens = auth.issue(db, p.user, _ua(request), mfa=True)
    audit.record(db, "auth.mfa_enabled", p.user.id, p.user, request)
    db.commit()
    return ok(tokens)


@router.get("/users/me", tags=["users"])
def me(user: CurrentUser):
    return ok(me_view(user))


@router.patch("/users/me", tags=["users"])
def update_me(body: ProfileIn, user: CurrentUser, db: Db):
    for key, value in body.model_dump(exclude_none=True).items():
        setattr(user, key, value)
    db.commit()
    return ok(me_view(user))


@router.delete("/users/me", tags=["users"], dependencies=_strict)
def delete_me(body: DeleteAccountIn, user: CurrentUser, request: Request, db: Db):
    """Deletes the account with its scans, progress, devices and sessions. Reports stay without the owner link."""
    if user.password_hash and not verify_password(body.password or "", user.password_hash):
        raise ApiError(403, "invalid_credentials", "The password is not correct")
    if any(r.name == "super_admin" for r in user.roles):
        raise ApiError(409, "transfer_required", "Give the super administrator role to someone else first")
    from sqlalchemy import update

    from ...models import FraudReport
    db.execute(update(FraudReport).where(FraudReport.user_id == user.id).values(contact=None, user_id=None))
    audit.record(db, "user.self_deleted", None, None, request)
    db.delete(user)
    db.commit()
    return ok({"status": "deleted"})
