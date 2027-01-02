"""Development-only database seeder for local Coiny testing.

Creates realistic, clearly marked development-only accounts and sample data
(Platform Admin, Verified Institution, Institution Admin, Clusters, Teacher,
Sample Students, and a fresh pending Teacher invitation token) so you can test
the complete onboarding and dashboard flows without manual SQL inserts.

SECURITY: This script REFUSES to run when APP_ENV=production. Never use these
development credentials in staging or production environments.

Usage (from backend/ with .venv activated):
    python scripts/seed_dev_data.py
"""
import argparse
from pathlib import Path
import sys

BACKEND_ROOT = Path(__file__).resolve().parent.parent
if str(BACKEND_ROOT) not in sys.path:
    sys.path.insert(0, str(BACKEND_ROOT))

from sqlalchemy import select

from app.core.config import get_settings
from app.core.database import SessionLocal
from app.core.security import hash_password, utc_now
from app.models.enums import (
    AuthProviderType,
    InstitutionStatus,
    InvitedRole,
    UserStatus,
)
from app.models.institution import Cluster, Institution
from app.models.student import (
    StudentClusterMembership,
    StudentProfile,
    TeacherClusterMembership,
)
from app.models.user import (
    InstitutionAdminMembership,
    PlatformAdminRole,
    TeacherProfile,
    User,
    UserAuthIdentity,
)
from app.providers.email import MockEmailProvider
from app.providers.sms import MockSmsProvider
from app.services.invitation import create_invitation


DEV_PLATFORM_EMAIL = "dev.platform@coiny.example"
DEV_PLATFORM_PASS = "DevPlatformPass123!"

DEV_ADMIN_EMAIL = "dev.admin@vidyasagar-dev.example"
DEV_ADMIN_PHONE = "+919876543210"
DEV_ADMIN_PASS = "DevAdminPass123!"

DEV_TEACHER_EMAIL = "dev.teacher@vidyasagar-dev.example"
DEV_TEACHER_PHONE = "+919811112222"
DEV_TEACHER_PASS = "DevTeacherPass123!"

DEV_INVITED_TEACHER_EMAIL = "new.teacher@vidyasagar-dev.example"


def _ensure_user(
    db,
    *,
    full_name: str,
    email: str,
    password: str,
    phone: str | None = None,
) -> User:
    user = db.execute(select(User).where(User.primary_email == email)).scalar_one_or_none()
    if user is None:
        user = User(
            full_name=full_name,
            primary_email=email,
            email_verified=True,
            primary_phone=phone,
            phone_verified=bool(phone),
            password_hash=hash_password(password),
            status=UserStatus.ACTIVE.value,
        )
        db.add(user)
        db.flush()
    else:
        user.full_name = full_name
        user.email_verified = True
        if phone and not user.primary_phone:
            user.primary_phone = phone
            user.phone_verified = True
        if not user.password_hash:
            user.password_hash = hash_password(password)
        user.status = UserStatus.ACTIVE.value

    def _ensure_id(provider_type: AuthProviderType, subject: str) -> None:
        existing = db.execute(
            select(UserAuthIdentity).where(
                UserAuthIdentity.provider_type == provider_type.value,
                UserAuthIdentity.provider_subject == subject,
            )
        ).scalar_one_or_none()
        if existing is None:
            db.add(
                UserAuthIdentity(
                    user_id=user.id,
                    provider_type=provider_type.value,
                    provider_subject=subject,
                    identifier=subject,
                    is_verified=True,
                )
            )

    _ensure_id(AuthProviderType.EMAIL_PASSWORD, email)
    _ensure_id(AuthProviderType.EMAIL_OTP, email)
    if phone:
        _ensure_id(AuthProviderType.PHONE_OTP, phone)
    return user


