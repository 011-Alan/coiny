from fastapi.testclient import TestClient

from app.providers.email import MockEmailProvider
from app.providers.sms import MockSmsProvider
from tests.conftest import FakeGoogleVerifier, extract_otp_from_text


def test_unified_identity_linking_google_email_and_phone(
    client: TestClient,
    seed_world: dict,
    google_verifier: FakeGoogleVerifier,
    email_provider: MockEmailProvider,
    sms_provider: MockSmsProvider,
) -> None:
    # Start by logging in as Teacher Meera with email/password
    login = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "TeacherAPass123!"},
    )
    assert login.status_code == 200
    headers = {"Authorization": f"Bearer {login.json()['access_token']}"}
    canonical_user_id = seed_world["teacher_a"].id

    # 1. Link Google identity
    google_verifier.register_valid(
        "link-google-token-meera",
        subject="google-sub-meera-linked",
        email="meera.personal@gmail.com",
    )
    link_g = client.post(
        "/api/v1/users/me/link-google",
        headers=headers,
        json={"id_token": "link-google-token-meera"},
    )
    assert link_g.status_code == 200
    assert link_g.json()["provider_type"] == "google"

    # 2. Link new phone number (requires OTP verification)
    req_p = client.post(
        "/api/v1/users/me/link-phone",
        headers=headers,
        json={"phone": "+919900001111"},
    )
    assert req_p.status_code == 202
    phone_code = extract_otp_from_text(sms_provider.sent_messages[-1].message)

    conf_p = client.post(
        "/api/v1/users/me/link-phone/confirm",
        headers=headers,
        json={"phone": "+919900001111", "code": phone_code},
    )
    assert conf_p.status_code == 200

    # 3. Link new email (requires OTP verification)
    req_e = client.post(
        "/api/v1/users/me/link-email",
        headers=headers,
        json={"email": "meera.new@sunrise.example"},
    )
    assert req_e.status_code == 202
    email_code = extract_otp_from_text(email_provider.sent_messages[-1].body_text)

    conf_e = client.post(
        "/api/v1/users/me/link-email/confirm",
        headers=headers,
        json={"email": "meera.new@sunrise.example", "code": email_code},
    )
    assert conf_e.status_code == 200

    # Verify Google login resolves to the EXACT SAME canonical Coiny user account
    g_login = client.post("/api/v1/auth/google", json={"id_token": "link-google-token-meera"})
    assert g_login.status_code == 200
    me_after = client.get(
        "/api/v1/users/me",
        headers={"Authorization": f"Bearer {g_login.json()['access_token']}"},
    )
    assert me_after.status_code == 200
    assert me_after.json()["id"] == canonical_user_id
    assert me_after.json()["primary_email"] == "meera.new@sunrise.example"
    assert me_after.json()["primary_phone"] == "+919900001111"

    # 4. Unlink Google identity succeeds when other verified methods remain
    identities = me_after.json()["identities"]
    google_id = next(i["id"] for i in identities if i["provider_type"] == "google")
    unlink_ok = client.delete(
        f"/api/v1/users/me/identities/{google_id}",
        headers={"Authorization": f"Bearer {g_login.json()['access_token']}"},
    )
    assert unlink_ok.status_code == 200

    # Unlink until only 1 remains, then attempting to unlink last identity must fail
    remaining = client.get(
        "/api/v1/users/me",
        headers={"Authorization": f"Bearer {g_login.json()['access_token']}"},
    ).json()["identities"]
    for ident in remaining[:-1]:
        res = client.delete(
            f"/api/v1/users/me/identities/{ident['id']}",
            headers={"Authorization": f"Bearer {g_login.json()['access_token']}"},
        )
        assert res.status_code == 200
    last_res = client.delete(
        f"/api/v1/users/me/identities/{remaining[-1]['id']}",
        headers={"Authorization": f"Bearer {g_login.json()['access_token']}"},
    )
    assert last_res.status_code == 400
    assert last_res.json()["error"]["code"] == "cannot_unlink_last_identity"


def test_authenticated_password_change_revokes_other_sessions(
    client: TestClient,
    seed_world: dict,
) -> None:
    s1 = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "TeacherAPass123!"},
    )
    s2 = client.post(
        "/api/v1/auth/login",
        json={"email": "meera@sunrise.example", "password": "TeacherAPass123!"},
    )
    h1 = {"Authorization": f"Bearer {s1.json()['access_token']}"}
    h2 = {"Authorization": f"Bearer {s2.json()['access_token']}"}

    # Wrong current password rejected
    bad = client.post(
        "/api/v1/auth/password/change",
        headers=h1,
        json={"current_password": "WrongPassword1!", "new_password": "UpdatedPass999!"},
    )
    assert bad.status_code == 401

    # Valid password change succeeds, keeps s1 active, revokes s2
    ok = client.post(
        "/api/v1/auth/password/change",
        headers=h1,
        json={"current_password": "TeacherAPass123!", "new_password": "UpdatedPass999!"},
    )
    assert ok.status_code == 200
    assert client.get("/api/v1/users/me", headers=h1).status_code == 200
    assert client.get("/api/v1/users/me", headers=h2).status_code == 401

