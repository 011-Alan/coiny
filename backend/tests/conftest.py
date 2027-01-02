from collections.abc import Generator
from datetime import timedelta
import re

from fastapi.testclient import TestClient
import pytest
from sqlalchemy import create_engine
from sqlalchemy.orm import Session, sessionmaker
from sqlalchemy.pool import StaticPool

from app.api.deps import (
    get_email_provider,
    get_google_verifier,
    get_limiter,
    get_sms_provider,
)
from app.core.config import Settings, get_settings
from app.core.database import Base, get_db
from app.core.exceptions import AuthenticationError
from app.core.rate_limit import InMemoryRateLimiter
from app.core.security import hash_password, utc_now
from app.main import create_app
import app.models  # noqa: F401
from app.models.enums import (
    AuthProviderType,
    InstitutionStatus,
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
from app.providers.google_oidc import GoogleIdentityClaims
from app.providers.sms import MockSmsProvider


class FakeGoogleVerifier:
    """Deterministic mock Google OIDC verifier for automated tests."""

    def __init__(self) -> None:
        self.tokens: dict[str, GoogleIdentityClaims | Exception] = {}

    def register_valid(
        self,
        raw_token: str,
        *,
        subject: str,
        email: str,
        email_verified: bool = True,
        name: str | None = None,
    ) -> None:
        self.tokens[raw_token] = GoogleIdentityClaims(
            subject=subject,
            email=email.lower(),
            email_verified=email_verified,
            name=name,
        )

    def register_error(self, raw_token: str, exc: Exception) -> None:
        self.tokens[raw_token] = exc

    def verify_id_token(self, raw_id_token: str) -> GoogleIdentityClaims:
        result = self.tokens.get(raw_id_token)
        if result is None:
            raise AuthenticationError("Invalid Google ID token.", code="invalid_google_token")
        if isinstance(result, Exception):
            raise result
        if not result.email_verified:
            raise AuthenticationError(
                "Google account must provide a verified email address.",
                code="google_email_unverified",
            )
        return result


def extract_otp_from_text(text: str) -> str:
    match = re.search(r"\b(\d{6})\b", text)
    assert match is not None, f"Could not find 6-digit OTP in: {text}"
    return match.group(1)


def extract_invite_token_from_text(text: str) -> str:
    match = re.search(r"Invitation token:\s*(\S+)", text)
    assert match is not None, f"Could not find invitation token in: {text}"
    return match.group(1)


@pytest.fixture()
def test_settings() -> Settings:
    return Settings(
        app_env="test",
        database_url="sqlite+pysqlite:///:memory:",
        jwt_secret_key="test-secret-key-at-least-32-characters-long-123456",
        cookie_secure=False,
        otp_resend_cooldown_seconds=0,
        rate_limit_login_max_attempts=5,
        rate_limit_otp_max_requests=20,
        google_client_ids="test-google-client-id.apps.googleusercontent.com",
        email_provider="mock",
        sms_provider="mock",
    )


@pytest.fixture()
def db_session() -> Generator[Session, None, None]:
    engine = create_engine(
        "sqlite+pysqlite:///:memory:",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    Base.metadata.create_all(bind=engine)
    TestingSessionLocal = sessionmaker(
        bind=engine, autocommit=False, autoflush=False, expire_on_commit=False
    )
    session = TestingSessionLocal()
    try:
        yield session
    finally:
        session.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


@pytest.fixture()
def email_provider() -> MockEmailProvider:
    return MockEmailProvider(capture_messages=True)


@pytest.fixture()
def sms_provider() -> MockSmsProvider:
    return MockSmsProvider(capture_messages=True)


@pytest.fixture()
def google_verifier() -> FakeGoogleVerifier:
    return FakeGoogleVerifier()


@pytest.fixture()
def rate_limiter() -> InMemoryRateLimiter:
    return InMemoryRateLimiter()


@pytest.fixture()
def client(
    db_session: Session,
    test_settings: Settings,
    email_provider: MockEmailProvider,
    sms_provider: MockSmsProvider,
    google_verifier: FakeGoogleVerifier,
    rate_limiter: InMemoryRateLimiter,
) -> Generator[TestClient, None, None]:
    app = create_app(test_settings)

    def _override_db():
        yield db_session

    app.dependency_overrides[get_db] = _override_db
    app.dependency_overrides[get_settings] = lambda: test_settings
    app.dependency_overrides[get_email_provider] = lambda: email_provider
    app.dependency_overrides[get_sms_provider] = lambda: sms_provider
    app.dependency_overrides[get_google_verifier] = lambda: google_verifier
    app.dependency_overrides[get_limiter] = lambda: rate_limiter

    with TestClient(app) as test_client:
        yield test_client


@pytest.fixture()
def seed_world(db_session: Session) -> dict:
    """Seed two isolated institutions, clusters, users, teachers, admins, and students."""
    # Platform Admin
    platform_admin = User(
        full_name="Platform Admin",
        primary_email="platform@coiny.example",
        email_verified=True,
        password_hash=hash_password("PlatformPass123!"),
        status=UserStatus.ACTIVE.value,
    )
    db_session.add(platform_admin)
    db_session.flush()
    db_session.add(PlatformAdminRole(user_id=platform_admin.id, is_active=True))

    # Institution A & B
    inst_a = Institution(
        name="Sunrise School",
        code="sunrise",
        status=InstitutionStatus.VERIFIED.value,
        verified_at=utc_now(),
    )
    inst_b = Institution(
        name="Horizon Academy",
        code="horizon",
        status=InstitutionStatus.VERIFIED.value,
        verified_at=utc_now(),
    )
    db_session.add_all([inst_a, inst_b])
    db_session.flush()

    cluster_a1 = Cluster(institution_id=inst_a.id, name="Grade 1 - A")
    cluster_a2 = Cluster(institution_id=inst_a.id, name="Grade 2 - B")
    cluster_b1 = Cluster(institution_id=inst_b.id, name="Horizon Class 1")
    db_session.add_all([cluster_a1, cluster_a2, cluster_b1])
    db_session.flush()

    # Institution A Admin
    admin_a = User(
        full_name="Admin Sunrise",
        primary_email="admin.a@sunrise.example",
        email_verified=True,
        primary_phone="+919876543210",
        phone_verified=True,
        password_hash=hash_password("AdminAPass123!"),
        status=UserStatus.ACTIVE.value,
    )
    # Institution B Admin
    admin_b = User(
        full_name="Admin Horizon",
        primary_email="admin.b@horizon.example",
        email_verified=True,
        password_hash=hash_password("AdminBPass123!"),
        status=UserStatus.ACTIVE.value,
    )
    # Teacher A (assigned ONLY to cluster_a1, NOT cluster_a2 or inst_b)
    teacher_a = User(
        full_name="Teacher Meera",
        primary_email="meera@sunrise.example",
        email_verified=True,
        primary_phone="+919811112222",
        phone_verified=True,
        password_hash=hash_password("TeacherAPass123!"),
        status=UserStatus.ACTIVE.value,
    )
    db_session.add_all([admin_a, admin_b, teacher_a])
    db_session.flush()

    db_session.add_all(
        [
            InstitutionAdminMembership(user_id=admin_a.id, institution_id=inst_a.id, is_active=True),
            InstitutionAdminMembership(user_id=admin_b.id, institution_id=inst_b.id, is_active=True),
            UserAuthIdentity(
                user_id=teacher_a.id,
                provider_type=AuthProviderType.EMAIL_PASSWORD.value,
                provider_subject="meera@sunrise.example",
                identifier="meera@sunrise.example",
                is_verified=True,
            ),
        ]
    )

    teacher_a_profile = TeacherProfile(
        user_id=teacher_a.id,
        institution_id=inst_a.id,
        display_name="Teacher Meera",
        is_active=True,
    )
    db_session.add(teacher_a_profile)
    db_session.flush()

    db_session.add(
        TeacherClusterMembership(
            teacher_profile_id=teacher_a_profile.id,
            cluster_id=cluster_a1.id,
            can_manage_students=True,
        )
    )

    # Students
    student_a1 = StudentProfile(
        institution_id=inst_a.id,
        display_name="Ananya",
        learning_grade="class_1",
        accessibility_preferences={"text_scale": 1.25},
        progress_summary={"coins_earned": 12},
    )
    student_a2 = StudentProfile(
        institution_id=inst_a.id,
        display_name="Karthik",
        learning_grade="class_2",
        accessibility_preferences={},
        progress_summary={"coins_earned": 5},
    )
    student_b1 = StudentProfile(
        institution_id=inst_b.id,
        display_name="Priya",
        learning_grade="kg",
        accessibility_preferences={},
        progress_summary={},
    )
    db_session.add_all([student_a1, student_a2, student_b1])
    db_session.flush()

    db_session.add_all(
        [
            StudentClusterMembership(student_profile_id=student_a1.id, cluster_id=cluster_a1.id),
            StudentClusterMembership(student_profile_id=student_a2.id, cluster_id=cluster_a2.id),
            StudentClusterMembership(student_profile_id=student_b1.id, cluster_id=cluster_b1.id),
        ]
    )
    db_session.commit()

    return {
        "platform_admin": platform_admin,
        "inst_a": inst_a,
        "inst_b": inst_b,
        "cluster_a1": cluster_a1,
        "cluster_a2": cluster_a2,
        "cluster_b1": cluster_b1,
        "admin_a": admin_a,
        "admin_b": admin_b,
        "teacher_a": teacher_a,
        "teacher_a_profile": teacher_a_profile,
        "student_a1": student_a1,
        "student_a2": student_a2,
        "student_b1": student_b1,
        "now": utc_now(),
        "past": utc_now() - timedelta(hours=2),
    }