def main() -> None:
    parser = argparse.ArgumentParser(description="Seed development-only Coiny test data.")
    parser.add_argument(
        "--skip-sample-invitation",
        action="store_true",
        help="Do not create a fresh pending teacher invitation token.",
    )
    args = parser.parse_args()

    settings = get_settings()
    if settings.app_env == "production":
        print(
            "REFUSED: seed_dev_data.py cannot run when APP_ENV=production.",
            file=sys.stderr,
        )
        sys.exit(1)

    with SessionLocal() as db:
        # 1. Platform Administrator
        platform_user = _ensure_user(
            db,
            full_name="Dev Platform Administrator",
            email=DEV_PLATFORM_EMAIL,
            password=DEV_PLATFORM_PASS,
        )
        platform_role = db.execute(
            select(PlatformAdminRole).where(PlatformAdminRole.user_id == platform_user.id)
        ).scalar_one_or_none()
        if platform_role is None:
            db.add(
                PlatformAdminRole(
                    user_id=platform_user.id,
                    is_active=True,
                    notes="Development seed account",
                )
            )
        else:
            platform_role.is_active = True

        # 2. Verified Institution
        inst = db.execute(
            select(Institution).where(Institution.code == "vidya-sagar-dev")
        ).scalar_one_or_none()
        if inst is None:
            inst = Institution(
                name="Vidya Sagar Dev Centre",
                code="vidya-sagar-dev",
                status=InstitutionStatus.VERIFIED.value,
                contact_email="office@vidyasagar-dev.example",
                contact_phone="+914422334455",
                address="1 Ranjith Road, Kotturpuram, Chennai (Dev Sample)",
                verified_at=utc_now(),
                verified_by_user_id=platform_user.id,
            )
            db.add(inst)
            db.flush()
        else:
            inst.status = InstitutionStatus.VERIFIED.value
            if inst.verified_at is None:
                inst.verified_at = utc_now()

        # 3. Institution Administrator
        admin_user = _ensure_user(
            db,
            full_name="Dev Institution Admin",
            email=DEV_ADMIN_EMAIL,
            password=DEV_ADMIN_PASS,
            phone=DEV_ADMIN_PHONE,
        )
        admin_mem = db.execute(
            select(InstitutionAdminMembership).where(
                InstitutionAdminMembership.user_id == admin_user.id,
                InstitutionAdminMembership.institution_id == inst.id,
            )
        ).scalar_one_or_none()
        if admin_mem is None:
            db.add(
                InstitutionAdminMembership(
                    user_id=admin_user.id,
                    institution_id=inst.id,
                    is_active=True,
                )
            )
        else:
            admin_mem.is_active = True

        # 4. Clusters
        def _ensure_cluster(name: str, description: str) -> Cluster:
            c = db.execute(
                select(Cluster).where(
                    Cluster.institution_id == inst.id,
                    Cluster.name == name,
                )
            ).scalar_one_or_none()
            if c is None:
                c = Cluster(
                    institution_id=inst.id,
                    name=name,
                    description=description,
                    is_active=True,
                )
                db.add(c)
                db.flush()
            return c

        cluster_1a = _ensure_cluster("Grade 1 - A", "Coin recognition and counting basics")
        cluster_2b = _ensure_cluster("Grade 2 - B", "Currency notes, change, and My Market")

        # 5. Teacher assigned to Grade 1 - A
        teacher_user = _ensure_user(
            db,
            full_name="Dev Teacher Meera",
            email=DEV_TEACHER_EMAIL,
            password=DEV_TEACHER_PASS,
            phone=DEV_TEACHER_PHONE,
        )
        teacher_profile = db.execute(
            select(TeacherProfile).where(
                TeacherProfile.user_id == teacher_user.id,
                TeacherProfile.institution_id == inst.id,
            )
        ).scalar_one_or_none()
        if teacher_profile is None:
            teacher_profile = TeacherProfile(
                user_id=teacher_user.id,
                institution_id=inst.id,
                display_name="Dev Teacher Meera",
                is_active=True,
            )
            db.add(teacher_profile)
            db.flush()
        else:
            teacher_profile.is_active = True

        t_mem = db.execute(
            select(TeacherClusterMembership).where(
                TeacherClusterMembership.teacher_profile_id == teacher_profile.id,
                TeacherClusterMembership.cluster_id == cluster_1a.id,
            )
        ).scalar_one_or_none()
        if t_mem is None:
            db.add(
                TeacherClusterMembership(
                    teacher_profile_id=teacher_profile.id,
                    cluster_id=cluster_1a.id,
                    can_manage_students=True,
                )
            )

        # 6. Sample Students
        def _ensure_student(
            display_name: str,
            grade: str,
            cluster: Cluster,
            progress: dict,
        ) -> StudentProfile:
            s = db.execute(
                select(StudentProfile).where(
                    StudentProfile.institution_id == inst.id,
                    StudentProfile.display_name == display_name,
                )
            ).scalar_one_or_none()
            if s is None:
                s = StudentProfile(
                    institution_id=inst.id,
                    display_name=display_name,
                    learning_grade=grade,
                    accessibility_preferences={
                        "text_size": "large",
                        "preferred_language": "en",
                    },
                    progress_summary=progress,
                )
                db.add(s)
                db.flush()
                db.add(
                    StudentClusterMembership(
                        student_profile_id=s.id,
                        cluster_id=cluster.id,
                    )
                )
            return s

        student_1 = _ensure_student(
            "Aarav (Dev)",
            "class_1",
            cluster_1a,
            {"completed_activities": 3, "last_activity_at": "2027-01-01"},
        )
        student_2 = _ensure_student(
            "Divya (Dev)",
            "class_2",
            cluster_2b,
            {"completed_activities": 1, "last_activity_at": "2027-01-01"},
        )

        db.commit()

        sample_invite_token = None
        if not args.skip_sample_invitation:
            _, sample_invite_token = create_invitation(
                db,
                institution_id=inst.id,
                invited_role=InvitedRole.TEACHER,
                target_name="Invited Teacher Ravi (Dev)",
                target_email=DEV_INVITED_TEACHER_EMAIL,
                target_phone=None,
                assigned_cluster_ids=[cluster_1a.id],
                can_manage_students=True,
                created_by_user_id=admin_user.id,
                settings=settings,
                email_provider=MockEmailProvider(),
                sms_provider=MockSmsProvider(),
            )

        print("\n=== Coiny Development Seed Ready (DEV ONLY) ===")
        print(f"Institution      : {inst.name} (id={inst.id}, code={inst.code})")
        print(f"Clusters         : {cluster_1a.name} ({cluster_1a.id}), {cluster_2b.name} ({cluster_2b.id})")
        print(f"Sample Students  : {student_1.display_name} ({student_1.id}), {student_2.display_name} ({student_2.id})")
        print("\nDevelopment Login Accounts:")
        print(f"  Platform Admin   : {DEV_PLATFORM_EMAIL}  |  {DEV_PLATFORM_PASS}")
        print(f"  Institution Admin: {DEV_ADMIN_EMAIL}     |  {DEV_ADMIN_PASS}  (phone: {DEV_ADMIN_PHONE})")
        print(f"  Teacher          : {DEV_TEACHER_EMAIL}   |  {DEV_TEACHER_PASS} (phone: {DEV_TEACHER_PHONE})")
        if sample_invite_token:
            print("\nFresh Pending Teacher Invitation (for testing 'Activate your account'):")
            print(f"  Registered Email : {DEV_INVITED_TEACHER_EMAIL}")
            print(f"  Invitation Token : {sample_invite_token}")
        print("\nTip: While running locally with APP_ENV=development and mock email/SMS,")
        print("dispatched OTPs & invitation tokens are also saved in backend/dev_outbox.log.\n")


if __name__ == "__main__":
    main()
