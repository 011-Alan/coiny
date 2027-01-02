from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import Settings
from app.core.exceptions import (
    AppError,
    AuthenticationError,
    ConflictError,
    RateLimitError,
)
from app.core.rate_limit import RateLimiter
from app.core.security import (
    hash_password,
    normalize_email,
    normalize_phone,
    password_needs_rehash,
    utc_now,
    validate_password_strength,
    verify_password,
)
from app.models.enums import AuthProviderType, OtpChannel, OtpPurpose, UserStatus
from app.models.user import User, UserAuthIdentity
from app.providers.email import EmailProvider
from app.providers.google_oidc import GoogleTokenVerifier
from app.providers.sms import SmsProvider
from app.services.audit import record_audit_event
from app.services.otp import issue_otp, verify_and_consume_otp
from app.services.session import IssuedSessionTokens, issue_session_tokens, revoke_all_user_sessions


def _ensure_auth_identity(
    db: Session,
    *,
    user_id: str,
    provider_type: AuthProviderType,
    provider_subject: str,
    identifier: str | None = None,
    is_verified: bool = True,
) -> UserAuthIdentity:
    existing = db.execute(
        select(UserAuthIdentity).where(
            UserAuthIdentity.provider_type == provider_type.value,
            UserAuthIdentity.provider_subject == provider_subject,
        )
    ).scalar_one_or_none()

    if existing is not None:
        if existing.user_id != user_id:
            raise ConflictError(
                "This authentication identity is already linked to another account.",
                code="identity_already_linked",
            )
        existing.is_verified = existing.is_verified or is_verified
        if identifier:
            existing.identifier = identifier
        return existing

    identity = UserAuthIdentity(
        user_id=user_id,
        provider_type=provider_type.value,
        provider_subject=provider_subject,
        identifier=identifier,
        is_verified=is_verified,
    )
    db.add(identity)
    db.flush()
    return identity


def _has_any_active_role(user: User) -> bool:
    if user.platform_admin_role and user.platform_admin_role.is_active:
        return True
    if any(m.is_active for m in user.institution_admin_memberships):
        return True
    if any(t.is_active for t in user.teacher_profiles):
        return True
    return False


def authenticate_with_password(
    db: Session,
    *,
    email: str,
    password: str,
    settings: Settings,
    rate_limiter: RateLimiter,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> tuple[User, IssuedSessionTokens]:
    norm_email = normalize_email(email)
    rate_key = f"login_pw:{norm_email}:{ip_address or 'unknown'}"
    allowed, retry_after = rate_limiter.check_and_record(
        rate_key,
        settings.rate_limit_login_max_attempts,
        settings.rate_limit_login_window_seconds,
    )
    if not allowed:
        raise RateLimitError(retry_after=retry_after)

    user = db.execute(
        select(User).where(User.primary_email == norm_email)
    ).scalar_one_or_none()

    # Use generic error message to avoid account enumeration
    invalid_exc = AuthenticationError("Invalid email or password.", code="invalid_credentials")

    if (
        user is None
        or not user.email_verified
        or user.status != UserStatus.ACTIVE.value
        or not verify_password(password, user.password_hash)
    ):
        record_audit_event(
            db,
            event_type="auth.login_failed",
            success=False,
            actor_user_id=user.id if user else None,
            ip_address=ip_address,
            user_agent=user_agent,
            metadata={"method": "email_password"},
        )
        db.commit()
        raise invalid_exc

    if user.password_hash and password_needs_rehash(user.password_hash):
        user.password_hash = hash_password(password)

    user.last_login_at = utc_now()
    tokens = issue_session_tokens(
        db, user=user, settings=settings, ip_address=ip_address, user_agent=user_agent
    )
    record_audit_event(
        db,
        event_type="auth.login_succeeded",
        success=True,
        actor_user_id=user.id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"method": "email_password", "session_id": tokens.session_id},
    )
    db.commit()
    return user, tokens


