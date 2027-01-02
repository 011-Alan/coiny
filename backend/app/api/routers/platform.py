from typing import Annotated

from fastapi import APIRouter, Depends, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import (
    RequestContext,
    get_email_provider,
    get_request_context,
    get_sms_provider,
    require_platform_admin,
)
from app.core.config import Settings, get_settings
from app.core.database import get_db
from app.core.exceptions import ConflictError, NotFoundError
from app.core.security import normalize_email, utc_now
from app.models.enums import InstitutionStatus, InvitedRole, UserStatus
from app.models.institution import Institution
from app.models.user import User
from app.providers.email import EmailProvider
from app.providers.sms import SmsProvider
from app.schemas.auth import MessageResponse
from app.schemas.invitation import InvitationResponse
from app.schemas.rbac import (
    InstitutionCreateRequest,
    InstitutionResponse,
    InstitutionStatusUpdateRequest,
    InstitutionUpdateRequest,
    UserStatusUpdateRequest,
)
from app.services.audit import record_audit_event
from app.services.invitation import (
    list_institution_invitations,
    resend_invitation,
    revoke_invitation,
)
from app.services.session import revoke_all_user_sessions

router = APIRouter(prefix="/platform", tags=["platform-admin"])


def _institution_to_response(institution: Institution) -> InstitutionResponse:
    return InstitutionResponse(
        id=institution.id,
        name=institution.name,
        code=institution.code,
        status=institution.status,
        contact_email=institution.contact_email,
        contact_phone=institution.contact_phone,
        address=institution.address,
        verified_at=institution.verified_at,
        created_at=institution.created_at,
    )


def _clean_optional_text(value: str | None) -> str | None:
    if value is None:
        return None
    cleaned = value.strip()
    return cleaned if cleaned else None


