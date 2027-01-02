from typing import Annotated

from fastapi import APIRouter, Depends, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import (
    RequestContext,
    get_current_user,
    get_email_provider,
    get_google_verifier,
    get_limiter,
    get_request_context,
    get_sms_provider,
    is_platform_admin,
)
from app.core.config import Settings, get_settings
from app.core.database import get_db
from app.core.rate_limit import RateLimiter
from app.models.student import TeacherClusterMembership
from app.models.user import InstitutionAdminMembership, TeacherProfile, User, UserAuthIdentity
from app.providers.email import EmailProvider
from app.providers.google_oidc import GoogleTokenVerifier
from app.providers.sms import SmsProvider
from app.schemas.account import (
    AuthIdentitySummary,
    LinkEmailConfirmRequest,
    LinkEmailRequest,
    LinkGoogleRequest,
    LinkPhoneConfirmRequest,
    LinkPhoneRequest,
    TeacherScopeSummary,
    UserMeResponse,
    UserPermissionsResponse,
)
from app.schemas.auth import MessageResponse
from app.services.auth import (
    confirm_link_email,
    confirm_link_phone,
    link_google_identity,
    request_link_email,
    request_link_phone,
    unlink_auth_identity,
)

router = APIRouter(prefix="/users", tags=["account"])


@router.get("/me", response_model=UserMeResponse)
def get_me(
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
) -> UserMeResponse:
    identities = db.execute(
        select(UserAuthIdentity).where(UserAuthIdentity.user_id == current_user.id)
    ).scalars().all()
    return UserMeResponse(
        id=current_user.id,
        full_name=current_user.full_name,
        primary_email=current_user.primary_email,
        email_verified=current_user.email_verified,
        primary_phone=current_user.primary_phone,
        phone_verified=current_user.phone_verified,
        status=current_user.status,
        has_password=bool(current_user.password_hash),
        identities=[
            AuthIdentitySummary(
                id=i.id,
                provider_type=i.provider_type,
                identifier=i.identifier,
                is_verified=i.is_verified,
                linked_at=i.linked_at,
            )
            for i in identities
        ],
        created_at=current_user.created_at,
        last_login_at=current_user.last_login_at,
    )


@router.get("/me/permissions", response_model=UserPermissionsResponse)
def get_my_permissions(
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
) -> UserPermissionsResponse:
    admin_ids = db.execute(
        select(InstitutionAdminMembership.institution_id).where(
            InstitutionAdminMembership.user_id == current_user.id,
            InstitutionAdminMembership.is_active.is_(True),
        )
    ).scalars().all()

    teacher_profiles = db.execute(
        select(TeacherProfile).where(
            TeacherProfile.user_id == current_user.id,
            TeacherProfile.is_active.is_(True),
        )
    ).scalars().all()

    teacher_scopes: list[TeacherScopeSummary] = []
    for tp in teacher_profiles:
        memberships = db.execute(
            select(TeacherClusterMembership).where(
                TeacherClusterMembership.teacher_profile_id == tp.id
            )
        ).scalars().all()
        teacher_scopes.append(
            TeacherScopeSummary(
                teacher_profile_id=tp.id,
                institution_id=tp.institution_id,
                cluster_ids=[m.cluster_id for m in memberships],
                manageable_cluster_ids=[m.cluster_id for m in memberships if m.can_manage_students],
            )
        )

    return UserPermissionsResponse(
        user_id=current_user.id,
        is_platform_admin=is_platform_admin(db, current_user.id),
        institution_admin_ids=list(admin_ids),
        teacher_scopes=teacher_scopes,
    )


@router.post("/me/link-google", response_model=AuthIdentitySummary)
def link_google(
    payload: LinkGoogleRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    google_verifier: Annotated[GoogleTokenVerifier, Depends(get_google_verifier)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> AuthIdentitySummary:
    identity = link_google_identity(
        db,
        user=current_user,
        id_token=payload.id_token,
        google_verifier=google_verifier,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return AuthIdentitySummary(
        id=identity.id,
        provider_type=identity.provider_type,
        identifier=identity.identifier,
        is_verified=identity.is_verified,
        linked_at=identity.linked_at,
    )


@router.post("/me/link-email", response_model=MessageResponse, status_code=status.HTTP_202_ACCEPTED)
def link_email_start(
    payload: LinkEmailRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    email_provider: Annotated[EmailProvider, Depends(get_email_provider)],
    sms_provider: Annotated[SmsProvider, Depends(get_sms_provider)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    """Initiate email linking/change by sending a verification OTP to the new email."""
    request_link_email(
        db,
        user=current_user,
        new_email=payload.email,
        settings=settings,
        rate_limiter=rate_limiter,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(message="Verification code sent to the requested email address.")


@router.post("/me/link-email/confirm", response_model=MessageResponse)
def link_email_confirm(
    payload: LinkEmailConfirmRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    confirm_link_email(
        db,
        user=current_user,
        new_email=payload.email,
        code=payload.code,
        password=payload.password,
        settings=settings,
        rate_limiter=rate_limiter,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(message="Email verified and linked to your account.")


@router.post("/me/link-phone", response_model=MessageResponse, status_code=status.HTTP_202_ACCEPTED)
def link_phone_start(
    payload: LinkPhoneRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    email_provider: Annotated[EmailProvider, Depends(get_email_provider)],
    sms_provider: Annotated[SmsProvider, Depends(get_sms_provider)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    """Initiate phone linking/change by sending an SMS OTP to the new phone number."""
    request_link_phone(
        db,
        user=current_user,
        new_phone=payload.phone,
        settings=settings,
        rate_limiter=rate_limiter,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(message="Verification code sent to the requested phone number.")


@router.post("/me/link-phone/confirm", response_model=MessageResponse)
def link_phone_confirm(
    payload: LinkPhoneConfirmRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    confirm_link_phone(
        db,
        user=current_user,
        new_phone=payload.phone,
        code=payload.code,
        settings=settings,
        rate_limiter=rate_limiter,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(message="Phone number verified and linked to your account.")


@router.delete("/me/identities/{identity_id}", response_model=MessageResponse)
def unlink_identity(
    identity_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    """Unlink an authentication method while requiring at least one verified method to remain."""
    unlink_auth_identity(
        db,
        user=current_user,
        identity_id=identity_id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(message="Authentication method unlinked from your account.")