def authenticate_with_google(
    db: Session,
    *,
    id_token: str,
    google_verifier: GoogleTokenVerifier,
    settings: Settings,
    rate_limiter: RateLimiter,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> tuple[User, IssuedSessionTokens]:
    rate_key = f"login_google:{ip_address or 'unknown'}"
    allowed, retry_after = rate_limiter.check_and_record(
        rate_key,
        settings.rate_limit_login_max_attempts * 2,
        settings.rate_limit_login_window_seconds,
    )
    if not allowed:
        raise RateLimitError(retry_after=retry_after)

    claims = google_verifier.verify_id_token(id_token)

    # 1. Look up existing linked Google identity by verified Google `sub`
    identity = db.execute(
        select(UserAuthIdentity).where(
            UserAuthIdentity.provider_type == AuthProviderType.GOOGLE.value,
            UserAuthIdentity.provider_subject == claims.subject,
        )
    ).scalar_one_or_none()

    user: User | None = None
    if identity is not None:
        user = db.get(User, identity.user_id)
    else:
        # 2. Match against an existing registered & verified Coiny user by verified Google email.
        # Never auto-create an account or auto-grant a role.
        candidate = db.execute(
            select(User).where(
                User.primary_email == claims.email,
                User.email_verified.is_(True),
            )
        ).scalar_one_or_none()
        if candidate is not None and candidate.status == UserStatus.ACTIVE.value and _has_any_active_role(candidate):
            user = candidate
            _ensure_auth_identity(
                db,
                user_id=user.id,
                provider_type=AuthProviderType.GOOGLE,
                provider_subject=claims.subject,
                identifier=claims.email,
                is_verified=True,
            )
            record_audit_event(
                db,
                event_type="auth.identity_linked",
                success=True,
                actor_user_id=user.id,
                ip_address=ip_address,
                user_agent=user_agent,
                metadata={"provider": AuthProviderType.GOOGLE.value, "auto_linked_verified_email": True},
            )

    if user is None or user.status != UserStatus.ACTIVE.value or not _has_any_active_role(user):
        record_audit_event(
            db,
            event_type="auth.login_failed",
            success=False,
            actor_user_id=user.id if user else None,
            ip_address=ip_address,
            user_agent=user_agent,
            metadata={"method": "google", "reason": "unregistered_or_unauthorised"},
        )
        db.commit()
        raise AuthenticationError(
            "This Google account is not associated with an authorised Coiny account.",
            code="google_account_not_authorised",
        )

    user.last_login_at = utc_now()
    tokens = issue_session_tokens(
        db, user=user, settings=settings, ip_address=ip_address, user_agent=user_agent
    )
    record_audit_event(
        db,
        event_type="auth.login_succeeded",
        success=True,
        actor_user_id=user.id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"method": "google", "session_id": tokens.session_id},
    )
    db.commit()
    return user, tokens


