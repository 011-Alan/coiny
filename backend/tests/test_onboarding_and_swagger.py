from fastapi.testclient import TestClient

from app.providers.email import MockEmailProvider
from tests.conftest import extract_invite_token_from_text


def _login_bearer(client: TestClient, email: str, password: str) -> dict[str, str]:
    resp = client.post("/api/v1/auth/login", json={"email": email, "password": password})
    assert resp.status_code == 200
    return {"Authorization": f"Bearer {resp.json()['access_token']}"}


def test_openapi_declares_bearer_and_device_token_security_schemes(client: TestClient) -> None:
    schema = client.app.openapi()
    security_schemes = schema.get("components", {}).get("securitySchemes", {})

    assert "BearerAuth" in security_schemes
    assert security_schemes["BearerAuth"]["type"] == "http"
    assert security_schemes["BearerAuth"]["scheme"] == "bearer"

    assert "DeviceTokenAuth" in security_schemes
    assert security_schemes["DeviceTokenAuth"]["type"] == "apiKey"
    assert security_schemes["DeviceTokenAuth"]["name"] == "X-Device-Token"

    # Protected platform endpoint must use BearerAuth security (not a raw header parameter named authorization)
    create_inst_op = schema["paths"]["/api/v1/platform/institutions"]["post"]
    assert any("BearerAuth" in req for req in create_inst_op.get("security", []))
    raw_param_names = [p["name"].lower() for p in create_inst_op.get("parameters", [])]
    assert "authorization" not in raw_param_names

    # Logout must also use BearerAuth rather than a raw authorization header parameter
    logout_op = schema["paths"]["/api/v1/auth/logout"]["post"]
    assert any("BearerAuth" in req for req in logout_op.get("security", []))
    logout_param_names = [p["name"].lower() for p in logout_op.get("parameters", [])]
    assert "authorization" not in logout_param_names


def test_swagger_bearer_header_bypasses_cookie_csrf_while_cookie_only_enforces_csrf(
    client: TestClient,
    seed_world: dict,
) -> None:
    # Step 1: Log in (sets browser session cookies in client.cookies, just like Swagger UI)
    login = client.post(
        "/api/v1/auth/login",
        json={"email": "platform@coiny.example", "password": "PlatformPass123!"},
    )
    assert login.status_code == 200
    access_token = login.json()["access_token"]
    assert client.cookies.get("coiny_access_token")
    assert client.cookies.get("coiny_csrf_token")

    # Step 2: Cookie-only POST without X-CSRF-Token must still be rejected with 403 csrf_validation_failed
    cookie_only_blocked = client.post(
        "/api/v1/platform/institutions",
        json={"name": "Blocked School", "code": "blocked-school"},
    )
    assert cookie_only_blocked.status_code == 403
    assert cookie_only_blocked.json()["error"]["code"] == "csrf_validation_failed"

    # Step 3: Sending Authorization: Bearer <token> alongside browser cookies (Swagger Authorize flow) succeeds
    bearer_with_cookies = client.post(
        "/api/v1/platform/institutions",
        headers={"Authorization": f"Bearer {access_token}"},
        json={
            "name": "Swagger Verified School",
            "code": "swagger-school",
            "contact_email": "office@swagger.example",
            "contact_phone": "+914422334455",
            "address": "12 Learning Lane, Chennai",
        },
    )
    assert bearer_with_cookies.status_code == 201
    body = bearer_with_cookies.json()
    assert body["contact_email"] == "office@swagger.example"
    assert body["contact_phone"] == "+914422334455"
    assert body["address"] == "12 Learning Lane, Chennai"
    assert body["status"] == "pending_verification"


