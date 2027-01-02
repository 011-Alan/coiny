from dataclasses import dataclass
from datetime import datetime, timedelta
import uuid

from fastapi import Response
from sqlalchemy import select, update
from sqlalchemy.orm import Session

from app.core.config import Settings
from app.core.exceptions import AuthenticationError
from app.core.security import (
    create_access_token,
    ensure_utc,
    generate_secure_token,
    hash_secret_token,
    utc_now,
)
from app.models.auth import UserSession
from app.models.enums import UserStatus
from app.models.user import User
from app.services.audit import record_audit_event


@dataclass(frozen=True)
class IssuedSessionTokens:
    session_id: str
    access_token: str
    refresh_token: str
    access_expires_at: datetime
    refresh_expires_at: datetime


def issue_session_tokens(
    db: Session,
    *,
    user: User,
    settings: Settings,
    ip_address: str | None = None,
    user_agent: str | None = None,
    token_family_id: str | None = None,
) -> IssuedSessionTokens:
    now = utc_now()
    refresh_raw = generate_secure_token(48)
    refresh_hash = hash_secret_token(refresh_raw)
    refresh_expires_at = now + timedelta(days=settings.refresh_token_expire_days)

    session = UserSession(
        user_id=user.id,
        token_family_id=token_family_id or str(uuid.uuid4()),
        refresh_token_hash=refresh_hash,
        ip_address=ip_address,
        user_agent=(user_agent[:512] if user_agent else None),
        expires_at=refresh_expires_at,
    )
    db.add(session)
    db.flush()

    access_token, access_expires_at = create_access_token(
        user_id=user.id,
        session_id=session.id,
        settings=settings,
    )
    return IssuedSessionTokens(
        session_id=session.id,
        access_token=access_token,
        refresh_token=refresh_raw,
        access_expires_at=access_expires_at,
        refresh_expires_at=refresh_expires_at,
    )


def revoke_token_family(
    db: Session,
    *,
    token_family_id: str,
    reason: str,
) -> None:
    now = utc_now()
    db.execute(
        update(UserSession)
        .where(
            UserSession.token_family_id == token_family_id,
            UserSession.revoked_at.is_(None),
        )
        .values(revoked_at=now, revoke_reason=reason)
    )


def rotate_refresh_token(
    db: Session,
    *,
    raw_refresh_token: str,
    settings: Settings,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> tuple[User, IssuedSessionTokens]:
    token_hash = hash_secret_token(raw_refresh_token)
    session = db.execute(
        select(UserSession).where(UserSession.refresh_token_hash == token_hash)
    ).scalar_one_or_none()

    if session is None:
        raise AuthenticationError("Invalid refresh token.", code="invalid_refresh_token")

    now = utc_now()

    # Reuse detection: if this refresh token was already revoked or rotated, revoke the whole family!
    if session.revoked_at is not None or session.replaced_by_session_id is not None:
        revoke_token_family(
            db,
            token_family_id=session.token_family_id,
            reason="refresh_token_reuse_detected",
        )
        record_audit_event(
            db,
            event_type="session.token_reuse_detected",
            success=False,
            actor_user_id=session.user_id,
            ip_address=ip_address,
            user_agent=user_agent,
            metadata={"token_family_id": session.token_family_id, "session_id": session.id},
        )
        db.commit()
        raise AuthenticationError(
            "Refresh token reuse detected. Session family has been revoked.",
            code="refresh_token_reused",
        )

    if ensure_utc(session.expires_at) <= now:
        session.revoked_at = now
        session.revoke_reason = "expired"
        db.commit()
        raise AuthenticationError("Refresh token has expired.", code="refresh_token_expired")

    user = db.get(User, session.user_id)
    if user is None or user.status != UserStatus.ACTIVE.value:
        session.revoked_at = now
        session.revoke_reason = "user_inactive"
        db.commit()
        raise AuthenticationError("Account is not active.", code="account_inactive")

    new_tokens = issue_session_tokens(
        db,
        user=user,
        settings=settings,
        ip_address=ip_address,
        user_agent=user_agent,
        token_family_id=session.token_family_id,
    )
    session.revoked_at = now
    session.revoke_reason = "rotated"
    session.replaced_by_session_id = new_tokens.session_id

    record_audit_event(
        db,
        event_type="session.refreshed",
        success=True,
        actor_user_id=user.id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"previous_session_id": session.id, "new_session_id": new_tokens.session_id},
    )
    db.commit()
    return user, new_tokens


