from functools import lru_cache
from typing import Literal
from urllib.parse import quote, urlparse

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


def normalize_database_url(raw_url: str) -> str:
    """Ensure PostgreSQL URLs (including Render's postgres:// and postgresql://)
    explicitly use SQLAlchemy's psycopg v3 dialect (postgresql+psycopg://)."""
    url = raw_url.strip()
    if url.startswith("postgres://"):
        return "postgresql+psycopg://" + url[len("postgres://") :]
    if url.startswith("postgresql://"):
        return "postgresql+psycopg://" + url[len("postgresql://") :]
    return url


class Settings(BaseSettings):
    """Application configuration loaded from environment variables."""

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    # Application
    app_name: str = "Coiny Backend API"
    app_env: Literal["development", "test", "staging", "production"] = "development"
    debug: bool = False
    api_v1_prefix: str = "/api/v1"
    cors_allowed_origins: str = "http://localhost:3000,http://localhost:5173"

    # Database
    database_url: str = (
        "postgresql+psycopg://coiny_user:replace_with_db_password@localhost:5432/coiny_db"
    )
    db_pool_size: int = 5
    db_max_overflow: int = 10
    db_pool_recycle_seconds: int = 300

    # JWT & Session Security
    jwt_secret_key: str = Field(
        default="dev-only-insecure-secret-change-in-production-32bytes!",
        min_length=32,
    )
    jwt_algorithm: str = "HS256"
    jwt_issuer: str = "coiny-backend"
    jwt_audience: str = "coiny-clients"
    access_token_expire_minutes: int = 15
    refresh_token_expire_days: int = 14
    device_token_expire_days: int = 30

    # Cookie settings for browser-based portals
    cookie_secure: bool = True
    cookie_samesite: Literal["lax", "strict", "none"] = "lax"
    cookie_domain: str | None = None
    refresh_cookie_name: str = "coiny_refresh_token"
    access_cookie_name: str = "coiny_access_token"
    csrf_cookie_name: str = "coiny_csrf_token"
    csrf_header_name: str = "X-CSRF-Token"

    # Password policy
    password_min_length: int = 10

    # OTP settings
    otp_length: int = 6
    otp_expire_minutes: int = 10
    otp_max_attempts: int = 5
    otp_resend_cooldown_seconds: int = 60

    # Frontend URL & Invitation settings
    frontend_base_url: str = ""
    invitation_expire_hours: int = 72
    invitation_base_url: str = ""

    # Rate limiting
    rate_limit_login_max_attempts: int = 5
    rate_limit_login_window_seconds: int = 300
    rate_limit_otp_max_requests: int = 5
    rate_limit_otp_window_seconds: int = 900

    # Google OAuth / OIDC
    google_client_ids: str = ""
    google_windows_client_id: str = ""
    google_windows_client_secret: str = ""

    # Email provider ("mock", "smtp", "brevo", "resend")
    email_provider: Literal["mock", "smtp", "brevo", "resend"] = "mock"
    smtp_host: str = ""
    smtp_port: int = 587
    smtp_username: str = ""
    smtp_password: str = ""
    smtp_from_address: str = "no-reply@coiny.example"
    smtp_from_name: str = "Coiny"
    smtp_use_tls: bool = True
    smtp_use_ssl: bool = False
    brevo_api_key: str = ""
    resend_api_key: str = ""

    # SMS provider ("mock", "webhook", "twilio", "msg91")
    sms_provider: Literal["mock", "webhook", "twilio", "msg91"] = "mock"
    sms_api_url: str = ""
    sms_api_key: str = ""
    sms_sender_id: str = "COINY"
    twilio_account_sid: str = ""
    twilio_auth_token: str = ""
    twilio_from_number: str = ""
    msg91_auth_key: str = ""
    msg91_template_id: str = ""

    @field_validator("cookie_domain", mode="before")
    @classmethod
    def _empty_str_to_none(cls, value: str | None) -> str | None:
        if isinstance(value, str) and not value.strip():
            return None
        return value

    @property
    def effective_database_url(self) -> str:
        return normalize_database_url(self.database_url)

    @property
    def cors_origins_list(self) -> list[str]:
        return [o.strip() for o in self.cors_allowed_origins.split(",") if o.strip()]

    @property
    def google_client_ids_list(self) -> list[str]:
        return [cid.strip() for cid in self.google_client_ids.split(",") if cid.strip()]

    @property
    def effective_frontend_base_url(self) -> str:
        """Central frontend base URL used for all Coiny email links."""
        explicit = self.frontend_base_url.strip().rstrip("/")
        if explicit:
            return explicit
        inv = self.invitation_base_url.strip()
        if inv:
            parsed = urlparse(inv)
            if parsed.scheme in {"http", "https"} and parsed.netloc:
                return f"{parsed.scheme}://{parsed.netloc}"
        for origin in self.cors_origins_list:
            if origin != "*" and (origin.startswith("https://") or origin.startswith("http://")):
                return origin.rstrip("/")
        return "http://localhost:8080"

    def invitation_accept_url(self, raw_token: str) -> str:
        if self.frontend_base_url.strip():
            return f"{self.effective_frontend_base_url}/invitations/accept?token={quote(raw_token)}"
        if self.invitation_base_url.strip():
            base = self.invitation_base_url.strip().rstrip("?")
            return f"{base}?token={quote(raw_token)}"
        return f"{self.effective_frontend_base_url}/invitations/accept?token={quote(raw_token)}"

    def platform_admin_url(self) -> str:
        return f"{self.effective_frontend_base_url}/platform/admin"

    def password_reset_url(self, email: str) -> str:
        return f"{self.effective_frontend_base_url}/reset-password?email={quote(email)}"

    def validate_production_safety(self) -> None:
        """Fail fast if insecure defaults or invalid cookie/CORS settings are configured."""
        if self.cookie_samesite == "none" and not self.cookie_secure:
            raise RuntimeError("COOKIE_SECURE must be true when COOKIE_SAMESITE is 'none'.")

        if "*" in self.cors_origins_list:
            raise RuntimeError(
                "CORS_ALLOWED_ORIGINS cannot contain wildcard '*' when credentials are enabled."
            )

        if self.app_env == "production":
            if self.debug:
                raise RuntimeError("DEBUG must be false in production.")
            if "dev-only" in self.jwt_secret_key or "replace-with" in self.jwt_secret_key:
                raise RuntimeError("JWT_SECRET_KEY must be set to a secure secret in production.")
            if "replace_with_db_password" in self.database_url:
                raise RuntimeError("DATABASE_URL must be configured for production.")
            if not self.cookie_secure:
                raise RuntimeError("COOKIE_SECURE must be true in production.")
            if "app.coiny.example" in self.effective_frontend_base_url.lower():
                raise RuntimeError(
                    "FRONTEND_BASE_URL must be set to your real deployed frontend URL in production."
                )


@lru_cache
def get_settings() -> Settings:
    return Settings()
