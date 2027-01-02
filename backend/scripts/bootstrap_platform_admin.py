"""Restricted CLI script to provision a Platform Administrator account.

Platform Administrator accounts are intentionally never exposed via public APIs.
Run this script directly on the host/container with valid database credentials:

    python scripts/bootstrap_platform_admin.py --email admin@coiny.example --name "Platform Admin"
"""
import argparse
import getpass
from pathlib import Path
import sys

# Ensure backend root is on sys.path when invoked from any directory
BACKEND_ROOT = Path(__file__).resolve().parent.parent
if str(BACKEND_ROOT) not in sys.path:
    sys.path.insert(0, str(BACKEND_ROOT))

from sqlalchemy import select

from app.core.config import get_settings
from app.core.database import SessionLocal
from app.core.security import hash_password, normalize_email, validate_password_strength
from app.models.enums import AuthProviderType, UserStatus
from app.models.user import PlatformAdminRole, User, UserAuthIdentity
from app.services.audit import record_audit_event


def main() -> None:
    parser = argparse.ArgumentParser(description="Provision a Coiny Platform Administrator.")
    parser.add_argument("--email", required=True, help="Verified administrator email address.")
    parser.add_argument("--name", required=True, help="Full name of the platform administrator.")
    parser.add_argument("--notes", default="Provisioned via bootstrap CLI", help="Audit notes.")
    args = parser.parse_args()

    settings = get_settings()
    norm_email = normalize_email(args.email)
    password = getpass.getpass("Enter a strong password for the platform administrator: ")
    confirm = getpass.getpass("Confirm password: ")
    if password != confirm:
        print("Error: passwords do not match.", file=sys.stderr)
        sys.exit(1)

    try:
        validate_password_strength(password, settings=settings)
    except ValueError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        sys.exit(1)

    with SessionLocal() as db:
        user = db.execute(select(User).where(User.primary_email == norm_email)).scalar_one_or_none()
        if user is None:
            user = User(
                full_name=args.name.strip(),
                primary_email=norm_email,
                email_verified=True,
                password_hash=hash_password(password),
                status=UserStatus.ACTIVE.value,
            )
            db.add(user)
            db.flush()
            db.add(
                UserAuthIdentity(
                    user_id=user.id,
                    provider_type=AuthProviderType.EMAIL_PASSWORD.value,
                    provider_subject=norm_email,
                    identifier=norm_email,
                    is_verified=True,
                )
            )
        else:
            user.password_hash = hash_password(password)
            user.email_verified = True
            user.status = UserStatus.ACTIVE.value

        existing_role = db.execute(
            select(PlatformAdminRole).where(PlatformAdminRole.user_id == user.id)
        ).scalar_one_or_none()
        if existing_role is None:
            db.add(PlatformAdminRole(user_id=user.id, is_active=True, notes=args.notes))
        else:
            existing_role.is_active = True

        record_audit_event(
            db,
            event_type="role.platform_admin_provisioned",
            success=True,
            target_user_id=user.id,
            metadata={"source": "bootstrap_cli"},
        )
        db.commit()
        print(f"Platform administrator provisioned successfully (user_id={user.id}).")


if __name__ == "__main__":
    main()