def test_full_institution_onboarding_and_status_enforcement(
    client: TestClient,
    seed_world: dict,
    email_provider: MockEmailProvider,
) -> None:
    platform_headers = _login_bearer(client, "platform@coiny.example", "PlatformPass123!")

    # 1. Create pending institution
    created = client.post(
        "/api/v1/platform/institutions",
        headers=platform_headers,
        json={
            "name": "Vidya Learning Centre",
            "code": "vidya-centre",
            "contact_email": "contact@vidya.example",
        },
    )
    assert created.status_code == 201
    inst_id = created.json()["id"]
    assert created.json()["status"] == "pending_verification"

    # 2. Cannot invite an Institution Admin while institution is still pending verification
    blocked_invite = client.post(
        "/api/v1/invitations",
        headers=platform_headers,
        json={
            "institution_id": inst_id,
            "invited_role": "institution_admin",
            "target_name": "Principal Devi",
            "target_email": "devi.admin@vidya.example",
        },
    )
    assert blocked_invite.status_code == 403
    assert blocked_invite.json()["error"]["code"] == "institution_not_verified"

    # 3. Edit institution contact info
    updated = client.patch(
        f"/api/v1/platform/institutions/{inst_id}",
        headers=platform_headers,
        json={
            "contact_email": "desk@vidya.example",
            "contact_phone": "+914411223344",
            "address": "Chennai, TN",
        },
    )
    assert updated.status_code == 200
    assert updated.json()["contact_email"] == "desk@vidya.example"
    assert updated.json()["contact_phone"] == "+914411223344"
    assert updated.json()["address"] == "Chennai, TN"

    # 4. Verify institution
    verified = client.post(
        f"/api/v1/platform/institutions/{inst_id}/verify",
        headers=platform_headers,
    )
    assert verified.status_code == 200
    assert verified.json()["status"] == "verified"

    # 5. Invite Institution Admin (using personal login email distinct from institution contact_email)
    invite = client.post(
        "/api/v1/invitations",
        headers=platform_headers,
        json={
            "institution_id": inst_id,
            "invited_role": "institution_admin",
            "target_name": "Principal Devi",
            "target_email": "devi.admin@vidya.example",
        },
    )
    assert invite.status_code == 201
    invite_token = extract_invite_token_from_text(email_provider.sent_messages[-1].body_text)

    # 6. Activate Institution Admin account
    accepted = client.post(
        "/api/v1/invitations/accept",
        json={
            "token": invite_token,
            "contact_email": "devi.admin@vidya.example",
            "password": "DeviAdminPassword123!",
        },
    )
    assert accepted.status_code == 200
    assert accepted.json()["invited_role"] == "institution_admin"

    # 7. Institution Admin logs in and can create a cluster
    devi_headers = _login_bearer(client, "devi.admin@vidya.example", "DeviAdminPassword123!")
    cluster_resp = client.post(
        f"/api/v1/institutions/{inst_id}/clusters",
        headers=devi_headers,
        json={"name": "Grade 1 - A", "description": "Morning batch"},
    )
    assert cluster_resp.status_code == 201

    # 8. Platform Admin suspends the institution -> Institution Admin is blocked immediately
    suspended = client.patch(
        f"/api/v1/platform/institutions/{inst_id}/status",
        headers=platform_headers,
        json={"status": "suspended"},
    )
    assert suspended.status_code == 200
    assert suspended.json()["status"] == "suspended"

    blocked_read = client.get(f"/api/v1/institutions/{inst_id}", headers=devi_headers)
    assert blocked_read.status_code == 403
    assert blocked_read.json()["error"]["code"] == "institution_suspended"

    blocked_clusters = client.get(f"/api/v1/institutions/{inst_id}/clusters", headers=devi_headers)
    assert blocked_clusters.status_code == 403
    assert blocked_clusters.json()["error"]["code"] == "institution_suspended"

    # 9. Platform Admin reactivates institution -> access restored
    reactivated = client.patch(
        f"/api/v1/platform/institutions/{inst_id}/status",
        headers=platform_headers,
        json={"status": "verified"},
    )
    assert reactivated.status_code == 200
    assert client.get(f"/api/v1/institutions/{inst_id}", headers=devi_headers).status_code == 200


