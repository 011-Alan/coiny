from datetime import datetime, timedelta, timezone
import hashlib
import hmac
import re
import secrets
from typing import Any

from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError, VerifyMismatchError
import jwt

from app.core.config import Settings, get_settings

# Argon2id with strong OWASP-aligned parameters
_password_hasher = PasswordHasher(
    time_cost=3,
    memory_cost=65536,  # 64 MiB
    parallelism=4,
    hash_len=32,
    salt_len=16,
)

_PHONE_E164_RE = re.compile(r"^\+[1-9]\d{6,14}$")


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


def ensure_utc(dt: datetime) -> datetime:
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def normalize_email(email: str) -> str:
    return email.strip().lower()


def normalize_phone(phone: str) -> str:
    """Normalize phone number into E.164 format (e.g. +919876543210)."""
    cleaned = re.sub(r"[\s\-()]+", "", phone.strip())
    if not _PHONE_E164_RE.match(cleaned):
        raise ValueError("Phone number must be in valid E.164 format (e.g. +919876543210).")
    return cleaned


def validate_password_strength(password: str, settings: Settings | None = None) -> None:
    cfg = settings or get_settings()
    if len(password) < cfg.password_min_length:
        raise ValueError(f"Password must be at least {cfg.password_min_length} characters long.")
    if len(password) > 128:
        raise ValueError("Password must not exceed 128 characters.")
    if not any(c.islower() for c in password):
        raise ValueError("Password must include at least one lowercase letter.")
    if not any(c.isupper() for c in password):
        raise ValueError("Password must include at least one uppercase letter.")
    if not any(c.isdigit() for c in password):
        raise ValueError("Password must include at least one digit.")


def hash_password(password: str) -> str:
    return _password_hasher.hash(password)


def verify_password(password: str, password_hash: str | None) -> bool:
    if not password_hash:
        return False
    try:
        return _password_hasher.verify(password_hash, password)
    except (VerifyMismatchError, VerificationError, InvalidHashError):
        return False


def password_needs_rehash(password_hash: str) -> bool:
    try:
        return _password_hasher.check_needs_rehash(password_hash)
    except InvalidHashError:
        return True


def generate_secure_token(nbytes: int = 48) -> str:
    return secrets.token_urlsafe(nbytes)


def generate_numeric_otp(length: int = 6) -> str:
    upper = 10**length
    return f"{secrets.randbelow(upper):0{length}d}"


def hash_secret_token(raw_token: str) -> str:
    """Deterministic SHA-256 hex digest for high-entropy tokens (refresh/invitation/device)."""
    return hashlib.sha256(raw_token.encode("utf-8")).hexdigest()


def hash_otp(otp_code: str, salt: str, settings: Settings | None = None) -> str:
    """Keyed HMAC-SHA256 hash for low-entropy OTP codes, bound to a per-record salt."""
    cfg = settings or get_settings()
    key = cfg.jwt_secret_key.encode("utf-8")
    msg = f"{salt}:{otp_code}".encode("utf-8")
    return hmac.new(key, msg, hashlib.sha256).hexdigest()


def verify_otp_hash(otp_code: str, salt: str, expected_hash: str, settings: Settings | None = None) -> bool:
    computed = hash_otp(otp_code, salt, settings=settings)
    return hmac.compare_digest(computed, expected_hash)


def create_access_token(
    *,
    user_id: str,
    session_id: str,
    settings: Settings | None = None,
    expires_delta: timedelta | None = None,
) -> tuple[str, datetime]:
    cfg = settings or get_settings()
    now = utc_now()
    expires_at = now + (expires_delta or timedelta(minutes=cfg.access_token_expire_minutes))
    payload: dict[str, Any] = {
        "sub": user_id,
        "sid": session_id,
        "jti": secrets.token_hex(16),
        "type": "access",
        "iss": cfg.jwt_issuer,
        "aud": cfg.jwt_audience,
        "iat": int(now.timestamp()),
        "exp": int(expires_at.timestamp()),
    }
    token = jwt.encode(payload, cfg.jwt_secret_key, algorithm=cfg.jwt_algorithm)
    return token, expires_at


def decode_access_token(token: str, settings: Settings | None = None) -> dict[str, Any]:
    cfg = settings or get_settings()
    payload = jwt.decode(
        token,
        cfg.jwt_secret_key,
        algorithms=[cfg.jwt_algorithm],
        issuer=cfg.jwt_issuer,
        audience=cfg.jwt_audience,
        options={"require": ["sub", "sid", "exp", "iat", "iss", "aud", "type"]},
    )
    if payload.get("type") != "access":
        raise jwt.InvalidTokenError("Token is not an access token.")
    return payload