@router.post("/institutions", response_model=InstitutionResponse, status_code=status.HTTP_201_CREATED)
def create_institution(
    payload: InstitutionCreateRequest,
    db: Annotated[Session, Depends(get_db)],
    admin_user: Annotated[User, Depends(require_platform_admin)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> InstitutionResponse:
    code = payload.code.strip().lower()
    existing = db.execute(select(Institution).where(Institution.code == code)).scalar_one_or_none()
    if existing is not None:
        raise ConflictError("An institution with this code already exists.", code="institution_code_exists")

    institution = Institution(
        name=payload.name.strip(),
        code=code,
        status=InstitutionStatus.PENDING_VERIFICATION.value,
        contact_email=normalize_email(payload.contact_email) if payload.contact_email else None,
        contact_phone=_clean_optional_text(payload.contact_phone),
        address=_clean_optional_text(payload.address),
    )
    db.add(institution)
    db.flush()

    record_audit_event(
        db,
        event_type="institution.created",
        success=True,
        actor_user_id=admin_user.id,
        institution_id=institution.id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={"code": institution.code},
    )
    db.commit()
    return _institution_to_response(institution)


@router.patch("/institutions/{institution_id}", response_model=InstitutionResponse)
def update_institution(
    institution_id: str,
    payload: InstitutionUpdateRequest,
    db: Annotated[Session, Depends(get_db)],
    admin_user: Annotated[User, Depends(require_platform_admin)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> InstitutionResponse:
    institution = db.get(Institution, institution_id)
    if institution is None:
        raise NotFoundError("Institution not found.", code="institution_not_found")

    fields_set = payload.model_fields_set
    if "name" in fields_set and payload.name is not None:
        institution.name = payload.name.strip()
    if "contact_email" in fields_set:
        institution.contact_email = (
            normalize_email(payload.contact_email) if payload.contact_email else None
        )
    if "contact_phone" in fields_set:
        institution.contact_phone = _clean_optional_text(payload.contact_phone)
    if "address" in fields_set:
        institution.address = _clean_optional_text(payload.address)

    record_audit_event(
        db,
        event_type="institution.updated",
        success=True,
        actor_user_id=admin_user.id,
        institution_id=institution.id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={"updated_fields": sorted(fields_set)},
    )
    db.commit()
    return _institution_to_response(institution)


@router.post("/institutions/{institution_id}/verify", response_model=InstitutionResponse)
def verify_institution(
    institution_id: str,
    db: Annotated[Session, Depends(get_db)],
    admin_user: Annotated[User, Depends(require_platform_admin)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> InstitutionResponse:
    institution = db.get(Institution, institution_id)
    if institution is None:
        raise NotFoundError("Institution not found.", code="institution_not_found")

    institution.status = InstitutionStatus.VERIFIED.value
    institution.verified_at = utc_now()
    institution.verified_by_user_id = admin_user.id

    record_audit_event(
        db,
        event_type="institution.verified",
        success=True,
        actor_user_id=admin_user.id,
        institution_id=institution.id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    db.commit()
    return _institution_to_response(institution)


@router.patch("/institutions/{institution_id}/status", response_model=InstitutionResponse)
def update_institution_status(
    institution_id: str,
    payload: InstitutionStatusUpdateRequest,
    db: Annotated[Session, Depends(get_db)],
    admin_user: Annotated[User, Depends(require_platform_admin)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> InstitutionResponse:
    institution = db.get(Institution, institution_id)
    if institution is None:
        raise NotFoundError("Institution not found.", code="institution_not_found")

    previous_status = institution.status
    institution.status = payload.status
    if payload.status == InstitutionStatus.VERIFIED.value and institution.verified_at is None:
        institution.verified_at = utc_now()
        institution.verified_by_user_id = admin_user.id

    record_audit_event(
        db,
        event_type="institution.status_updated",
        success=True,
        actor_user_id=admin_user.id,
        institution_id=institution.id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={"previous_status": previous_status, "new_status": payload.status},
    )
    db.commit()
    return _institution_to_response(institution)


@router.get("/institutions", response_model=list[InstitutionResponse])
def list_institutions(
    db: Annotated[Session, Depends(get_db)],
    _admin_user: Annotated[User, Depends(require_platform_admin)],
) -> list[InstitutionResponse]:
    institutions = db.execute(select(Institution).order_by(Institution.created_at)).scalars().all()
    return [_institution_to_response(i) for i in institutions]


@router.get("/institutions/{institution_id}/invitations", response_model=list[InvitationResponse])
def list_platform_institution_admin_invitations(
    institution_id: str,
    db: Annotated[Session, Depends(get_db)],
    _admin_user: Annotated[User, Depends(require_platform_admin)],
) -> list[InvitationResponse]:
    """List Institution Administrator invitations for onboarding visibility."""
    if db.get(Institution, institution_id) is None:
        raise NotFoundError("Institution not found.", code="institution_not_found")
    invitations = list_institution_invitations(
        db,
        institution_id=institution_id,
        invited_role=InvitedRole.INSTITUTION_ADMIN,
    )
    return [
        InvitationResponse(
            id=inv.id,
            institution_id=inv.institution_id,
            invited_role=inv.invited_role,
            target_name=inv.target_name,
            target_email=inv.target_email,
            target_phone=inv.target_phone,
            assigned_cluster_ids=list(inv.assigned_cluster_ids),
            can_manage_students=inv.can_manage_students,
            status=inv.status,
            expires_at=inv.expires_at,
            created_at=inv.created_at,
        )
        for inv in invitations
    ]


@router.post(
    "/institutions/{institution_id}/invitations/{invitation_id}/resend",
    response_model=InvitationResponse,
)
def resend_platform_institution_admin_invitation(
    institution_id: str,
    invitation_id: str,
    db: Annotated[Session, Depends(get_db)],
    admin_user: Annotated[User, Depends(require_platform_admin)],
    settings: Annotated[Settings, Depends(get_settings)],
    email_provider: Annotated[EmailProvider, Depends(get_email_provider)],
    sms_provider: Annotated[SmsProvider, Depends(get_sms_provider)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> InvitationResponse:
    """Resend an Institution Administrator invitation (rotates token and invalidates prior token)."""
    inv, _ = resend_invitation(
        db,
        institution_id=institution_id,
        invitation_id=invitation_id,
        actor_user_id=admin_user.id,
        settings=settings,
        email_provider=email_provider,
        sms_provider=sms_provider,
        expected_role=InvitedRole.INSTITUTION_ADMIN,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return InvitationResponse(
        id=inv.id,
        institution_id=inv.institution_id,
        invited_role=inv.invited_role,
        target_name=inv.target_name,
        target_email=inv.target_email,
        target_phone=inv.target_phone,
        assigned_cluster_ids=list(inv.assigned_cluster_ids),
        can_manage_students=inv.can_manage_students,
        status=inv.status,
        expires_at=inv.expires_at,
        created_at=inv.created_at,
        delivery_status=getattr(inv, "_delivery_status", None),
        delivery_detail=getattr(inv, "_delivery_detail", None),
    )


@router.post(
    "/institutions/{institution_id}/invitations/{invitation_id}/revoke",
    response_model=MessageResponse,
)
def revoke_platform_institution_admin_invitation(
    institution_id: str,
    invitation_id: str,
    db: Annotated[Session, Depends(get_db)],
    admin_user: Annotated[User, Depends(require_platform_admin)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    """Revoke an Institution Administrator invitation."""
    revoke_invitation(
        db,
        institution_id=institution_id,
        invitation_id=invitation_id,
        actor_user_id=admin_user.id,
        expected_role=InvitedRole.INSTITUTION_ADMIN,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(message="Institution administrator invitation revoked.")


@router.patch("/users/{user_id}/status", response_model=MessageResponse)
def update_user_status(
    user_id: str,
    payload: UserStatusUpdateRequest,
    db: Annotated[Session, Depends(get_db)],
    admin_user: Annotated[User, Depends(require_platform_admin)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    target = db.get(User, user_id)
    if target is None:
        raise NotFoundError("User not found.", code="user_not_found")

    previous_status = target.status
    target.status = payload.status

    if payload.status == UserStatus.SUSPENDED.value:
        revoke_all_user_sessions(
            db,
            user_id=target.id,
            reason="account_suspended",
            actor_user_id=admin_user.id,
            ip_address=ctx.ip_address,
            user_agent=ctx.user_agent,
        )
        event_type = "account.suspended"
    else:
        event_type = "account.reactivated"

    record_audit_event(
        db,
        event_type=event_type,
        success=True,
        actor_user_id=admin_user.id,
        target_user_id=target.id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={"previous_status": previous_status, "new_status": payload.status},
    )
    db.commit()
    return MessageResponse(message=f"User status updated to {payload.status}.")
