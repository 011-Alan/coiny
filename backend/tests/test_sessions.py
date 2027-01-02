from datetime import timedelta

from fastapi.testclient import TestClient
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.security import utc_now
from app.models.auth import UserSession


def test_refresh_token_rotation_and_reuse_detection(
    client: TestClient,
    seed_world: dict,
) -> None:
    login = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "TeacherAPass123!"},
    )
    assert login.status_code == 200
    refresh_1 = login.json()["refresh_token"]
    # Simulate non-cookie mobile/desktop client sending JSON refresh token
    client.cookies.clear()

    # Rotate refresh token
    rotated = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh_1})
    assert rotated.status_code == 200
    refresh_2 = rotated.json()["refresh_token"]
    access_2 = rotated.json()["access_token"]
    assert refresh_2 != refresh_1

    # Reusing the already-rotated refresh_1 must trigger reuse detection and revoke the family!
    client.cookies.clear()
    reused = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh_1})
    assert reused.status_code == 401
    assert reused.json()["error"]["code"] == "refresh_token_reused"

    # Now refresh_2 and access_2 from the same family must ALSO be revoked
    client.cookies.clear()
    after_reuse_refresh = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh_2})
    assert after_reuse_refresh.status_code == 401

    after_reuse_access = client.get(
        "/api/v1/users/me", headers={"Authorization": f"Bearer {access_2}"}
    )
    assert after_reuse_access.status_code == 401


def test_expired_session_rejected(
    client: TestClient,
    seed_world: dict,
    db_session: Session,
) -> None:
    login = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "TeacherAPass123!"},
    )
    assert login.status_code == 200
    access = login.json()["access_token"]
    refresh = login.json()["refresh_token"]
    client.cookies.clear()

    session = db_session.execute(select(UserSession)).scalars().first()
    assert session is not None
    session.expires_at = utc_now() - timedelta(minutes=5)
    db_session.commit()

    me = client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {access}"})
    assert me.status_code == 401

    ref = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh})
    assert ref.status_code == 401
    assert ref.json()["error"]["code"] == "refresh_token_expired"


def test_logout_revokes_session_and_access_token(
    client: TestClient,
    seed_world: dict,
) -> None:
    login = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "TeacherAPass123!"},
    )
    assert login.status_code == 200
    access = login.json()["access_token"]
    refresh = login.json()["refresh_token"]

    logout = client.post(
        "/api/v1/auth/logout",
        json={"refresh_token": refresh},
        headers={"Authorization": f"Bearer {access}"},
    )
    assert logout.status_code == 200

    # Access token and refresh token must both fail after logout
    me = client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {access}"})
    assert me.status_code == 401

    ref = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh})
    assert ref.status_code == 401


def test_cookie_session_mutations_enforce_csrf_token(
    client: TestClient,
    seed_world: dict,
) -> None:
    login = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "TeacherAPass123!"},
    )
    assert login.status_code == 200
    csrf_cookie = client.cookies.get("coiny_csrf_token")
    assert csrf_cookie

    # Cookie-only mutating request WITHOUT X-CSRF-Token must be blocked (403)
    blocked = client.post("/api/v1/auth/logout")
    assert blocked.status_code == 403
    assert blocked.json()["error"]["code"] == "csrf_validation_failed"

    # Cookie-only mutating request WITH matching X-CSRF-Token succeeds (200)
    ok = client.post("/api/v1/auth/logout", headers={"X-CSRF-Token": csrf_cookie})
    assert ok.status_code == 200

