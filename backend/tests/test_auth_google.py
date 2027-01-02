from fastapi.testclient import TestClient
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.exceptions import AuthenticationError
from app.models.user import User
from tests.conftest import FakeGoogleVerifier


def test_valid_google_authentication_links_existing_authorised_teacher(
    client: TestClient,
    seed_world: dict,
    google_verifier: FakeGoogleVerifier,
    db_session: Session,
) -> None:
    google_verifier.register_valid(
        "valid-google-token-meera",
        subject="google-sub-meera-123",
        email="meera@sunrise.example",
        name="Teacher Meera",
    )

    resp = client.post("/api/v1/auth/google", json={"id_token": "valid-google-token-meera"})
    assert resp.status_code == 200
    access = resp.json()["access_token"]

    me = client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {access}"})
    assert me.status_code == 200
    assert me.json()["id"] == seed_world["teacher_a"].id
    providers = {i["provider_type"] for i in me.json()["identities"]}
    assert "google" in providers

    # Ensure no duplicate user account was created
    users = db_session.execute(
        select(User).where(User.primary_email == "meera@sunrise.example")
    ).scalars().all()
    assert len(users) == 1


def test_invalid_google_token_rejected(client: TestClient, seed_world: dict) -> None:
    resp = client.post("/api/v1/auth/google", json={"id_token": "totally-invalid-token"})
    assert resp.status_code == 401
    assert resp.json()["error"]["code"] == "invalid_google_token"


def test_expired_google_token_rejected(
    client: TestClient,
    seed_world: dict,
    google_verifier: FakeGoogleVerifier,
) -> None:
    google_verifier.register_error(
        "expired-google-token-xyz",
        AuthenticationError("Invalid or expired Google ID token.", code="invalid_google_token"),
    )
    resp = client.post("/api/v1/auth/google", json={"id_token": "expired-google-token-xyz"})
    assert resp.status_code == 401


def test_google_login_does_not_auto_create_unregistered_account(
    client: TestClient,
    seed_world: dict,
    google_verifier: FakeGoogleVerifier,
    db_session: Session,
) -> None:
    google_verifier.register_valid(
        "valid-google-stranger-token",
        subject="google-sub-stranger-999",
        email="stranger@external.example",
    )
    resp = client.post("/api/v1/auth/google", json={"id_token": "valid-google-stranger-token"})
    assert resp.status_code == 401
    assert resp.json()["error"]["code"] == "google_account_not_authorised"

    stranger = db_session.execute(
        select(User).where(User.primary_email == "stranger@external.example")
    ).scalar_one_or_none()
    assert stranger is None


def test_real_google_oidc_verifier_multi_audience_and_rejections(monkeypatch) -> None:
    from app.core.config import Settings
    from app.providers import google_oidc

    settings = Settings(
        app_env="test",
        jwt_secret_key="test-secret-key-at-least-32-characters-long-123456",
        google_client_ids="web-client-id,android-client-id,windows-client-id",
    )
    verifier = google_oidc.GoogleOidcVerifier(settings)

    def _fake_verify(token, _req, audience=None):
        if token == "tok-for-windows" and audience == "windows-client-id":
            return {
                "iss": "https://accounts.google.com",
                "sub": "sub-win-1",
                "email": "Teacher@Sunrise.Example",
                "email_verified": True,
                "name": "Win Teacher",
            }
        if token == "tok-bad-iss" and audience == "web-client-id":
            return {
                "iss": "https://evil.example",
                "sub": "sub-1",
                "email": "a@b.example",
                "email_verified": True,
            }
        if token == "tok-unverified-email" and audience == "web-client-id":
            return {
                "iss": "https://accounts.google.com",
                "sub": "sub-2",
                "email": "a@b.example",
                "email_verified": False,
            }
        raise ValueError("Invalid audience or signature")

    monkeypatch.setattr(google_oidc.google_id_token, "verify_oauth2_token", _fake_verify)

    # Accepts Windows audience out of multi-audience list
    claims = verifier.verify_id_token("tok-for-windows")
    assert claims.subject == "sub-win-1"
    assert claims.email == "teacher@sunrise.example"

    # Rejects incorrect audience
    try:
        verifier.verify_id_token("tok-wrong-aud")
        assert False, "Expected AuthenticationError for wrong audience"
    except AuthenticationError as exc:
        assert exc.code == "invalid_google_token"

    # Rejects invalid issuer
    try:
        verifier.verify_id_token("tok-bad-iss")
        assert False, "Expected AuthenticationError for wrong issuer"
    except AuthenticationError as exc:
        assert exc.code == "invalid_google_token"

    # Rejects unverified email
    try:
        verifier.verify_id_token("tok-unverified-email")
        assert False, "Expected AuthenticationError for unverified email"
    except AuthenticationError as exc:
        assert exc.code == "google_email_unverified"


def test_desktop_code_exchange_loopback_validation_and_success(
    client: TestClient,
    test_settings,
    monkeypatch,
) -> None:
    from app.providers import google_oidc

    test_settings.google_windows_client_id = "windows-client-id"
    test_settings.google_windows_client_secret = "windows-secret-backend-only"

    # Non-loopback redirect URI must be rejected
    bad_redirect = client.post(
        "/api/v1/auth/google/desktop-exchange",
        json={
            "code": "auth-code-1234",
            "code_verifier": "a" * 43,
            "redirect_uri": "https://evil.example/callback",
        },
    )
    assert bad_redirect.status_code == 400
    assert bad_redirect.json()["error"]["code"] == "invalid_redirect_uri"

    class _FakeResp:
        status_code = 200

        def json(self):
            return {"id_token": "exchanged-google-id-token-xyz"}

    captured = {}

    def _fake_post(url, data=None, timeout=None):
        captured["url"] = url
        captured["data"] = data
        return _FakeResp()

    monkeypatch.setattr(google_oidc.requests, "post", _fake_post)

    ok = client.post(
        "/api/v1/auth/google/desktop-exchange",
        json={
            "code": "auth-code-1234",
            "code_verifier": "v" * 43,
            "redirect_uri": "http://127.0.0.1:54321/callback",
        },
    )
    assert ok.status_code == 200
    assert ok.json()["id_token"] == "exchanged-google-id-token-xyz"
    assert captured["data"]["client_id"] == "windows-client-id"
    assert captured["data"]["client_secret"] == "windows-secret-backend-only"
    assert captured["data"]["code_verifier"] == "v" * 43

