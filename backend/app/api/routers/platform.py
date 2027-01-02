import re
from typing import Annotated

from fastapi import APIRouter, Depends, Query, status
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
from app.core.exceptions import AppError, ConflictError, NotFoundError
from app.core.security import normalize_email, utc_now
from app.models.enums import (
    InstitutionRegistrationStatus,
    InstitutionStatus,
    InvitedRole,
    UserStatus,
)
from app.models.institution import Institution, InstitutionRegistrationRequest
from app.models.user import InstitutionAdminMembership, User
from app.providers.email import EmailProvider, render_branded_email_html
from app.providers.sms import SmsProvider
from app.schemas.auth import MessageResponse
from app.schemas.invitation import InvitationResponse
from app.schemas.rbac import (
    InstitutionAdminSummary,
    InstitutionCreateRequest,
    InstitutionRegistrationApproveRequest,
    InstitutionRegistrationRejectRequest,
    InstitutionRegistrationResponse,
    InstitutionResponse,
    InstitutionStatusUpdateRequest,
    InstitutionUpdateRequest,
    UserStatusUpdateRequest,
)
from app.services.audit import record_audit_event
from app.services.invitation import (
    create_invitation,
    list_institution_invitations,
    resend_invitation,
    revoke_invitation,
)
from app.services.session import revoke_all_user_sessions

router = APIRouter(prefix="/platform", tags=["platform-admin"])


def _institution_to_response(
    institution: Institution,
    *,
    db: Session | None = None,
) -> InstitutionResponse:
    admins: list[InstitutionAdminSummary] = []
    if db is not None:
        rows = db.execute(
            select(InstitutionAdminMembership, User)
            .join(User, User.id == InstitutionAdminMembership.user_id)
            .where(InstitutionAdminMembership.institution_id == institution.id)
            .order_by(InstitutionAdminMembership.created_at)
        ).all()
        admins = [
            InstitutionAdminSummary(
                user_id=user.id,
                full_name=user.full_name,
                email=user.primary_email,
                is_active=membership.is_active and user.status == UserStatus.ACTIVE.value,
            )
            for membership, user in rows
        ]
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
        admins=admins,
    )


def _clean_optional_text(value: str | None) -> str | None:
    if value is None:
        return None
    cleaned = value.strip()
    return cleaned if cleaned else None


def _registration_to_response(
    reg: InstitutionRegistrationRequest,
    *,
    delivery_status: str | None = None,
    delivery_detail: str | None = None,
) -> InstitutionRegistrationResponse:
    return InstitutionRegistrationResponse(
        id=reg.id,
        institution_name=reg.institution_name,
        institution_code=reg.institution_code,
        address=reg.address,
        contact_email=reg.contact_email,
        contact_phone=reg.contact_phone,
        admin_name=reg.admin_name,
        admin_email=reg.admin_email,
        status=reg.status,
        rejection_reason=reg.rejection_reason,
        reviewed_at=reg.reviewed_at,
        created_institution_id=reg.created_institution_id,
        created_invitation_id=reg.created_invitation_id,
        notification_status=reg.notification_status,
        delivery_status=delivery_status,
        delivery_detail=delivery_detail,
        created_at=reg.created_at,
    )


def _generate_unique_institution_code(db: Session, base_name: str, preferred: str | None) -> str:
    raw = (preferred or base_name).strip().lower()
    slug = re.sub(r"[^a-z0-9]+", "-", raw).strip("-")
    if len(slug) < 2:
        slug = "institution"
    slug = slug[:56]
    candidate = slug
    counter = 2
    while db.execute(select(Institution).where(Institution.code == candidate)).scalar_one_or_none() is not None:
        candidate = f"{slug}-{counter}"
        counter += 1
    return candidate


@router.get("/institution-registrations", response_model=list[InstitutionRegistrationResponse])
def list_institution_registrations(
    db: Annotated[Session, Depends(get_db)],
    _admin_user: Annotated[User, Depends(require_platform_admin)],
    status_filter: Annotated[str | None, Query(alias="status")] = None,
) -> list[InstitutionRegistrationResponse]:
    query = select(InstitutionRegistrationRequest)
    if status_filter:
        query = query.where(InstitutionRegistrationRequest.status == status_filter.strip().lower())
    rows = db.execute(query.order_by(InstitutionRegistrationRequest.created_at.desc())).scalars().all()
    return [_registration_to_response(r) for r in rows]