def request_email_otp_login(
    db: Session,
    *,
    email: str,
    settings: Settings,
    rate_limiter: RateLimiter,
    email_provider: EmailProvider,
    sms_provider: SmsProvider,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> None:
    norm_email = normalize_email(email)
    user = db.execute(
        select(User).where(
            User.primary_email == norm_email,
            User.email_verified.is_(True),
            User.status == UserStatus.ACTIVE.value,
        )
    ).scalar_one_or_none()

    # Never create an account or reveal whether an email exists.
    if user is None:
        rate_limiter.check_and_record(
            f"otp_req:email:login:{norm_email}",
            settings.rate_limit_otp_max_requests,
            settings.rate_limit_otp_window_seconds,
        )
        return

    issue_otp(
        db,
        channel=OtpChannel.EMAIL,
        destination=norm_email,
        purpose=OtpPurpose.LOGIN,
        user_id=user.id,
        settings=settings,
        rate_limiter=rate_limiter,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ip_address,
        user_agent=user_agent,
    )
    db.commit()


def verify_email_otp_login(
    db: Session,
    *,
    email: str,
    code: str,
    settings: Settings,
    rate_limiter: RateLimiter,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> tuple[User, IssuedSessionTokens]:
    norm_email = normalize_email(email)
    otp_record = verify_and_consume_otp(
        db,
        channel=OtpChannel.EMAIL,
        destination=norm_email,
        purpose=OtpPurpose.LOGIN,
        code=code,
        settings=settings,
        rate_limiter=rate_limiter,
        ip_address=ip_address,
        user_agent=user_agent,
    )

    user = db.get(User, otp_record.user_id) if otp_record.user_id else None
    if user is None or user.status != UserStatus.ACTIVE.value or not user.email_verified:
        db.commit()
        raise AuthenticationError("Invalid or expired verification code.", code="invalid_otp")

    _ensure_auth_identity(
        db,
        user_id=user.id,
        provider_type=AuthProviderType.EMAIL_OTP,
        provider_subject=norm_email,
        identifier=norm_email,
        is_verified=True,
    )
    user.last_login_at = utc_now()
    tokens = issue_session_tokens(
        db, user=user, settings=settings, ip_address=ip_address, user_agent=user_agent
    )
    record_audit_event(
        db,
        event_type="auth.login_succeeded",
        success=True,
        actor_user_id=user.id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"method": "email_otp", "session_id": tokens.session_id},
    )
    db.commit()
    return user, tokens


def request_phone_otp_login(
    db: Session,
    *,
    phone: str,
    settings: Settings,
    rate_limiter: RateLimiter,
    email_provider: EmailProvider,
    sms_provider: SmsProvider,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> None:
    try:
        norm_phone = normalize_phone(phone)
    except ValueError as exc:
        raise AppError(str(exc), code="invalid_phone_format") from exc

    user = db.execute(
        select(User).where(
            User.primary_phone == norm_phone,
            User.phone_verified.is_(True),
            User.status == UserStatus.ACTIVE.value,
        )
    ).scalar_one_or_none()

    if user is None:
        rate_limiter.check_and_record(
            f"otp_req:phone:login:{norm_phone}",
            settings.rate_limit_otp_max_requests,
            settings.rate_limit_otp_window_seconds,
        )
        return

    issue_otp(
        db,
        channel=OtpChannel.PHONE,
        destination=norm_phone,
        purpose=OtpPurpose.LOGIN,
        user_id=user.id,
        settings=settings,
        rate_limiter=rate_limiter,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ip_address,
        user_agent=user_agent,
    )
    db.commit()


def verify_phone_otp_login(
    db: Session,
    *,
    phone: str,
    code: str,
    settings: Settings,
    rate_limiter: RateLimiter,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> tuple[User, IssuedSessionTokens]:
    try:
        norm_phone = normalize_phone(phone)
    except ValueError as exc:
        raise AppError(str(exc), code="invalid_phone_format") from exc

    otp_record = verify_and_consume_otp(
        db,
        channel=OtpChannel.PHONE,
        destination=norm_phone,
        purpose=OtpPurpose.LOGIN,
        code=code,
        settings=settings,
        rate_limiter=rate_limiter,
        ip_address=ip_address,
        user_agent=user_agent,
    )

    user = db.get(User, otp_record.user_id) if otp_record.user_id else None
    if user is None or user.status != UserStatus.ACTIVE.value or not user.phone_verified:
        db.commit()
        raise AuthenticationError("Invalid or expired verification code.", code="invalid_otp")

    _ensure_auth_identity(
        db,
        user_id=user.id,
        provider_type=AuthProviderType.PHONE_OTP,
        provider_subject=norm_phone,
        identifier=norm_phone,
        is_verified=True,
    )
    user.last_login_at = utc_now()
    tokens = issue_session_tokens(
        db, user=user, settings=settings, ip_address=ip_address, user_agent=user_agent
    )
    record_audit_event(
        db,
        event_type="auth.login_succeeded",
        success=True,
        actor_user_id=user.id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"method": "phone_otp", "session_id": tokens.session_id},
    )
    db.commit()
    return user, tokens


def request_password_reset(
    db: Session,
    *,
    email: str,
    settings: Settings,
    rate_limiter: RateLimiter,
    email_provider: EmailProvider,
    sms_provider: SmsProvider,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> None:
    norm_email = normalize_email(email)
    user = db.execute(
        select(User).where(
            User.primary_email == norm_email,
            User.email_verified.is_(True),
            User.status == UserStatus.ACTIVE.value,
        )
    ).scalar_one_or_none()

    if user is None:
        return

    issue_otp(
        db,
        channel=OtpChannel.EMAIL,
        destination=norm_email,
        purpose=OtpPurpose.PASSWORD_RESET,
        user_id=user.id,
        settings=settings,
        rate_limiter=rate_limiter,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ip_address,
        user_agent=user_agent,
    )
    db.commit()


def confirm_password_reset(
    db: Session,
    *,
    email: str,
    code: str,
    new_password: str,
    settings: Settings,
    rate_limiter: RateLimiter,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> None:
    try:
        validate_password_strength(new_password, settings=settings)
    except ValueError as exc:
        raise AppError(str(exc), code="weak_password") from exc

    norm_email = normalize_email(email)
    otp_record = verify_and_consume_otp(
        db,
        channel=OtpChannel.EMAIL,
        destination=norm_email,
        purpose=OtpPurpose.PASSWORD_RESET,
        code=code,
        settings=settings,
        rate_limiter=rate_limiter,
        ip_address=ip_address,
        user_agent=user_agent,
    )

    user = db.get(User, otp_record.user_id) if otp_record.user_id else None
    if user is None or user.status != UserStatus.ACTIVE.value:
        db.commit()
        raise AuthenticationError("Invalid or expired verification code.", code="invalid_otp")

    user.password_hash = hash_password(new_password)
    _ensure_auth_identity(
        db,
        user_id=user.id,
        provider_type=AuthProviderType.EMAIL_PASSWORD,
        provider_subject=norm_email,
        identifier=norm_email,
        is_verified=True,
    )
    revoke_all_user_sessions(
        db,
        user_id=user.id,
        reason="password_reset",
        actor_user_id=user.id,
        ip_address=ip_address,
        user_agent=user_agent,
    )
    record_audit_event(
        db,
        event_type="auth.password_reset",
        success=True,
        actor_user_id=user.id,
        target_user_id=user.id,
        ip_address=ip_address,
        user_agent=user_agent,
    )
    db.commit()


def link_google_identity(
    db: Session,
    *,
    user: User,
    id_token: str,
    google_verifier: GoogleTokenVerifier,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> UserAuthIdentity:
    claims = google_verifier.verify_id_token(id_token)
    identity = _ensure_auth_identity(
        db,
        user_id=user.id,
        provider_type=AuthProviderType.GOOGLE,
        provider_subject=claims.subject,
        identifier=claims.email,
        is_verified=True,
    )
    record_audit_event(
        db,
        event_type="auth.identity_linked",
        success=True,
        actor_user_id=user.id,
        target_user_id=user.id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"provider": AuthProviderType.GOOGLE.value},
    )
    db.commit()
    return identity


def request_link_email(
    db: Session,
    *,
    user: User,
    new_email: str,
    settings: Settings,
    rate_limiter: RateLimiter,
    email_provider: EmailProvider,
    sms_provider: SmsProvider,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> None:
    norm_email = normalize_email(new_email)
    existing = db.execute(
        select(User).where(User.primary_email == norm_email, User.id != user.id)
    ).scalar_one_or_none()
    if existing is not None:
        raise ConflictError("This email address is already in use.", code="email_in_use")

    issue_otp(
        db,
        channel=OtpChannel.EMAIL,
        destination=norm_email,
        purpose=OtpPurpose.VERIFY_EMAIL,
        user_id=user.id,
        settings=settings,
        rate_limiter=rate_limiter,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ip_address,
        user_agent=user_agent,
    )
    db.commit()


def confirm_link_email(
    db: Session,
    *,
    user: User,
    new_email: str,
    code: str,
    password: str | None,
    settings: Settings,
    rate_limiter: RateLimiter,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> User:
    norm_email = normalize_email(new_email)
    existing = db.execute(
        select(User).where(User.primary_email == norm_email, User.id != user.id)
    ).scalar_one_or_none()
    if existing is not None:
        raise ConflictError("This email address is already in use.", code="email_in_use")

    otp_record = verify_and_consume_otp(
        db,
        channel=OtpChannel.EMAIL,
        destination=norm_email,
        purpose=OtpPurpose.VERIFY_EMAIL,
        code=code,
        settings=settings,
        rate_limiter=rate_limiter,
        ip_address=ip_address,
        user_agent=user_agent,
    )
    if otp_record.user_id != user.id:
        raise AuthenticationError("Verification code does not match this account.", code="invalid_otp")

    user.primary_email = norm_email
    user.email_verified = True
    _ensure_auth_identity(
        db,
        user_id=user.id,
        provider_type=AuthProviderType.EMAIL_OTP,
        provider_subject=norm_email,
        identifier=norm_email,
        is_verified=True,
    )
    if password is not None:
        try:
            validate_password_strength(password, settings=settings)
        except ValueError as exc:
            raise AppError(str(exc), code="weak_password") from exc
        user.password_hash = hash_password(password)
        _ensure_auth_identity(
            db,
            user_id=user.id,
            provider_type=AuthProviderType.EMAIL_PASSWORD,
            provider_subject=norm_email,
            identifier=norm_email,
            is_verified=True,
        )

    record_audit_event(
        db,
        event_type="auth.identity_linked",
        success=True,
        actor_user_id=user.id,
        target_user_id=user.id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"provider": AuthProviderType.EMAIL_OTP.value},
    )
    db.commit()
    return user


def request_link_phone(
    db: Session,
    *,
    user: User,
    new_phone: str,
    settings: Settings,
    rate_limiter: RateLimiter,
    email_provider: EmailProvider,
    sms_provider: SmsProvider,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> None:
    try:
        norm_phone = normalize_phone(new_phone)
    except ValueError as exc:
        raise AppError(str(exc), code="invalid_phone_format") from exc

    existing = db.execute(
        select(User).where(User.primary_phone == norm_phone, User.id != user.id)
    ).scalar_one_or_none()
    if existing is not None:
        raise ConflictError("This phone number is already in use.", code="phone_in_use")

    issue_otp(
        db,
        channel=OtpChannel.PHONE,
        destination=norm_phone,
        purpose=OtpPurpose.VERIFY_PHONE,
        user_id=user.id,
        settings=settings,
        rate_limiter=rate_limiter,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ip_address,
        user_agent=user_agent,
    )
    db.commit()


def confirm_link_phone(
    db: Session,
    *,
    user: User,
    new_phone: str,
    code: str,
    settings: Settings,
    rate_limiter: RateLimiter,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> User:
    try:
        norm_phone = normalize_phone(new_phone)
    except ValueError as exc:
        raise AppError(str(exc), code="invalid_phone_format") from exc

    existing = db.execute(
        select(User).where(User.primary_phone == norm_phone, User.id != user.id)
    ).scalar_one_or_none()
    if existing is not None:
        raise ConflictError("This phone number is already in use.", code="phone_in_use")

    otp_record = verify_and_consume_otp(
        db,
        channel=OtpChannel.PHONE,
        destination=norm_phone,
        purpose=OtpPurpose.VERIFY_PHONE,
        code=code,
        settings=settings,
        rate_limiter=rate_limiter,
        ip_address=ip_address,
        user_agent=user_agent,
    )
    if otp_record.user_id != user.id:
        raise AuthenticationError("Verification code does not match this account.", code="invalid_otp")

    user.primary_phone = norm_phone
    user.phone_verified = True
    _ensure_auth_identity(
        db,
        user_id=user.id,
        provider_type=AuthProviderType.PHONE_OTP,
        provider_subject=norm_phone,
        identifier=norm_phone,
        is_verified=True,
    )
    record_audit_event(
        db,
        event_type="auth.identity_linked",
        success=True,
        actor_user_id=user.id,
        target_user_id=user.id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"provider": AuthProviderType.PHONE_OTP.value},
    )
    db.commit()
    return user


def unlink_auth_identity(
    db: Session,
    *,
    user: User,
    identity_id: str,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> None:
    """Safely unlink an authentication identity while preventing account lockout."""
    identities = db.execute(
        select(UserAuthIdentity).where(UserAuthIdentity.user_id == user.id)
    ).scalars().all()
    target = next((i for i in identities if i.id == identity_id), None)
    if target is None:
        raise AppError("Authentication identity not found.", status_code=404, code="identity_not_found")

    verified_count = sum(1 for i in identities if i.is_verified)
    if target.is_verified and verified_count <= 1:
        raise AppError(
            "You cannot unlink your only remaining authentication method.",
            code="cannot_unlink_last_identity",
        )

    provider_type = target.provider_type
    if provider_type == AuthProviderType.EMAIL_PASSWORD.value:
        user.password_hash = None

    db.delete(target)
    record_audit_event(
        db,
        event_type="auth.identity_unlinked",
        success=True,
        actor_user_id=user.id,
        target_user_id=user.id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"provider": provider_type, "identity_id": identity_id},
    )
    db.commit()


def change_password(
    db: Session,
    *,
    user: User,
    current_password: str | None,
    new_password: str,
    current_session_id: str,
    settings: Settings,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> None:
    """Change or set the authenticated user's password and revoke other sessions."""
    if user.password_hash:
        if not current_password or not verify_password(current_password, user.password_hash):
            record_audit_event(
                db,
                event_type="auth.password_change_failed",
                success=False,
                actor_user_id=user.id,
                target_user_id=user.id,
                ip_address=ip_address,
                user_agent=user_agent,
            )
            db.commit()
            raise AuthenticationError("Current password is incorrect.", code="invalid_current_password")

    try:
        validate_password_strength(new_password, settings=settings)
    except ValueError as exc:
        raise AppError(str(exc), code="weak_password") from exc

    user.password_hash = hash_password(new_password)
    if user.primary_email and user.email_verified:
        _ensure_auth_identity(
            db,
            user_id=user.id,
            provider_type=AuthProviderType.EMAIL_PASSWORD,
            provider_subject=user.primary_email,
            identifier=user.primary_email,
            is_verified=True,
        )

    # Revoke all other active sessions while preserving the current session
    from sqlalchemy import update as sa_update
    from app.models.auth import UserSession

    now = utc_now()
    db.execute(
        sa_update(UserSession)
        .where(
            UserSession.user_id == user.id,
            UserSession.id != current_session_id,
            UserSession.revoked_at.is_(None),
        )
        .values(revoked_at=now, revoke_reason="password_changed")
    )

    record_audit_event(
        db,
        event_type="auth.password_changed",
        success=True,
        actor_user_id=user.id,
        target_user_id=user.id,
        ip_address=ip_address,
        user_agent=user_agent,
    )
    db.commit()
