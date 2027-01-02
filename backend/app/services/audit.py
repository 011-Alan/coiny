from typing import Any

from sqlalchemy.orm import Session

from app.models.auth import AuditLog

_SENSITIVE_KEY_FRAGMENTS = (
    "password",
    "secret",
    "token",
    "otp",
    "code_plain",
    "credential",
    "authorization",
    "cookie",
)


def _sanitize_metadata(metadata: dict[str, Any] | None) -> dict[str, Any]:
    if not metadata:
        return {}
    sanitized: dict[str, Any] = {}
    for key, value in metadata.items():
        lower_key = str(key).lower()
        if any(frag in lower_key for frag in _SENSITIVE_KEY_FRAGMENTS):
            sanitized[key] = "[REDACTED]"
        elif isinstance(value, dict):
            sanitized[key] = _sanitize_metadata(value)
        else:
            sanitized[key] = value
    return sanitized


def record_audit_event(
    db: Session,
    *,
    event_type: str,
    success: bool = True,
    actor_user_id: str | None = None,
    target_user_id: str | None = None,
    institution_id: str | None = None,
    ip_address: str | None = None,
    user_agent: str | None = None,
    metadata: dict[str, Any] | None = None,
) -> AuditLog:
    """Persist an audit log entry with guaranteed redaction of secret fields."""
    entry = AuditLog(
        event_type=event_type,
        actor_user_id=actor_user_id,
        target_user_id=target_user_id,
        institution_id=institution_id,
        ip_address=ip_address,
        user_agent=(user_agent[:512] if user_agent else None),
        success=success,
        metadata_json=_sanitize_metadata(metadata),
    )
    db.add(entry)
    return entry