def revoke_session(
    db: Session,
    *,
    session_id: str | None = None,
    raw_refresh_token: str | None = None,
    actor_user_id: str | None = None,
    reason: str = "logout",
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> bool:
    session: UserSession | None = None
    if session_id:
        session = db.get(UserSession, session_id)
    elif raw_refresh_token:
        token_hash = hash_secret_token(raw_refresh_token)
        session = db.execute(
            select(UserSession).where(UserSession.refresh_token_hash == token_hash)
        ).scalar_one_or_none()

    if session is None:
        return False

    if session.revoked_at is None:
        session.revoked_at = utc_now()
        session.revoke_reason = reason
        record_audit_event(
            db,
            event_type="session.revoked",
            success=True,
            actor_user_id=actor_user_id or session.user_id,
            target_user_id=session.user_id,
            ip_address=ip_address,
            user_agent=user_agent,
            metadata={"session_id": session.id, "reason": reason},
        )
        db.commit()
    return True


def revoke_all_user_sessions(
    db: Session,
    *,
    user_id: str,
    reason: str,
    actor_user_id: str | None = None,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> None:
    now = utc_now()
    db.execute(
        update(UserSession)
        .where(UserSession.user_id == user_id, UserSession.revoked_at.is_(None))
        .values(revoked_at=now, revoke_reason=reason)
    )
    record_audit_event(
        db,
        event_type="session.all_revoked",
        success=True,
        actor_user_id=actor_user_id or user_id,
        target_user_id=user_id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"reason": reason},
    )


def set_auth_cookies(response: Response, tokens: IssuedSessionTokens, settings: Settings) -> None:
    """Attach HttpOnly, SameSite cookies for browser-based Teacher/Admin portals."""
    access_max_age = settings.access_token_expire_minutes * 60
    refresh_max_age = settings.refresh_token_expire_days * 86400

    response.set_cookie(
        key=settings.access_cookie_name,
        value=tokens.access_token,
        max_age=access_max_age,
        httponly=True,
        secure=settings.cookie_secure,
        samesite=settings.cookie_samesite,
        domain=settings.cookie_domain,
        path="/",
    )
    response.set_cookie(
        key=settings.refresh_cookie_name,
        value=tokens.refresh_token,
        max_age=refresh_max_age,
        httponly=True,
        secure=settings.cookie_secure,
        samesite=settings.cookie_samesite,
        domain=settings.cookie_domain,
        path="/",
    )
    csrf_token = generate_secure_token(24)
    response.set_cookie(
        key=settings.csrf_cookie_name,
        value=csrf_token,
        max_age=refresh_max_age,
        httponly=False,
        secure=settings.cookie_secure,
        samesite=settings.cookie_samesite,
        domain=settings.cookie_domain,
        path="/",
    )
    response.headers[settings.csrf_header_name] = csrf_token


def clear_auth_cookies(response: Response, settings: Settings) -> None:
    response.delete_cookie(
        key=settings.access_cookie_name,
        domain=settings.cookie_domain,
        path="/",
    )
    response.delete_cookie(
        key=settings.refresh_cookie_name,
        domain=settings.cookie_domain,
        path="/",
    )
    response.delete_cookie(
        key=settings.csrf_cookie_name,
        domain=settings.cookie_domain,
        path="/",
    )
