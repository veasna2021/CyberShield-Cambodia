import secrets
import time
import uuid
from datetime import timedelta

import jwt
import pyotp
from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from ..core.config import get_settings
from ..core.errors import ApiError
from ..integrations import mailer
from ..models import OneTimeCode, User, UserSession
from ..models.mixins import utcnow
from ..security.crypto import keyed_hash, new_token
from ..security.passwords import hash_password, verify_password

ISSUER, AUDIENCE = "cybershield", "cybershield-api"


def norm_email(email: str) -> str:
    return email.strip().lower()


def find_user(db: Session, email: str) -> User | None:
    return db.scalars(select(User).where(User.email == norm_email(email))).first()


def access_token(session: UserSession) -> str:
    s = get_settings()
    now = int(time.time())
    return jwt.encode({"iss": ISSUER, "aud": AUDIENCE, "sub": str(session.user_id), "sid": str(session.id),
                       "mfa": session.mfa, "iat": now, "exp": now + s.access_token_minutes * 60},
                      s.jwt_secret, algorithm="HS256")


def decode_access(token: str) -> dict:
    return jwt.decode(token, get_settings().jwt_secret, algorithms=["HS256"], audience=AUDIENCE, issuer=ISSUER,
                      options={"require": ["exp", "sub", "sid"]})


def issue(db: Session, user: User, user_agent: str = "", mfa: bool = False, family: uuid.UUID | None = None) -> dict:
    s = get_settings()
    refresh = new_token(48)
    session = UserSession(user_id=user.id, family_id=family or uuid.uuid4(), refresh_hash=keyed_hash(refresh),
                          user_agent=user_agent[:200], mfa=mfa,
                          expires_at=utcnow() + timedelta(days=s.refresh_token_days))
    db.add(session)
    user.last_active_at = utcnow()
    db.flush()
    return {"access_token": access_token(session), "refresh_token": refresh, "token_type": "bearer",
            "expires_in": s.access_token_minutes * 60}


def rotate(db: Session, refresh: str, user_agent: str) -> dict:
    invalid = ApiError(401, "invalid_refresh_token", "Please sign in again")
    row = db.scalars(select(UserSession).where(UserSession.refresh_hash == keyed_hash(refresh))
                     .with_for_update()).first()
    if row is None or row.revoked_at or row.expires_at < utcnow():
        raise invalid
    if row.rotated_at:
        # A used refresh token came back: someone copied it. End every session in the chain.
        revoke_family(db, row.family_id)
        db.commit()
        raise invalid
    user = db.get(User, row.user_id)
    if user is None or not user.is_active:
        raise invalid
    row.rotated_at = utcnow()
    tokens = issue(db, user, user_agent, row.mfa, row.family_id)
    return tokens


def revoke_family(db: Session, family_id: uuid.UUID) -> None:
    db.execute(update(UserSession).where(UserSession.family_id == family_id, UserSession.revoked_at.is_(None))
               .values(revoked_at=utcnow()))


def revoke_all(db: Session, user_id: uuid.UUID) -> None:
    db.execute(update(UserSession).where(UserSession.user_id == user_id, UserSession.revoked_at.is_(None))
               .values(revoked_at=utcnow()))


SUBJECTS = {"verify_email": "CyberShield KH - លេខកូដផ្ទៀងផ្ទាត់ / Verification code",
            "reset_password": "CyberShield KH - កំណត់ពាក្យសម្ងាត់ឡើងវិញ / Password reset"}


def send_code(db: Session, user: User, purpose: str) -> None:
    code = f"{secrets.randbelow(10**6):06d}"
    db.execute(update(OneTimeCode).where(OneTimeCode.user_id == user.id, OneTimeCode.purpose == purpose,
                                         OneTimeCode.used_at.is_(None)).values(used_at=utcnow()))
    db.add(OneTimeCode(user_id=user.id, purpose=purpose, code_hash=keyed_hash(f"{user.id}:{purpose}:{code}"),
                       expires_at=utcnow() + timedelta(minutes=15)))
    db.commit()
    mailer.send(user.email, SUBJECTS[purpose],
                f"លេខកូដរបស់អ្នក / Your code: {code}\n\n"
                "វានឹងផុតកំណត់ក្នុង ១៥ នាទី។ កុំប្រាប់លេខកូដនេះដល់អ្នកណាឡើយ។\n"
                "It expires in 15 minutes. Never share it: CyberShield staff will not ask for it.\n")


def use_code(db: Session, user: User | None, purpose: str, code: str) -> User:
    bad = ApiError(400, "invalid_code", "The code is wrong or has expired")
    if user is None:
        raise bad
    row = db.scalars(select(OneTimeCode).where(
        OneTimeCode.user_id == user.id, OneTimeCode.purpose == purpose, OneTimeCode.used_at.is_(None))
        .order_by(OneTimeCode.created_at.desc()).limit(1).with_for_update()).first()
    if row is None or row.expires_at < utcnow() or row.attempts >= 5:
        raise bad
    row.attempts += 1
    if not secrets.compare_digest(row.code_hash, keyed_hash(f"{user.id}:{purpose}:{code}")):
        db.commit()
        raise bad
    row.used_at = utcnow()
    return user


