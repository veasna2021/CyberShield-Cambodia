"""python -m app.cli seed | bootstrap-admin <email> | reset-mfa <email>"""
import argparse
import getpass
import os
import sys

from .core.database import SessionLocal
from .models import User
from .models.mixins import utcnow
from .repositories import audit
from .security.passwords import hash_password, password_problem


def seed(_):
    from .seed.run import run
    with SessionLocal() as db:
        run(db)
        db.commit()
    print("seed complete")


def bootstrap_admin(args):
    """Creates the first super administrator. Two-factor setup is forced at first sign-in."""
    from sqlalchemy import select

    from .models import Role
    from .services.auth import norm_email
    with SessionLocal() as db:
        role = db.scalars(select(Role).where(Role.name == "super_admin")).first()
        if role is None:
            sys.exit("Run 'seed' first")
        if db.scalar(select(User.id).where(User.roles.any(Role.name == "super_admin"))):
            sys.exit("A super administrator already exists")
        password = os.environ.pop("ADMIN_PASSWORD", None) or getpass.getpass("New admin password: ")
        problem = password_problem(password, args.email)
        if problem or len(password) < 14:
            sys.exit(problem or "Administrator passwords need at least 14 characters")
        if db.scalar(select(User.id).where(User.email == norm_email(args.email))):
            sys.exit("This email already has an account")
        user = User(email=norm_email(args.email), password_hash=hash_password(password), display_name="Administrator",
                    locale="en", email_verified_at=utcnow(), roles=[role])
        db.add(user)
        db.flush()
        audit.record(db, "admin.bootstrapped", user.id, user)
        db.commit()
    print("Super administrator created. Sign in to set up two-factor authentication.")


def reset_mfa(args):
    from .services.auth import find_user, revoke_all
    with SessionLocal() as db:
        user = find_user(db, args.email)
        if user is None:
            sys.exit("No such user")
        user.mfa_enabled, user.mfa_secret = False, None
        revoke_all(db, user.id)
        audit.record(db, "admin.mfa_reset_cli", None, user)
        db.commit()
    print("Two-factor authentication removed; it must be set up again at next sign-in.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(required=True)
    sub.add_parser("seed").set_defaults(fn=seed)
    for name, fn in (("bootstrap-admin", bootstrap_admin), ("reset-mfa", reset_mfa)):
        p = sub.add_parser(name)
        p.add_argument("email")
        p.set_defaults(fn=fn)
    a = parser.parse_args()
    a.fn(a)
