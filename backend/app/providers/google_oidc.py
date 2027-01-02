from dataclasses import dataclass
from typing import Protocol
from urllib.parse import urlparse

from google.auth.transport import requests as google_requests
from google.oauth2 import id_token as google_id_token
import requests

from app.core.config import Settings
from app.core.exceptions import AppError, AuthenticationError
from app.core.security import normalize_email

VALID_GOOGLE_ISSUERS = {"accounts.google.com", "https://accounts.google.com"}
GOOGLE_TOKEN_ENDPOINT = "https://oauth2.googleapis.com/token"


@dataclass(frozen=True)
class GoogleIdentityClaims:
    subject: str
    email: str
    email_verified: bool
    name: str | None = None


class GoogleTokenVerifier(Protocol):
    def verify_id_token(self, raw_id_token: str) -> GoogleIdentityClaims:
        ...


class GoogleOidcVerifier:
    """Verifies Google OpenID Connect ID tokens on the backend."""

    def __init__(self, settings: Settings) -> None:
        self._settings = settings
        self._request_adapter = google_requests.Request()

    def verify_id_token(self, raw_id_token: str) -> GoogleIdentityClaims:
        allowed_client_ids = self._settings.google_client_ids_list
        if not allowed_client_ids:
            raise AuthenticationError(
                "Google Sign-In is not configured on this server.",
                code="google_not_configured",
            )

        last_error: Exception | None = None
        claims = None

        for client_id in allowed_client_ids:
            try:
                claims = google_id_token.verify_oauth2_token(
                    raw_id_token,
                    self._request_adapter,
                    audience=client_id,
                )
                break
            except ValueError as exc:
                last_error = exc

        if claims is None:
            raise AuthenticationError(
                "Invalid or expired Google ID token.",
                code="invalid_google_token",
            ) from last_error

        issuer = claims.get("iss")
        if issuer not in VALID_GOOGLE_ISSUERS:
            raise AuthenticationError(
                "Invalid Google token issuer.",
                code="invalid_google_token",
            )

        subject = claims.get("sub")
        email = claims.get("email")
        email_verified = bool(claims.get("email_verified"))

        if not subject or not email or not email_verified:
            raise AuthenticationError(
                "Google account must provide a verified email address.",
                code="google_email_unverified",
            )

        return GoogleIdentityClaims(
            subject=str(subject),
            email=normalize_email(str(email)),
            email_verified=True,
            name=claims.get("name"),
        )


def build_google_verifier(settings: Settings) -> GoogleTokenVerifier:
    return GoogleOidcVerifier(settings)


def exchange_google_desktop_auth_code(
    *,
    code: str,
    code_verifier: str,
    redirect_uri: str,
    settings: Settings,
) -> str:
    """Exchange a Windows Desktop OAuth 2.0 PKCE authorization code for a Google ID token.

    Keeps the Google Desktop client secret strictly on the backend (never in Flutter).
    """
    client_id = settings.google_windows_client_id.strip()
    if not client_id:
        raise AuthenticationError(
            "Windows Desktop Google Sign-In is not configured on this server.",
            code="google_desktop_not_configured",
        )

    parsed = urlparse(redirect_uri)
    if parsed.scheme != "http" or parsed.hostname not in {"127.0.0.1", "localhost"} or not parsed.port:
        raise AppError(
            "Invalid desktop OAuth loopback redirect URI.",
            code="invalid_redirect_uri",
        )

    form_data: dict[str, str] = {
        "grant_type": "authorization_code",
        "code": code.strip(),
        "code_verifier": code_verifier.strip(),
        "redirect_uri": redirect_uri.strip(),
        "client_id": client_id,
    }
    if settings.google_windows_client_secret.strip():
        form_data["client_secret"] = settings.google_windows_client_secret.strip()

    try:
        resp = requests.post(GOOGLE_TOKEN_ENDPOINT, data=form_data, timeout=10)
    except requests.RequestException as exc:
        raise AuthenticationError(
            "Unable to reach Google token endpoint.",
            code="google_token_exchange_failed",
        ) from exc

    if resp.status_code != 200:
        raise AuthenticationError(
            "Google authorization code exchange failed or code expired.",
            code="google_token_exchange_failed",
        )

    payload = resp.json()
    raw_id_token = payload.get("id_token")
    if not isinstance(raw_id_token, str) or not raw_id_token.strip():
        raise AuthenticationError(
            "Google token response did not include an ID token.",
            code="missing_google_id_token",
        )
    return raw_id_token