def check_totp(db: Session, user: User, code: str) -> bool:
    """Accepts each code once, with one step of clock drift."""
    if not user.mfa_secret:
        return False
    totp, step = pyotp.TOTP(user.mfa_secret), int(time.time()) // 30
    for candidate in (step - 1, step, step + 1):
        if candidate > user.mfa_last_step and secrets.compare_digest(totp.at(candidate * 30), code):
            changed = db.execute(update(User).where(User.id == user.id, User.mfa_last_step < candidate)
                                 .values(mfa_last_step=candidate)).rowcount
            return changed == 1
    return False


def register(db: Session, email: str, password: str, name: str, locale: str) -> None:
    """Same outcome whether or not the email exists, so accounts cannot be discovered."""
    hashed = hash_password(password)
    user = find_user(db, email)
    if user is None:
        user = User(email=norm_email(email), password_hash=hashed, display_name=name.strip(), locale=locale)
        db.add(user)
        db.flush()
        send_code(db, user, "verify_email")
    elif user.email_verified_at is None:
        user.password_hash, user.display_name = hashed, name.strip()
        send_code(db, user, "verify_email")
    else:
        mailer.send(user.email, "CyberShield KH", "អ្នកមានគណនីរួចហើយ។ សូមចូលគណនី ឬកំណត់ពាក្យសម្ងាត់ឡើងវិញ។\n"
                    "You already have an account. Sign in, or reset your password if you forgot it.\n")


def login(db: Session, email: str, password: str, totp: str | None, user_agent: str) -> tuple[User, dict]:
    user = find_user(db, email)
    if not verify_password(password, user.password_hash if user else None) or not user.is_active:
        raise ApiError(401, "invalid_credentials", "Email or password is incorrect")
    if user.email_verified_at is None:
        send_code(db, user, "verify_email")
        raise ApiError(403, "email_not_verified", "Enter the code we sent to your email")
    if user.mfa_enabled:
        if not totp:
            raise ApiError(401, "mfa_required", "Enter the code from your authenticator app")
        if not check_totp(db, user, totp):
            raise ApiError(401, "invalid_mfa_code", "The authenticator code is not correct")
    return user, issue(db, user, user_agent, mfa=user.mfa_enabled)


# --- Google and Apple -------------------------------------------------------------------------
_apple_keys = jwt.PyJWKClient("https://appleid.apple.com/auth/keys", cache_keys=True, timeout=8)
_google_keys = jwt.PyJWKClient("https://www.googleapis.com/oauth2/v3/certs", cache_keys=True, timeout=8)


def verify_social(provider: str, id_token: str, nonce: str | None) -> dict:
    s = get_settings()
    audiences = [a.strip() for a in (s.google_client_ids if provider == "google" else s.apple_client_ids).split(",")
                 if a.strip()]
    if not audiences:
        raise ApiError(503, "provider_not_configured", "This sign-in method is not available")
    keys, issuer = ((_google_keys, ["https://accounts.google.com", "accounts.google.com"]) if provider == "google"
                    else (_apple_keys, "https://appleid.apple.com"))
    try:
        claims = jwt.decode(id_token, keys.get_signing_key_from_jwt(id_token).key, algorithms=["RS256"],
                            audience=audiences, issuer=issuer, options={"require": ["exp", "sub"]})
    except jwt.PyJWTError as e:
        raise ApiError(401, "invalid_identity_token", "Sign-in could not be verified") from e
    if nonce and claims.get("nonce") != nonce:
        raise ApiError(401, "invalid_identity_token", "Sign-in could not be verified")
    return claims


def social_login(db: Session, provider: str, claims: dict, name: str, locale: str, user_agent: str) -> tuple[User, dict]:
    column = User.google_sub if provider == "google" else User.apple_sub
    user = db.scalars(select(User).where(column == claims["sub"])).first()
    if user is None:
        email = claims.get("email")
        if not email or str(claims.get("email_verified")).lower() != "true":
            raise ApiError(401, "email_not_verified", "The provider did not confirm your email")
        user = find_user(db, email)
        if user is None:
            user = User(email=norm_email(email), display_name=(name or claims.get("name") or "")[:80], locale=locale)
            db.add(user)
        elif user.email_verified_at is None:
            user.password_hash = None  # an unverified password may belong to someone else
        user.email_verified_at = user.email_verified_at or utcnow()
        setattr(user, column.key, claims["sub"])
        db.flush()
    if not user.is_active:
        raise ApiError(401, "invalid_credentials", "This account is disabled")
    if user.mfa_enabled or user.roles:
        raise ApiError(403, "password_login_required", "Staff accounts must sign in with password and authenticator")
    return user, issue(db, user, user_agent)


def active_user_count(db: Session, days: int = 30) -> int:
    return db.scalar(select(func.count()).select_from(User).where(User.last_active_at > utcnow() - timedelta(days=days)))
