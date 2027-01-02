from dataclasses import dataclass
from typing import Annotated

from fastapi import Depends, Request
from fastapi.security import APIKeyHeader, HTTPAuthorizationCredentials, HTTPBearer
import jwt
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import Settings, get_settings
from app.core.database import get_db
from app.core.exceptions import AuthenticationError, AuthorizationError, NotFoundError
from app.core.rate_limit import RateLimiter, get_rate_limiter
from app.core.security import decode_access_token, ensure_utc, utc_now
from app.models.auth import UserSession
from app.models.enums import InstitutionStatus, UserStatus
from app.models.institution import Cluster, Institution
from app.models.student import (
    StudentClusterMembership,
    StudentDeviceRegistration,
    StudentProfile,
    TeacherClusterMembership,
)
from app.models.user import (
    InstitutionAdminMembership,
    PlatformAdminRole,
    TeacherProfile,
    User,
)
from app.providers.email import EmailProvider, build_email_provider
from app.providers.google_oidc import GoogleTokenVerifier, build_google_verifier
from app.providers.sms import SmsProvider, build_sms_provider
from app.services.device import authenticate_student_device


@dataclass(frozen=True)
class RequestContext:
    ip_address: str | None
    user_agent: str | None


@dataclass(frozen=True)
class AuthenticatedPrincipal:
    user: User
    session: UserSession


def get_request_context(request: Request) -> RequestContext:
    ip = request.client.host if request.client else None
    ua = request.headers.get("user-agent")
    return RequestContext(ip_address=ip, user_agent=ua)


def get_email_provider(
    settings: Annotated[Settings, Depends(get_settings)],
) -> EmailProvider:
    return build_email_provider(settings)


def get_sms_provider(
    settings: Annotated[Settings, Depends(get_settings)],
) -> SmsProvider:
    return build_sms_provider(settings)


def get_google_verifier(
    settings: Annotated[Settings, Depends(get_settings)],
) -> GoogleTokenVerifier:
    return build_google_verifier(settings)


def get_limiter() -> RateLimiter:
    return get_rate_limiter()


bearer_scheme = HTTPBearer(
    scheme_name="BearerAuth",
    bearerFormat="JWT",
    description=(
        "Paste the Coiny JWT access token returned by /api/v1/auth/login "
        "(Swagger adds the 'Bearer ' prefix automatically)."
    ),
    auto_error=False,
)

device_token_scheme = APIKeyHeader(
    name="X-Device-Token",
    scheme_name="DeviceTokenAuth",
    description="Paired student device token returned by POST /api/v1/institutions/{institution_id}/devices/pair.",
    auto_error=False,
)


def _extract_access_token(
    request: Request,
    settings: Settings,
    credentials: HTTPAuthorizationCredentials | None,
) -> str | None:
    if credentials is not None and credentials.credentials:
        return credentials.credentials.strip()
    cookie_token = request.cookies.get(settings.access_cookie_name)
    if cookie_token:
        return cookie_token.strip()
    return None


def get_current_principal(
    request: Request,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer_scheme)] = None,
) -> AuthenticatedPrincipal:
    raw_token = _extract_access_token(request, settings, credentials)
    if not raw_token:
        raise AuthenticationError(
            "Please sign in to continue.",
            code="missing_token",
        )

    try:
        payload = decode_access_token(raw_token, settings=settings)
    except jwt.ExpiredSignatureError as exc:
        raise AuthenticationError(
            "Your session has expired. Please sign in again.",
            code="token_expired",
        ) from exc
    except jwt.InvalidTokenError as exc:
        raise AuthenticationError(
            "Your sign-in session is invalid. Please sign in again.",
            code="invalid_token",
        ) from exc

    user_id = payload.get("sub")
    session_id = payload.get("sid")
    if not user_id or not session_id:
        raise AuthenticationError(
            "Your sign-in session is invalid. Please sign in again.",
            code="invalid_token",
        )

    session = db.get(UserSession, session_id)
    if (
        session is None
        or session.user_id != user_id
        or session.revoked_at is not None
        or ensure_utc(session.expires_at) <= utc_now()
    ):
        raise AuthenticationError(
            "Your session has expired or been signed out. Please sign in again.",
            code="session_revoked",
        )

    user = db.get(User, user_id)
    if user is None or user.status != UserStatus.ACTIVE.value:
        raise AuthenticationError(
            "Your account is not active. Please contact your administrator.",
            code="account_inactive",
        )

    return AuthenticatedPrincipal(user=user, session=session)


def get_current_user(
    principal: Annotated[AuthenticatedPrincipal, Depends(get_current_principal)],
) -> User:
    return principal.user


def get_current_student_device(
    db: Annotated[Session, Depends(get_db)],
    x_device_token: Annotated[str | None, Depends(device_token_scheme)] = None,
) -> StudentDeviceRegistration:
    if not x_device_token:
        raise AuthenticationError(
            "This device is not paired with a student profile.",
            code="missing_device_token",
        )
    return authenticate_student_device(db, raw_device_token=x_device_token)


# --- Backend-Enforced Role & Scope Authorisation Helpers ---


