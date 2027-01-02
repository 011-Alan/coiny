from typing import Annotated

from fastapi import APIRouter, Depends, Request, Response, status
from fastapi.security import HTTPAuthorizationCredentials
from sqlalchemy.orm import Session

from app.api.deps import (
    AuthenticatedPrincipal,
    RequestContext,
    bearer_scheme,
    get_current_principal,
    get_email_provider,
    get_google_verifier,
    get_limiter,
    get_request_context,
    get_sms_provider,
)
from app.core.config import Settings, get_settings
from app.core.database import get_db
from app.core.exceptions import AuthenticationError
from app.core.rate_limit import RateLimiter
from app.core.security import decode_access_token
from app.providers.email import EmailProvider
from app.providers.google_oidc import (
    GoogleTokenVerifier,
    exchange_google_desktop_auth_code,
)
from app.providers.sms import SmsProvider
from app.schemas.auth import (
    EmailOtpRequest,
    EmailOtpVerifyRequest,
    GoogleDesktopCodeExchangeRequest,
    GoogleIdTokenExchangeResponse,
    GoogleLoginRequest,
    LogoutRequest,
    MessageResponse,
    PasswordChangeRequest,
    PasswordLoginRequest,
    PasswordResetConfirmRequest,
    PasswordResetRequest,
    PhoneOtpRequest,
    PhoneOtpVerifyRequest,
    RefreshTokenRequest,
    TokenResponse,
)
from app.schemas.invitation import InvitationAcceptRequest, InvitationAcceptResponse
from app.services.auth import (
    authenticate_with_google,
    authenticate_with_password,
    change_password,
    confirm_password_reset,
    request_email_otp_login,
    request_password_reset,
    request_phone_otp_login,
    verify_email_otp_login,
    verify_phone_otp_login,
)
from app.services.invitation import accept_invitation
from app.services.session import (
    IssuedSessionTokens,
    clear_auth_cookies,
    revoke_all_user_sessions,
    revoke_session,
    rotate_refresh_token,
    set_auth_cookies,
)

router = APIRouter(prefix="/auth", tags=["authentication"])


def _build_token_response(
    response: Response,
    tokens: IssuedSessionTokens,
    settings: Settings,
) -> TokenResponse:
    set_auth_cookies(response, tokens, settings)
    return TokenResponse(
        access_token=tokens.access_token,
        refresh_token=tokens.refresh_token,
        access_expires_at=tokens.access_expires_at,
        refresh_expires_at=tokens.refresh_expires_at,
    )


@router.post("/google/desktop-exchange", response_model=GoogleIdTokenExchangeResponse)
def exchange_desktop_google_code(
    payload: GoogleDesktopCodeExchangeRequest,
    settings: Annotated[Settings, Depends(get_settings)],
) -> GoogleIdTokenExchangeResponse:
    """Exchange a Windows Desktop OAuth 2.0 PKCE authorization code for a Google ID token."""
    raw_id_token = exchange_google_desktop_auth_code(
        code=payload.code,
        code_verifier=payload.code_verifier,
        redirect_uri=payload.redirect_uri,
        settings=settings,
    )
    return GoogleIdTokenExchangeResponse(id_token=raw_id_token)