@router.post(
    "/institution-registrations/{registration_id}/approve",
    response_model=InstitutionRegistrationResponse,
)
def approve_institution_registration(
    registration_id: str,
    db: Annotated[Session, Depends(get_db)],
    admin_user: Annotated[User, Depends(require_platform_admin)],
    settings: Annotated[Settings, Depends(get_settings)],
    email_provider: Annotated[EmailProvider, Depends(get_email_provider)],
    sms_provider: Annotated[SmsProvider, Depends(get_sms_provider)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
    payload: InstitutionRegistrationApproveRequest | None = None,
) -> InstitutionRegistrationResponse:
    """Approve a pending institution registration: creates a verified Institution and sends
    an Institution Administrator invitation without requiring manual database edits."""
    reg = db.get(InstitutionRegistrationRequest, registration_id)
    if reg is None:
        raise NotFoundError("Institution registration request not found.", code="registration_not_found")
    if reg.status != InstitutionRegistrationStatus.PENDING.value:
        raise AppError(
            f"This registration request has already been {reg.status}.",
            code="registration_already_reviewed",
        )

    preferred_code = (
        payload.institution_code.strip().lower()
        if payload and payload.institution_code
        else reg.institution_code
    )
    if preferred_code:
        existing_code = db.execute(
            select(Institution).where(Institution.code == preferred_code)
        ).scalar_one_or_none()
        if existing_code is not None:
            raise ConflictError(
                "An institution with this code already exists.",
                code="institution_code_exists",
            )
        final_code = preferred_code
    else:
        final_code = _generate_unique_institution_code(db, reg.institution_name, None)

    now = utc_now()
    institution = Institution(
        name=reg.institution_name,
        code=final_code,
        status=InstitutionStatus.VERIFIED.value,
        contact_email=reg.contact_email,
        contact_phone=reg.contact_phone,
        address=reg.address,
        verified_at=now,
        verified_by_user_id=admin_user.id,
    )
    db.add(institution)
    db.flush()

    invitation, _ = create_invitation(
        db,
        institution_id=institution.id,
        invited_role=InvitedRole.INSTITUTION_ADMIN,
        target_name=reg.admin_name,
        target_email=reg.admin_email,
        target_phone=None,
        assigned_cluster_ids=[],
        can_manage_students=False,
        created_by_user_id=admin_user.id,
        settings=settings,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        commit=False,
    )

    delivery_status = getattr(invitation, "_delivery_status", None)
    delivery_detail = getattr(invitation, "_delivery_detail", None)

    reg.institution_code = final_code
    reg.status = InstitutionRegistrationStatus.APPROVED.value
    reg.reviewed_by_user_id = admin_user.id
    reg.reviewed_at = now
    reg.created_institution_id = institution.id
    reg.created_invitation_id = invitation.id

    record_audit_event(
        db,
        event_type="institution_registration.approved",
        success=True,
        actor_user_id=admin_user.id,
        institution_id=institution.id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={
            "registration_id": reg.id,
            "institution_name": institution.name,
            "invitation_id": invitation.id,
            "delivery_status": delivery_status,
        },
    )
    db.commit()
    return _registration_to_response(
        reg,
        delivery_status=delivery_status,
        delivery_detail=delivery_detail,
    )


@router.post(
    "/institution-registrations/{registration_id}/reject",
    response_model=InstitutionRegistrationResponse,
)
def reject_institution_registration(
    registration_id: str,
    payload: InstitutionRegistrationRejectRequest,
    db: Annotated[Session, Depends(get_db)],
    admin_user: Annotated[User, Depends(require_platform_admin)],
    email_provider: Annotated[EmailProvider, Depends(get_email_provider)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> InstitutionRegistrationResponse:
    reg = db.get(InstitutionRegistrationRequest, registration_id)
    if reg is None:
        raise NotFoundError("Institution registration request not found.", code="registration_not_found")
    if reg.status != InstitutionRegistrationStatus.PENDING.value:
        raise AppError(
            f"This registration request has already been {reg.status}.",
            code="registration_already_reviewed",
        )

    reason = payload.reason.strip()
    reg.status = InstitutionRegistrationStatus.REJECTED.value
    reg.rejection_reason = reason
    reg.reviewed_by_user_id = admin_user.id
    reg.reviewed_at = utc_now()

    record_audit_event(
        db,
        event_type="institution_registration.rejected",
        success=True,
        actor_user_id=admin_user.id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={
            "registration_id": reg.id,
            "institution_name": reg.institution_name,
            "reason": reason,
        },
    )
    db.commit()

    # Notify applicant by email without ever failing the rejection itself
    delivery_status: str | None = None
    delivery_detail: str | None = None
    try:
        res = email_provider.send_email(
            to_email=reg.admin_email,
            subject=f"Coiny: Update on Institution Registration for {reg.institution_name}",
            body_text=(
                f"Hello {reg.admin_name},\n\n"
                f"Your institution registration request for {reg.institution_name} on Coiny "
                f"was not approved at this time.\n\n"
                f"Reason: {reason}\n\n"
                "If you believe this was in error or can provide updated details, please contact the Coiny team."
            ),
            body_html=render_branded_email_html(
                title="Institution Registration Update",
                greeting=f"Hello {reg.admin_name},",
                paragraphs=[
                    f"Your institution registration request for {reg.institution_name} on Coiny was not approved at this time.",
                    f"Reason provided: {reason}",
                    "If you have updated information or questions, please contact the Coiny platform team.",
                ],
                footer_note="No administrative account was activated for this request.",
            ),
        )
        delivery_status = res.status
        delivery_detail = res.detail
    except Exception:
        delivery_status = "failed"
        delivery_detail = "Rejection recorded, but notification email could not be sent."

    return _registration_to_response(
        reg,
        delivery_status=delivery_status,
        delivery_detail=delivery_detail,
    )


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
    return [_institution_to_response(i, db=db) for i in institutions]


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
