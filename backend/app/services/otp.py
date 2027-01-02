from datetime import timedelta

from sqlalchemy import desc, select, update
from sqlalchemy.orm import Session

from app.core.config import Settings
from app.core.exceptions import AuthenticationError, RateLimitError
from app.core.rate_limit import RateLimiter
from app.core.security import (
    ensure_utc,
    generate_numeric_otp,
    generate_secure_token,
    hash_otp,
    utc_now,
    verify_otp_hash,
)
from app.models.auth import OtpVerification
from app.models.enums import OtpChannel, OtpPurpose
from app.providers.email import EmailProvider, render_branded_email_html
from app.providers.sms import SmsProvider
from app.services.audit import record_audit_event


def issue_otp(
    db: Session,
    *,
    channel: OtpChannel,
    destination: str,
    purpose: OtpPurpose,
    user_id: str | None,
    settings: Settings,
    rate_limiter: RateLimiter,
    email_provider: EmailProvider,
    sms_provider: SmsProvider,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> OtpVerification:
    """Generate, hash, persist, and dispatch a single-use OTP with cooldown and rate limits."""
    rate_key = f"otp_req:{channel.value}:{purpose.value}:{destination}"
    allowed, retry_after = rate_limiter.check_and_record(
        rate_key,
        settings.rate_limit_otp_max_requests,
        settings.rate_limit_otp_window_seconds,
    )
    if not allowed:
        raise RateLimitError(retry_after=retry_after)

    now = utc_now()

    # Enforce resend cooldown against the most recent active OTP for this destination/purpose
    latest = db.execute(
        select(OtpVerification)
        .where(
            OtpVerification.channel == channel.value,
            OtpVerification.destination == destination,
            OtpVerification.purpose == purpose.value,
        )
        .order_by(desc(OtpVerification.created_at))
        .limit(1)
    ).scalar_one_or_none()

    if latest is not None and latest.consumed_at is None:
        elapsed = (now - ensure_utc(latest.created_at)).total_seconds()
        if elapsed < settings.otp_resend_cooldown_seconds:
            remaining = max(1, int(settings.otp_resend_cooldown_seconds - elapsed))
            raise RateLimitError(
                retry_after=remaining,
                message="Please wait before requesting another verification code.",
            )

    # Invalidate any prior unused OTPs for the same channel, destination, and purpose
    db.execute(
        update(OtpVerification)
        .where(
            OtpVerification.channel == channel.value,
            OtpVerification.destination == destination,
            OtpVerification.purpose == purpose.value,
            OtpVerification.consumed_at.is_(None),
            OtpVerification.invalidated_at.is_(None),
        )
        .values(invalidated_at=now)
    )

    plain_code = generate_numeric_otp(settings.otp_length)
    salt = generate_secure_token(16)
    code_hash = hash_otp(plain_code, salt, settings=settings)

    otp_record = OtpVerification(
        user_id=user_id,
        channel=channel.value,
        destination=destination,
        purpose=purpose.value,
        code_hash=code_hash,
        salt=salt,
        attempt_count=0,
        max_attempts=settings.otp_max_attempts,
        expires_at=now + timedelta(minutes=settings.otp_expire_minutes),
    )
    db.add(otp_record)
    db.flush()

    delivery_status = "mock_logged"
    if channel == OtpChannel.EMAIL:
        purpose_titles = {
            OtpPurpose.LOGIN: ("Sign In to Coiny", "Use this one-time verification code to sign in to your Coiny account."),
            OtpPurpose.PASSWORD_RESET: ("Reset Your Coiny Password", "Use this one-time code to reset your Coiny account password."),
            OtpPurpose.VERIFY_EMAIL: ("Verify Your Email Address", "Use this one-time code to verify and link this email address to your Coiny account."),
        }
        email_title, intro = purpose_titles.get(
            purpose,
            ("Your Coiny Verification Code", "Use this one-time verification code to continue."),
        )
        action_url = (
            settings.password_reset_url(destination)
            if purpose == OtpPurpose.PASSWORD_RESET
            else None
        )
        action_label = (
            "Reset My Coiny Password"
            if purpose == OtpPurpose.PASSWORD_RESET
            else None
        )
        body_html = render_branded_email_html(
            title=email_title,
            greeting="Hello,",
            paragraphs=[
                intro,
                f"This code expires in {settings.otp_expire_minutes} minutes and can only be used once.",
            ],
            highlight_label="One-Time Verification Code",
            highlight_value=plain_code,
            action_url=action_url,
            action_label=action_label,
            footer_note="Never share your verification code with anyone. If you did not request this code, please ignore this email.",
        )
        reset_link_line = f"\nOpen the password reset page: {action_url}\n" if action_url else ""
        email_res = email_provider.send_email(
            to_email=destination,
            subject=f"Coiny: {email_title}",
            body_text=(
                f"{intro}\n\n"
                f"Your Coiny verification code is {plain_code}.\n"
                f"{reset_link_line}"
                f"It expires in {settings.otp_expire_minutes} minutes.\n"
                "Do not share this code with anyone."
            ),
            body_html=body_html,
        )
        delivery_status = email_res.status
    else:
        sms_res = sms_provider.send_sms(
            to_phone=destination,
            message=(
                f"Coiny verification code: {plain_code}. "
                f"Valid for {settings.otp_expire_minutes} minutes."
            ),
        )
        delivery_status = sms_res.status

    record_audit_event(
        db,
        event_type="otp.issued",
        success=(delivery_status != "failed"),
        actor_user_id=user_id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={
            "channel": channel.value,
            "purpose": purpose.value,
            "delivery_status": delivery_status,
        },
    )
    return otp_record


def verify_and_consume_otp(
    db: Session,
    *,
    channel: OtpChannel,
    destination: str,
    purpose: OtpPurpose,
    code: str,
    settings: Settings,
    rate_limiter: RateLimiter,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> OtpVerification:
    """Verify a single-use OTP, enforcing expiry, max attempts, and invalidation."""
    rate_key = f"otp_ver:{channel.value}:{purpose.value}:{destination}"
    allowed, retry_after = rate_limiter.check_and_record(
        rate_key,
        settings.rate_limit_otp_max_requests * 2,
        settings.rate_limit_otp_window_seconds,
    )
    if not allowed:
        raise RateLimitError(retry_after=retry_after)

    otp_record = db.execute(
        select(OtpVerification)
        .where(
            OtpVerification.channel == channel.value,
            OtpVerification.destination == destination,
            OtpVerification.purpose == purpose.value,
            OtpVerification.consumed_at.is_(None),
            OtpVerification.invalidated_at.is_(None),
        )
        .order_by(desc(OtpVerification.created_at))
        .limit(1)
    ).scalar_one_or_none()

    if otp_record is None:
        raise AuthenticationError("Invalid or expired verification code.", code="invalid_otp")

    now = utc_now()
    if ensure_utc(otp_record.expires_at) <= now:
        otp_record.invalidated_at = now
        db.commit()
        raise AuthenticationError("Verification code has expired.", code="otp_expired")

    if otp_record.attempt_count >= otp_record.max_attempts:
        otp_record.invalidated_at = now
        db.commit()
        raise AuthenticationError(
            "Maximum verification attempts exceeded. Please request a new code.",
            code="otp_max_attempts",
        )

    if not verify_otp_hash(code.strip(), otp_record.salt, otp_record.code_hash, settings=settings):
        otp_record.attempt_count += 1
        if otp_record.attempt_count >= otp_record.max_attempts:
            otp_record.invalidated_at = now
        record_audit_event(
            db,
            event_type="otp.verification_failed",
            success=False,
            actor_user_id=otp_record.user_id,
            ip_address=ip_address,
            user_agent=user_agent,
            metadata={
                "channel": channel.value,
                "purpose": purpose.value,
                "attempt_count": otp_record.attempt_count,
            },
        )
        db.commit()
        raise AuthenticationError("Invalid or expired verification code.", code="invalid_otp")

    otp_record.consumed_at = now
    record_audit_event(
        db,
        event_type="otp.verified",
        success=True,
        actor_user_id=otp_record.user_id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"channel": channel.value, "purpose": purpose.value},
    )
    return otp_record
