from typing import Annotated

from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from app.api.deps import (
    RequestContext,
    get_current_user,
    get_email_provider,
    get_request_context,
    get_sms_provider,
    is_institution_admin,
    is_platform_admin,
)
from app.core.config import Settings, get_settings
from app.core.database import get_db
from app.core.exceptions import AuthorizationError
from app.models.enums import InvitedRole
from app.models.user import User
from app.providers.email import EmailProvider
from app.providers.sms import SmsProvider
from app.schemas.invitation import (
    InvitationAcceptRequest,
    InvitationAcceptResponse,
    InvitationCreateRequest,
    InvitationResponse,
    InvitationVerifyRequest,
    InvitationVerifyResponse,
)
from app.services.invitation import (
    accept_invitation,
    create_invitation,
    verify_invitation_token,
)

router = APIRouter(prefix="/invitations", tags=["invitations"])


@router.post("", response_model=InvitationResponse, status_code=status.HTTP_201_CREATED)
def create_user_invitation(
    payload: InvitationCreateRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    settings: Annotated[Settings, Depends(get_settings)],
    email_provider: Annotated[EmailProvider, Depends(get_email_provider)],
    sms_provider: Annotated[SmsProvider, Depends(get_sms_provider)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> InvitationResponse:
    """Create a controlled invitation.
    - Teacher invitations require Institution Administrator privileges for the target institution.
    - Institution Administrator invitations require Platform Administrator privileges.
    """
    if payload.invited_role == InvitedRole.TEACHER:
        if not is_institution_admin(db, current_user.id, payload.institution_id):
            raise AuthorizationError(
                "Only an institution administrator for this institution can invite teachers.",
                code="institution_admin_required",
            )
    elif payload.invited_role == InvitedRole.INSTITUTION_ADMIN:
        if not is_platform_admin(db, current_user.id):
            raise AuthorizationError(
                "Only a platform administrator can invite institution administrators.",
                code="platform_admin_required",
            )

    invitation, _raw_token = create_invitation(
        db,
        institution_id=payload.institution_id,
        invited_role=payload.invited_role,
        target_name=payload.target_name,
        target_email=payload.target_email,
        target_phone=payload.target_phone,
        assigned_cluster_ids=payload.assigned_cluster_ids,
        can_manage_students=payload.can_manage_students,
        created_by_user_id=current_user.id,
        settings=settings,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return InvitationResponse(
        id=invitation.id,
        institution_id=invitation.institution_id,
        invited_role=invitation.invited_role,
        target_name=invitation.target_name,
        target_email=invitation.target_email,
        target_phone=invitation.target_phone,
        assigned_cluster_ids=list(invitation.assigned_cluster_ids),
        can_manage_students=invitation.can_manage_students,
        status=invitation.status,
        expires_at=invitation.expires_at,
        created_at=invitation.created_at,
        delivery_status=getattr(invitation, "_delivery_status", None),
        delivery_detail=getattr(invitation, "_delivery_detail", None),
    )


@router.post("/verify", response_model=InvitationVerifyResponse)
def verify_invitation(
    payload: InvitationVerifyRequest,
    db: Annotated[Session, Depends(get_db)],
) -> InvitationVerifyResponse:
    invitation, institution = verify_invitation_token(db, raw_token=payload.token)
    return InvitationVerifyResponse(
        invitation_id=invitation.id,
        institution_id=institution.id,
        institution_name=institution.name,
        invited_role=invitation.invited_role,
        target_name=invitation.target_name,
        has_registered_email=bool(invitation.target_email),
        has_registered_phone=bool(invitation.target_phone),
        expires_at=invitation.expires_at,
    )


@router.post("/accept", response_model=InvitationAcceptResponse)
def accept_user_invitation(
    payload: InvitationAcceptRequest,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> InvitationAcceptResponse:
    user, invitation = accept_invitation(
        db,
        raw_token=payload.token,
        contact_email=payload.contact_email,
        contact_phone=payload.contact_phone,
        password=payload.password,
        full_name=payload.full_name,
        settings=settings,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return InvitationAcceptResponse(
        user_id=user.id,
        full_name=user.full_name,
        status=user.status,
        invited_role=invitation.invited_role,
        institution_id=invitation.institution_id,
        message="Invitation accepted and account activated.",
    )
