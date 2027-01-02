from fastapi.testclient import TestClient
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.auth import AuditLog
from app.providers.email import MockEmailProvider
from tests.conftest import extract_otp_from_text


def test_valid_email_password_login(client: TestClient, seed_world: dict, db_session: Session) -> None:
    resp = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "TeacherAPass123!"},
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["access_token"]
    assert body["refresh_token"]
    assert body["token_type"] == "bearer"

    # Verify audit log recorded and never contains plaintext password
    logs = db_session.execute(
        select(AuditLog).where(AuditLog.event_type == "auth.login_succeeded")
    ).scalars().all()
    assert len(logs) == 1
    assert "TeacherAPass123!" not in str(logs[0].metadata_json)


def test_incorrect_password_returns_generic_error_and_rate_limits(
    client: TestClient, seed_world: dict
) -> None:
    # Wrong password for existing account
    resp1 = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "WrongPassword99!"},
    )
    assert resp1.status_code == 401
    msg_existing = resp1.json()["error"]["message"]

    # Non-existent account returns identical error message (anti-enumeration)
    resp2 = client.post(
        "/api/v1/auth/login",
        json={"email": "nobody@sunrise.example", "password": "WrongPassword99!"},
    )
    assert resp2.status_code == 401
    assert resp2.json()["error"]["message"] == msg_existing

    # Trigger brute-force rate limit (limit is 5 in test_settings)
    for _ in range(4):
        client.post(
            "/api/v1/auth/login",
            json={"email": "meera@sunrise.example", "password": "WrongPassword99!"},
        )
    blocked = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "TeacherAPass123!"},
    )
    assert blocked.status_code == 429
    assert "Retry-After" in blocked.headers


def test_password_reset_workflow_revokes_existing_sessions(
    client: TestClient,
    seed_world: dict,
    email_provider: MockEmailProvider,
) -> None:
    # Log in first to obtain a session
    login_resp = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "TeacherAPass123!"},
    )
    assert login_resp.status_code == 200
    old_access = login_resp.json()["access_token"]

    # Request password reset
    req_resp = client.post(
        "/api/v1/auth/password/reset/request",
        json={"email": "meera@sunrise.example"},
    )
    assert req_resp.status_code == 202
    assert len(email_provider.sent_messages) == 1
    code = extract_otp_from_text(email_provider.sent_messages[-1].body_text)

    # Confirm reset with new strong password
    confirm_resp = client.post(
        "/api/v1/auth/password/reset/confirm",
        json={
            "email": "meera@sunrise.example",
            "code": code,
            "new_password": "NewStrongPassword456!",
        },
    )
    assert confirm_resp.status_code == 200

    # Old access token must now be rejected because all sessions were revoked
    me_resp = client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {old_access}"})
    assert me_resp.status_code == 401

    # Old password fails, new password succeeds
    old_pw = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "TeacherAPass123!"},
    )
    assert old_pw.status_code == 401

    new_pw = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "NewStrongPassword456!"},
    )
    assert new_pw.status_code == 200
