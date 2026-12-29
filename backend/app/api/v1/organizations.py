"""Institutional portal foundation. Every query is bound to the caller's organization by OrgContext."""
import uuid

from fastapi import APIRouter, Request
from sqlalchemy import func, or_, select

from ...core.errors import ApiError, not_found
from ...models import Organization, OrganizationMember, OrgReferral, SecurityAdvisory, User
from ...models.mixins import utcnow
from ...repositories import audit
from ...schemas import AdvisoryIn, ReferralPatch
from ..deps import CurrentUser, Db, Org, Paging, ok
from .public import alert_view

router = APIRouter(prefix="/organizations", tags=["organizations"])


@router.get("")
def mine(db: Db, user: CurrentUser):
    rows = db.execute(select(Organization, OrganizationMember.role).join(
        OrganizationMember, OrganizationMember.organization_id == Organization.id).where(
        OrganizationMember.user_id == user.id, Organization.is_active)).all()
    return ok([{"id": str(o.id), "name": o.name, "kind": o.kind, "role": role} for o, role in rows])


@router.get("/{org_id}/dashboard")
def dashboard(org: Org, db: Db):
    counts = dict(db.execute(select(OrgReferral.status, func.count()).where(
        OrgReferral.organization_id == org.organization.id).group_by(OrgReferral.status)).all())
    return ok({"organization": org.organization.name, "referrals": counts})


def referral_view(r: OrgReferral) -> dict:
    return {"id": str(r.id), "summary": r.summary, "status": r.status, "created_at": r.created_at.isoformat()}


@router.get("/{org_id}/referrals")
def referrals(org: Org, db: Db, page: Paging):
    return page.run(db, select(OrgReferral).where(OrgReferral.organization_id == org.organization.id)
                    .order_by(OrgReferral.created_at.desc()), referral_view)


@router.patch("/{org_id}/referrals/{referral_id}")
def update_referral(referral_id: uuid.UUID, body: ReferralPatch, org: Org, request: Request, db: Db):
    if org.role == "viewer":
        raise ApiError(403, "forbidden", "Viewers cannot change referrals")
    row = db.scalars(select(OrgReferral).where(OrgReferral.id == referral_id,
                                               OrgReferral.organization_id == org.organization.id)).first()
    if row is None:
        raise not_found("Referral")
    row.status = body.status
    audit.record(db, "referral.status_changed", org.user.id, row, request, status=body.status)
    db.commit()
    return ok(referral_view(row))


@router.get("/{org_id}/advisories")
def advisories(org: Org, db: Db, page: Paging):
    return page.run(db, select(SecurityAdvisory).where(SecurityAdvisory.status == "published", or_(
        SecurityAdvisory.organization_id == org.organization.id, SecurityAdvisory.organization_id.is_(None)))
        .order_by(SecurityAdvisory.published_at.desc()), alert_view)


@router.post("/{org_id}/advisories", status_code=201)
def add_advisory(body: AdvisoryIn, org: Org, request: Request, db: Db):
    """Visible only inside the organization."""
    if org.role == "viewer":
        raise ApiError(403, "forbidden", "Viewers cannot publish advisories")
    row = SecurityAdvisory(**body.model_dump(exclude={"source_url"}), source_url=str(body.source_url) if body.source_url else None,
                           organization_id=org.organization.id, author_id=org.user.id, status="published",
                           published_at=utcnow())
    db.add(row)
    db.flush()
    audit.record(db, "organization.advisory_created", org.user.id, row, request)
    db.commit()
    return ok(alert_view(row))


@router.get("/{org_id}/members")
def members(org: Org, db: Db):
    if org.role != "admin":
        raise ApiError(403, "forbidden", "Only organization admins can see members")
    rows = db.execute(select(User.email, OrganizationMember.role).join(User, User.id == OrganizationMember.user_id)
                      .where(OrganizationMember.organization_id == org.organization.id)).all()
    return ok([{"email": e, "role": r} for e, r in rows])
