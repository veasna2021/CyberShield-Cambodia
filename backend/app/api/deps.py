import uuid
from typing import Annotated

import jwt
from fastapi import Depends, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.database import get_db
from ..core.errors import ApiError
from ..models import Organization, OrganizationMember, User, UserSession
from ..models.mixins import utcnow
from ..services.auth import decode_access

Db = Annotated[Session, Depends(get_db)]


class Principal:
    def __init__(self, user: User, session: UserSession):
        self.user, self.session = user, session


def principal_optional(request: Request, db: Db) -> Principal | None:
    header = request.headers.get("authorization", "")
    if not header:
        return None
    unauthorized = ApiError(401, "invalid_token", "Please sign in again")
    if not header.lower().startswith("bearer "):
        raise unauthorized
    try:
        claims = decode_access(header[7:])
        session = db.get(UserSession, uuid.UUID(claims["sid"]))
    except (jwt.PyJWTError, ValueError) as e:
        raise unauthorized from e
    if session is None or session.revoked_at or session.expires_at < utcnow():
        raise unauthorized
    user = db.get(User, session.user_id)
    if user is None or not user.is_active:
        raise unauthorized
    return Principal(user, session)


def principal(p: Annotated[Principal | None, Depends(principal_optional)]) -> Principal:
    if p is None:
        raise ApiError(401, "authentication_required", "Please sign in")
    return p


def user_optional(p: Annotated[Principal | None, Depends(principal_optional)]) -> User | None:
    return p.user if p else None


def current_user(p: Annotated[Principal, Depends(principal)]) -> User:
    return p.user


MaybeUser = Annotated[User | None, Depends(user_optional)]
CurrentUser = Annotated[User, Depends(current_user)]
CurrentPrincipal = Annotated[Principal, Depends(principal)]


def require(permission: str):
    """Staff access needs the permission and a session that passed MFA."""
    def dependency(p: CurrentPrincipal) -> User:
        if permission not in p.user.permission_codes:
            raise ApiError(403, "forbidden", "You do not have access to this")
        if not p.session.mfa:
            raise ApiError(403, "mfa_enrollment_required", "Set up two-factor authentication first")
        return p.user
    return Depends(dependency)


class OrgContext:
    def __init__(self, organization: Organization, user: User, role: str):
        self.organization, self.user, self.role = organization, user, role


def org_context(org_id: uuid.UUID, p: CurrentPrincipal, db: Db) -> OrgContext:
    """The only way into tenant data. Non-members get 404, so tenants cannot be enumerated."""
    row = db.execute(select(Organization, OrganizationMember.role).join(
        OrganizationMember, OrganizationMember.organization_id == Organization.id).where(
        Organization.id == org_id, Organization.is_active, OrganizationMember.user_id == p.user.id)).first()
    if row is None:
        raise ApiError(404, "not_found", "Organization not found")
    if not p.session.mfa:
        raise ApiError(403, "mfa_enrollment_required", "Set up two-factor authentication first")
    return OrgContext(row[0], p.user, row[1])


Org = Annotated[OrgContext, Depends(org_context)]


class Page:
    def __init__(self, page: int = 1, page_size: int = 20):
        self.page, self.size = max(1, min(page, 10_000)), max(1, min(page_size, 100))

    def run(self, db: Session, stmt, view) -> dict:
        from sqlalchemy import func
        total = db.scalar(select(func.count()).select_from(stmt.order_by(None).subquery()))
        rows = db.scalars(stmt.limit(self.size).offset((self.page - 1) * self.size)).unique().all()
        return {"data": [view(r) for r in rows],
                "meta": {"page": self.page, "page_size": self.size, "total": total}}


Paging = Annotated[Page, Depends()]


def ok(data=None, **meta) -> dict:
    return {"data": data, "meta": meta or None}