@router.post("/google", response_model=TokenResponse)
def login_with_google(
    payload: GoogleLoginRequest,
    response: Response,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    google_verifier: Annotated[GoogleTokenVerifier, Depends(get_google_verifier)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> TokenResponse:
    _, tokens = authenticate_with_google(
        db,
        id_token=payload.id_token,
        google_verifier=google_verifier,
        settings=settings,
        rate_limiter=rate_limiter,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return _build_token_response(response, tokens, settings)


@router.post("/login", response_model=TokenResponse)
def login_with_password(
    payload: PasswordLoginRequest,
    response: Response,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> TokenResponse:
    _, tokens = authenticate_with_password(
        db,
        email=payload.email,
        password=payload.password,
        settings=settings,
        rate_limiter=rate_limiter,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return _build_token_response(response, tokens, settings)


@router.post("/register", response_model=InvitationAcceptResponse, status_code=status.HTTP_201_CREATED)
def register_via_invitation(
    payload: InvitationAcceptRequest,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> InvitationAcceptResponse:
    """Controlled registration endpoint: requires a valid invitation token.
    Unrestricted public registration is intentionally disabled."""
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
        message="Account activated successfully.",
    )


@router.post("/email-otp/request", response_model=MessageResponse, status_code=status.HTTP_202_ACCEPTED)
def email_otp_request(
    payload: EmailOtpRequest,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    email_provider: Annotated[EmailProvider, Depends(get_email_provider)],
    sms_provider: Annotated[SmsProvider, Depends(get_sms_provider)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    request_email_otp_login(
        db,
        email=payload.email,
        settings=settings,
        rate_limiter=rate_limiter,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(
        message="If this email is registered and verified, a verification code has been sent."
    )


@router.post("/email-otp/verify", response_model=TokenResponse)
def email_otp_verify(
    payload: EmailOtpVerifyRequest,
    response: Response,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> TokenResponse:
    _, tokens = verify_email_otp_login(
        db,
        email=payload.email,
        code=payload.code,
        settings=settings,
        rate_limiter=rate_limiter,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return _build_token_response(response, tokens, settings)


@router.post("/phone-otp/request", response_model=MessageResponse, status_code=status.HTTP_202_ACCEPTED)
def phone_otp_request(
    payload: PhoneOtpRequest,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    email_provider: Annotated[EmailProvider, Depends(get_email_provider)],
    sms_provider: Annotated[SmsProvider, Depends(get_sms_provider)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    request_phone_otp_login(
        db,
        phone=payload.phone,
        settings=settings,
        rate_limiter=rate_limiter,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(
        message="If this phone number is registered and verified, a verification code has been sent."
    )


@router.post("/phone-otp/verify", response_model=TokenResponse)
def phone_otp_verify(
    payload: PhoneOtpVerifyRequest,
    response: Response,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> TokenResponse:
    _, tokens = verify_phone_otp_login(
        db,
        phone=payload.phone,
        code=payload.code,
        settings=settings,
        rate_limiter=rate_limiter,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return _build_token_response(response, tokens, settings)


@router.post("/refresh", response_model=TokenResponse)
def refresh_session(
    request: Request,
    response: Response,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
    payload: RefreshTokenRequest | None = None,
) -> TokenResponse:
    raw_refresh = (
        (payload.refresh_token if payload and payload.refresh_token else None)
        or request.cookies.get(settings.refresh_cookie_name)
    )
    if not raw_refresh:
        raise AuthenticationError("Refresh token is required.", code="missing_refresh_token")

    _, tokens = rotate_refresh_token(
        db,
        raw_refresh_token=raw_refresh,
        settings=settings,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return _build_token_response(response, tokens, settings)


@router.post("/logout", response_model=MessageResponse)
def logout(
    request: Request,
    response: Response,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
    payload: LogoutRequest | None = None,
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer_scheme)] = None,
) -> MessageResponse:
    session_id: str | None = None
    user_id: str | None = None

    raw_access = None
    if credentials is not None and credentials.credentials:
        raw_access = credentials.credentials.strip()
    elif settings.access_cookie_name in request.cookies:
        raw_access = request.cookies.get(settings.access_cookie_name)

    if raw_access:
        try:
            claims = decode_access_token(raw_access, settings=settings)
            session_id = claims.get("sid")
            user_id = claims.get("sub")
        except Exception:
            session_id = None
            user_id = None

    raw_refresh = (
        (payload.refresh_token if payload and payload.refresh_token else None)
        or request.cookies.get(settings.refresh_cookie_name)
    )

    if payload and payload.all_sessions and user_id:
        revoke_all_user_sessions(
            db,
            user_id=user_id,
            reason="logout_all",
            actor_user_id=user_id,
            ip_address=ctx.ip_address,
            user_agent=ctx.user_agent,
        )
        db.commit()
    else:
        revoke_session(
            db,
            session_id=session_id,
            raw_refresh_token=raw_refresh,
            actor_user_id=user_id,
            reason="logout",
            ip_address=ctx.ip_address,
            user_agent=ctx.user_agent,
        )

    clear_auth_cookies(response, settings)
    return MessageResponse(message="Logged out successfully.")


@router.post("/password/reset/request", response_model=MessageResponse, status_code=status.HTTP_202_ACCEPTED)
def password_reset_request(
    payload: PasswordResetRequest,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    email_provider: Annotated[EmailProvider, Depends(get_email_provider)],
    sms_provider: Annotated[SmsProvider, Depends(get_sms_provider)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    request_password_reset(
        db,
        email=payload.email,
        settings=settings,
        rate_limiter=rate_limiter,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(
        message="If this email is registered and verified, a password reset code has been sent."
    )


@router.post("/password/reset/confirm", response_model=MessageResponse)
def password_reset_confirm(
    payload: PasswordResetConfirmRequest,
    db: Annotated[Session, Depends(get_db)],
    settings: Annotated[Settings, Depends(get_settings)],
    rate_limiter: Annotated[RateLimiter, Depends(get_limiter)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    confirm_password_reset(
        db,
        email=payload.email,
        code=payload.code,
        new_password=payload.new_password,
        settings=settings,
        rate_limiter=rate_limiter,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(message="Password has been reset successfully. Please sign in again.")


@router.post("/password/change", response_model=MessageResponse)
def password_change(
    payload: PasswordChangeRequest,
    db: Annotated[Session, Depends(get_db)],
    principal: Annotated[AuthenticatedPrincipal, Depends(get_current_principal)],
    settings: Annotated[Settings, Depends(get_settings)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    change_password(
        db,
        user=principal.user,
        current_password=payload.current_password,
        new_password=payload.new_password,
        current_session_id=principal.session.id,
        settings=settings,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(message="Password updated successfully.")
