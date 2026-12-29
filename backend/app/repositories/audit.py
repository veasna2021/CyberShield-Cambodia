import uuid

from fastapi import Request
from sqlalchemy.orm import Session

from ..models import AuditLog
from ..security.crypto import keyed_hash
from ..security.ratelimit import client_ip


def record(db: Session, action: str, actor_id: uuid.UUID | None = None, target: object | None = None,
           request: Request | None = None, **detail) -> None:
    """Adds an audit row to the current transaction. Never pass message text, secrets or contact data."""
    db.add(AuditLog(
        action=action, actor_id=actor_id, target_type=getattr(target, "__tablename__", ""),
        target_id=str(getattr(target, "id", "") or ""), detail=detail,
        ip_hash=keyed_hash(client_ip(request)) if request else None))
