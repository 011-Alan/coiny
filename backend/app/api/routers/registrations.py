from typing import Annotated
from urllib.parse import urlparse

from fastapi import APIRouter, Depends, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import (
    RequestContext,
    get_email_provider,
    get_limiter,
    get_request_context,
)
from app.core.config import Settings, get_settings
from app.core.database import get_db
from app.core.exceptions import ConflictError, RateLimitError
from app.core.rate_limit import RateLimiter
from app.core.security import normalize_email, utc_now
from app.models.enums import InstitutionRegistrationStatus, UserStatus
from app.models.institution import InstitutionRegistrationRequest
from app.models.user import PlatformAdminRole, User
from app.providers.email import (
    EmailDeliveryResult,
    EmailProvider,
    render_branded_email_html,
)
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


def _platform_dashboard_url(settings: Settings) -> str:
    parsed = urlparse(settings.invitation_base_url.strip())
    if parsed.scheme in {"http", "https"} and parsed.netloc:
        return f"{parsed.scheme}://{parsed.netloc}/platform/admin"
    return "https://app.coiny.example/platform/admin"


def notify_platform_admins_of_registration(
    db: Session,
    *,
    reg: InstitutionRegistrationRequest,
    settings: Settings,
    email_provider: EmailProvider,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> str:
    """Notify active, verified Platform Administrators of a newly submitted institution
    registration request. Never raises and never duplicates notifications once sent."""
    if reg.notified_at is not None:
        return reg.notification_status or "sent"

    active_admins = (
        db.execute(
            select(User)
            .join(PlatformAdminRole, PlatformAdminRole.user_id == User.id)
            .where(
                PlatformAdminRole.is_active.is_(True),
                User.status == UserStatus.ACTIVE.value,
                User.email_verified.is_(True),
                User.primary_email.is_not(None),
            )
            .order_by(User.created_at)
        )
        .scalars()
        .all()
    )

    recipient_emails = list(
        dict.fromkeys(
            admin.primary_email.strip().lower()
            for admin in active_admins
            if admin.primary_email and admin.primary_email.strip()
        )
    )

    if not recipient_emails:
        reg.notification_status = "no_recipients"
        record_audit_event(
            db,
            event_type="institution_registration.admin_notified",
            success=False,
            ip_address=ip_address,
            user_agent=user_agent,
            metadata={
                "registration_id": reg.id,
                "notification_status": "no_recipients",
                "recipient_count": 0,
            },
        )
        db.commit()
        return "no_recipients"

    dashboard_url = _platform_dashboard_url(settings)
    submitted_date = reg.created_at.strftime("%Y-%m-%d %H:%M UTC")
    subject = f"Coiny: New Institution Registration Request — {reg.institution_name}"
    body_text = (
        "Hello Platform Administrator,\n\n"
        "A new institution registration request has been submitted on Coiny and is awaiting review.\n\n"
        f"Institution Name: {reg.institution_name}\n"
        f"Submitted Administrator: {reg.admin_name}\n"
        f"Registration Date: {submitted_date}\n\n"
        f"Review and approve or reject this request in the Platform Admin dashboard:\n"
        f"{dashboard_url}\n"
    )
    body_html = render_branded_email_html(
        title="New Institution Registration Request",
        greeting="Hello Platform Administrator,",
        paragraphs=[
            "A new institution has requested onboarding on Coiny and is awaiting your review.",
            f"Institution: {reg.institution_name}",
            f"Proposed Administrator: {reg.admin_name}",
            f"Submitted On: {submitted_date}",
        ],
        action_url=dashboard_url,
        action_label="Open Platform Admin Dashboard",
        footer_note="You are receiving this notification because you are an active Coiny Platform Administrator.",
    )

    results: list[EmailDeliveryResult] = []
    for recipient in recipient_emails:
        try:
            res = email_provider.send_email(
                to_email=recipient,
                subject=subject,
                body_text=body_text,
                body_html=body_html,
            )
            results.append(res)
        except Exception:
            results.append(
                EmailDeliveryResult(
                    status="failed",
                    provider=settings.email_provider,
                    detail="Unexpected email delivery error.",
                )
            )

    statuses = [r.status for r in results]
    if all(s == "failed" for s in statuses):
        final_status = "failed"
    elif any(s == "failed" for s in statuses):
        final_status = "partial_failure"
        reg.notified_at = utc_now()
    elif any(s == "sent" for s in statuses):
        final_status = "sent"
        reg.notified_at = utc_now()
    elif any(s == "queued" for s in statuses):
        final_status = "queued"
        reg.notified_at = utc_now()
    else:
        final_status = "mock_logged"
        reg.notified_at = utc_now()

    reg.notification_status = final_status
    record_audit_event(
        db,
        event_type="institution_registration.admin_notified",
        success=(final_status != "failed"),
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={
            "registration_id": reg.id,
            "notification_status": final_status,
            "recipient_count": len(recipient_emails),
        },
    )
    db.commit()
    return final_status


@router.post(
    "",
    response_model=InstitutionRegistrationResponse,
    status_code=status.HTTP_201_CREATED,
)
def submit_institution_registration(
    payload: InstitutionRegistrationCreateRequest,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    email_provider: Annotated[EmailProvider, Depends(get_email_provider)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> InstitutionRegistrationResponse:
    """Submit a pending institution registration request for Platform Admin review.

    Never grants immediate administrative access or creates an active account.
    Persists the registration before dispatching Platform Admin notifications so an
    email provider outage never causes a registration to be lost.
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
    # Persist registration BEFORE attempting email delivery so provider outages never lose it.
    db.commit()

    notify_platform_admins_of_registration(
        db,
        reg=reg,
        settings=settings,
        email_provider=email_provider,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )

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
        created_at=reg.created_at,
    )
