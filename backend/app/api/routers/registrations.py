from typing import Annotated

from fastapi import APIRouter, Depends, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import RequestContext, get_limiter, get_request_context
from app.core.database import get_db
from app.core.exceptions import ConflictError, RateLimitError
from app.core.rate_limit import RateLimiter
from app.core.security import normalize_email
from app.models.enums import InstitutionRegistrationStatus
from app.models.institution import InstitutionRegistrationRequest
from app.schemas.rbac import (
    InstitutionRegistrationCreateRequest,
    InstitutionRegistrationResponse,
)
from app.services.audit import record_audit_event

router = APIRouter(prefix="/institution-registrations", tags=["institution-registrations"])


def _clean_optional_text(value: str | None) -> str | None:
    if value is None:
        return None
    cleaned = value.strip()
    return cleaned if cleaned else None


@router.post(
    "",
    response_model=InstitutionRegistrationResponse,
    status_code=status.HTTP_201_CREATED,
)
def submit_institution_registration(
    payload: InstitutionRegistrationCreateRequest,
    db: Annotated[Session, Depends(get_db)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> InstitutionRegistrationResponse:
    """Submit a pending institution registration request for Platform Admin review.

    Never grants immediate administrative access or creates an active account.
    """
    rate_key = f"inst_reg:{ctx.ip_address or 'unknown'}"
    allowed, retry_after = rate_limiter.check_and_record(rate_key, 5, 900)
    if not allowed:
        raise RateLimitError(retry_after=retry_after)

    norm_contact_email = normalize_email(payload.contact_email)
    norm_admin_email = normalize_email(payload.admin_email)
    cleaned_code = payload.institution_code.strip().lower() if payload.institution_code else None

    existing_pending = db.execute(
        select(InstitutionRegistrationRequest).where(
            InstitutionRegistrationRequest.admin_email == norm_admin_email,
            InstitutionRegistrationRequest.institution_name == payload.institution_name.strip(),
            InstitutionRegistrationRequest.status == InstitutionRegistrationStatus.PENDING.value,
        )
    ).scalar_one_or_none()
    if existing_pending is not None:
        raise ConflictError(
            "A pending registration request for this institution and administrator already exists.",
            code="registration_already_pending",
        )

    reg = InstitutionRegistrationRequest(
        institution_name=payload.institution_name.strip(),
        institution_code=cleaned_code,
        address=_clean_optional_text(payload.address),
        contact_email=norm_contact_email,
        contact_phone=_clean_optional_text(payload.contact_phone),
        admin_name=payload.admin_name.strip(),
        admin_email=norm_admin_email,
        status=InstitutionRegistrationStatus.PENDING.value,
    )
    db.add(reg)
    db.flush()

    record_audit_event(
        db,
        event_type="institution_registration.submitted",
        success=True,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={"registration_id": reg.id, "institution_name": reg.institution_name},
    )
    db.commit()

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
        created_at=reg.created_at,
    )