def is_platform_admin(db: Session, user_id: str) -> bool:
    role = db.execute(
        select(PlatformAdminRole).where(
            PlatformAdminRole.user_id == user_id,
            PlatformAdminRole.is_active.is_(True),
        )
    ).scalar_one_or_none()
    return role is not None


def is_institution_admin(db: Session, user_id: str, institution_id: str) -> bool:
    membership = db.execute(
        select(InstitutionAdminMembership).where(
            InstitutionAdminMembership.user_id == user_id,
            InstitutionAdminMembership.institution_id == institution_id,
            InstitutionAdminMembership.is_active.is_(True),
        )
    ).scalar_one_or_none()
    return membership is not None


def get_teacher_profile_for_institution(
    db: Session, user_id: str, institution_id: str
) -> TeacherProfile | None:
    return db.execute(
        select(TeacherProfile).where(
            TeacherProfile.user_id == user_id,
            TeacherProfile.institution_id == institution_id,
            TeacherProfile.is_active.is_(True),
        )
    ).scalar_one_or_none()


def get_teacher_cluster_membership(
    db: Session, teacher_profile_id: str, cluster_id: str
) -> TeacherClusterMembership | None:
    return db.execute(
        select(TeacherClusterMembership).where(
            TeacherClusterMembership.teacher_profile_id == teacher_profile_id,
            TeacherClusterMembership.cluster_id == cluster_id,
        )
    ).scalar_one_or_none()


def require_verified_institution(db: Session, institution_id: str) -> Institution:
    institution = db.get(Institution, institution_id)
    if institution is None:
        raise NotFoundError("Institution not found.", code="institution_not_found")
    if institution.status == InstitutionStatus.PENDING_VERIFICATION.value:
        raise AuthorizationError(
            "This institution is awaiting verification by a platform administrator.",
            code="institution_not_verified",
        )
    if institution.status == InstitutionStatus.SUSPENDED.value:
        raise AuthorizationError(
            "This institution is currently suspended. Please contact a platform administrator.",
            code="institution_suspended",
        )
    if institution.status != InstitutionStatus.VERIFIED.value:
        raise AuthorizationError(
            "This institution is not currently active.",
            code="institution_inactive",
        )
    return institution


def require_platform_admin(
    db: Annotated[Session, Depends(get_db)],
    user: Annotated[User, Depends(get_current_user)],
) -> User:
    if not is_platform_admin(db, user.id):
        raise AuthorizationError(
            "You do not have permission to perform this action. Platform administrator access is required.",
            code="platform_admin_required",
        )
    return user


def require_institution_admin(db: Session, user: User, institution_id: str) -> Institution:
    if not is_institution_admin(db, user.id, institution_id):
        raise AuthorizationError(
            "You do not have permission to manage this institution.",
            code="institution_admin_required",
        )
    return require_verified_institution(db, institution_id)


def require_cluster_access(
    db: Session,
    user: User,
    institution_id: str,
    cluster_id: str,
    *,
    require_manage: bool = False,
) -> Cluster:
    """Enforce that the user is an Institution Admin for this institution OR an authorised Teacher
    assigned to this cluster. Platform Admins are NOT granted routine access to child/cluster data."""
    cluster = db.get(Cluster, cluster_id)
    if cluster is None or cluster.institution_id != institution_id:
        raise NotFoundError("Cluster not found in this institution.", code="cluster_not_found")

    if is_institution_admin(db, user.id, institution_id):
        require_verified_institution(db, institution_id)
        return cluster

    teacher = get_teacher_profile_for_institution(db, user.id, institution_id)
    if teacher is not None:
        membership = get_teacher_cluster_membership(db, teacher.id, cluster_id)
        if membership is not None:
            if not require_manage or membership.can_manage_students:
                require_verified_institution(db, institution_id)
                return cluster

    raise AuthorizationError(
        "You do not have permission to access this cluster.",
        code="cluster_access_denied",
    )


def require_student_access(
    db: Session,
    user: User,
    institution_id: str,
    student_id: str,
    *,
    require_manage: bool = False,
) -> StudentProfile:
    """Enforce institution and cluster isolation when accessing or updating a student record."""
    student = db.get(StudentProfile, student_id)
    if student is None or student.institution_id != institution_id:
        raise NotFoundError("Student not found in this institution.", code="student_not_found")

    if is_institution_admin(db, user.id, institution_id):
        require_verified_institution(db, institution_id)
        return student

    teacher = get_teacher_profile_for_institution(db, user.id, institution_id)
    if teacher is not None:
        student_cluster_ids = db.execute(
            select(StudentClusterMembership.cluster_id).where(
                StudentClusterMembership.student_profile_id == student_id
            )
        ).scalars().all()
        if student_cluster_ids:
            query = select(TeacherClusterMembership).where(
                TeacherClusterMembership.teacher_profile_id == teacher.id,
                TeacherClusterMembership.cluster_id.in_(student_cluster_ids),
            )
            if require_manage:
                query = query.where(TeacherClusterMembership.can_manage_students.is_(True))
            if db.execute(query).scalars().first() is not None:
                require_verified_institution(db, institution_id)
                return student

    raise AuthorizationError(
        "You do not have permission to access this student record.",
        code="student_access_denied",
    )