def test_cluster_update_teacher_unassign_and_student_transfer_preserves_progress(
    client: TestClient,
    seed_world: dict,
) -> None:
    admin_a_headers = _login_bearer(client, "admin.a@sunrise.example", "AdminAPass123!")
    admin_b_headers = _login_bearer(client, "admin.b@horizon.example", "AdminBPass123!")
    teacher_headers = _login_bearer(client, "meera@sunrise.example", "TeacherAPass123!")

    inst_a = seed_world["inst_a"].id
    cluster_a1 = seed_world["cluster_a1"].id
    cluster_a2 = seed_world["cluster_a2"].id
    teacher_profile_id = seed_world["teacher_a_profile"].id
    student_a1 = seed_world["student_a1"].id

    # Pair a device for student_a1 in cluster_a1
    pair = client.post(
        f"/api/v1/institutions/{inst_a}/devices/pair",
        headers=admin_a_headers,
        json={
            "cluster_id": cluster_a1,
            "student_profile_id": student_a1,
            "device_name": "Student Tab",
            "device_platform": "android",
        },
    )
    assert pair.status_code == 201

    # 1. Edit & deactivate/reactivate cluster_a2 (Admin B forbidden)
    assert (
        client.patch(
            f"/api/v1/institutions/{inst_a}/clusters/{cluster_a2}",
            headers=admin_b_headers,
            json={"name": "Hijacked"},
        ).status_code
        == 403
    )

    edited_cluster = client.patch(
        f"/api/v1/institutions/{inst_a}/clusters/{cluster_a2}",
        headers=admin_a_headers,
        json={"name": "Grade 2 - Blue", "description": "Updated batch", "is_active": False},
    )
    assert edited_cluster.status_code == 200
    assert edited_cluster.json()["name"] == "Grade 2 - Blue"
    assert edited_cluster.json()["is_active"] is False

    # Cannot transfer student to an inactive cluster
    blocked_transfer = client.post(
        f"/api/v1/institutions/{inst_a}/students/{student_a1}/transfer-cluster",
        headers=admin_a_headers,
        json={"from_cluster_id": cluster_a1, "to_cluster_id": cluster_a2},
    )
    assert blocked_transfer.status_code == 400
    assert blocked_transfer.json()["error"]["code"] == "cluster_inactive"

    # Reactivate cluster_a2 and transfer student_a1 from cluster_a1 -> cluster_a2
    reactivate_c2 = client.patch(
        f"/api/v1/institutions/{inst_a}/clusters/{cluster_a2}",
        headers=admin_a_headers,
        json={"is_active": True},
    )
    assert reactivate_c2.status_code == 200

    transferred = client.post(
        f"/api/v1/institutions/{inst_a}/students/{student_a1}/transfer-cluster",
        headers=admin_a_headers,
        json={"from_cluster_id": cluster_a1, "to_cluster_id": cluster_a2},
    )
    assert transferred.status_code == 200
    assert transferred.json()["cluster_ids"] == [cluster_a2]
    # Historical learning progress is strictly preserved!
    assert transferred.json()["progress_summary"] == {"coins_earned": 12}

    # Device registration cluster_id was updated cleanly to cluster_a2
    devices = client.get(f"/api/v1/institutions/{inst_a}/devices", headers=admin_a_headers).json()
    assert devices[0]["cluster_id"] == cluster_a2

    # Teacher Meera (still only on cluster_a1) can no longer access student_a1 after transfer
    assert (
        client.get(
            f"/api/v1/institutions/{inst_a}/students/{student_a1}",
            headers=teacher_headers,
        ).status_code
        == 403
    )

    # 2. Remove Teacher Meera from cluster_a1 (Admin B forbidden)
    assert (
        client.delete(
            f"/api/v1/institutions/{inst_a}/clusters/{cluster_a1}/teachers/{teacher_profile_id}",
            headers=admin_b_headers,
        ).status_code
        == 403
    )

    unassigned = client.delete(
        f"/api/v1/institutions/{inst_a}/clusters/{cluster_a1}/teachers/{teacher_profile_id}",
        headers=admin_a_headers,
    )
    assert unassigned.status_code == 200

    # Teacher Meera now has 0 assigned clusters and cannot read cluster_a1
    assert client.get(f"/api/v1/institutions/{inst_a}/clusters", headers=teacher_headers).json() == []
    assert (
        client.get(
            f"/api/v1/institutions/{inst_a}/clusters/{cluster_a1}/students",
            headers=teacher_headers,
        ).status_code
        == 403
    )


def test_dev_outbox_disabled_in_production_and_test(tmp_path) -> None:
    from app.core.config import Settings
    from app.providers.email import MockEmailProvider, build_email_provider
    from app.providers.sms import MockSmsProvider, build_sms_provider

    # Production & test environments must never enable dev_outbox_path
    prod_settings = Settings(
        app_env="production",
        jwt_secret_key="a-very-secure-production-secret-key-at-least-32-chars",
        cookie_secure=True,
        email_provider="mock",
        sms_provider="mock",
    )
    prod_email = build_email_provider(prod_settings)
    prod_sms = build_sms_provider(prod_settings)
    assert isinstance(prod_email, MockEmailProvider)
    assert isinstance(prod_sms, MockSmsProvider)
    assert prod_email.dev_outbox_path is None
    assert prod_sms.dev_outbox_path is None

    # Explicit dev outbox path captures messages cleanly for local dev
    outbox = tmp_path / "dev_outbox.log"
    dev_email = MockEmailProvider(dev_outbox_path=outbox)
    dev_sms = MockSmsProvider(dev_outbox_path=outbox)
    dev_email.send_email(
        to_email="dev@coiny.example",
        subject="Dev Invite",
        body_text="Invitation token: dev-token-123",
    )
    dev_sms.send_sms(to_phone="+919876543210", message="OTP: 654321")
    text = outbox.read_text(encoding="utf-8")
    assert "dev-token-123" in text
    assert "654321" in text

