from fastapi.testclient import TestClient


def _login_bearer(client: TestClient, email: str, password: str) -> dict[str, str]:
    resp = client.post("/api/v1/auth/login", json={"email": email, "password": password})
    assert resp.status_code == 200
    return {"Authorization": f"Bearer {resp.json()['access_token']}"}


def test_teacher_cluster_and_institution_isolation(
    client: TestClient,
    seed_world: dict,
) -> None:
    teacher_headers = _login_bearer(client, "meera@sunrise.example", "TeacherAPass123!")
    inst_a = seed_world["inst_a"].id
    inst_b = seed_world["inst_b"].id
    cluster_a1 = seed_world["cluster_a1"].id
    cluster_a2 = seed_world["cluster_a2"].id
    cluster_b1 = seed_world["cluster_b1"].id

    # Authorised cluster A1 succeeds
    ok = client.get(
        f"/api/v1/institutions/{inst_a}/clusters/{cluster_a1}/students",
        headers=teacher_headers,
    )
    assert ok.status_code == 200
    assert [s["display_name"] for s in ok.json()] == ["Ananya"]

    # Unauthorised cluster A2 in same institution -> 403
    unauth_cluster = client.get(
        f"/api/v1/institutions/{inst_a}/clusters/{cluster_a2}/students",
        headers=teacher_headers,
    )
    assert unauth_cluster.status_code == 403

    # Unauthorised student A2 direct object access -> 403
    idor_student = client.get(
        f"/api/v1/institutions/{inst_a}/students/{seed_world['student_a2'].id}",
        headers=teacher_headers,
    )
    assert idor_student.status_code == 403

    # Another institution B -> 403
    other_inst = client.get(
        f"/api/v1/institutions/{inst_b}/clusters/{cluster_b1}/students",
        headers=teacher_headers,
    )
    assert other_inst.status_code == 403


def test_institution_admin_isolation(client: TestClient, seed_world: dict) -> None:
    admin_a_headers = _login_bearer(client, "admin.a@sunrise.example", "AdminAPass123!")
    inst_a = seed_world["inst_a"].id
    inst_b = seed_world["inst_b"].id

    # Own institution succeeds (sees both cluster_a1 and cluster_a2)
    own = client.get(f"/api/v1/institutions/{inst_a}/clusters", headers=admin_a_headers)
    assert own.status_code == 200
    assert len(own.json()) == 2

    # Another institution B -> 403
    other = client.get(f"/api/v1/institutions/{inst_b}/clusters", headers=admin_a_headers)
    assert other.status_code == 403

    other_create = client.post(
        f"/api/v1/institutions/{inst_b}/clusters",
        headers=admin_a_headers,
        json={"name": "Unauthorized Cluster"},
    )
    assert other_create.status_code == 403


def test_privilege_escalation_and_platform_admin_student_data_isolation(
    client: TestClient,
    seed_world: dict,
) -> None:
    teacher_headers = _login_bearer(client, "meera@sunrise.example", "TeacherAPass123!")
    admin_a_headers = _login_bearer(client, "admin.a@sunrise.example", "AdminAPass123!")
    platform_headers = _login_bearer(client, "platform@coiny.example", "PlatformPass123!")

    # Teacher cannot create clusters or access platform admin endpoints
    assert (
        client.post(
            f"/api/v1/institutions/{seed_world['inst_a'].id}/clusters",
            headers=teacher_headers,
            json={"name": "Escalated Cluster"},
        ).status_code
        == 403
    )
    assert client.get("/api/v1/platform/institutions", headers=teacher_headers).status_code == 403

    # Teacher & Institution Admin cannot invite an Institution Admin
    for hdrs in (teacher_headers, admin_a_headers):
        resp = client.post(
            "/api/v1/invitations",
            headers=hdrs,
            json={
                "institution_id": seed_world["inst_a"].id,
                "invited_role": "institution_admin",
                "target_name": "Rogue Admin",
                "target_email": "rogue@sunrise.example",
            },
        )
        assert resp.status_code == 403

    # Platform Admin CAN create & verify an institution
    new_inst = client.post(
        "/api/v1/platform/institutions",
        headers=platform_headers,
        json={"name": "Lotus School", "code": "lotus"},
    )
    assert new_inst.status_code == 201
    verify = client.post(
        f"/api/v1/platform/institutions/{new_inst.json()['id']}/verify",
        headers=platform_headers,
    )
    assert verify.status_code == 200
    assert verify.json()["status"] == "verified"

    # Platform Admin MUST NOT have routine access to children's student/cluster data
    platform_student_access = client.get(
        f"/api/v1/institutions/{seed_world['inst_a'].id}/students/{seed_world['student_a1'].id}",
        headers=platform_headers,
    )
    assert platform_student_access.status_code == 403


def test_student_device_pairing_and_self_only_access(
    client: TestClient,
    seed_world: dict,
) -> None:
    teacher_headers = _login_bearer(client, "meera@sunrise.example", "TeacherAPass123!")
    inst_a = seed_world["inst_a"].id
    cluster_a1 = seed_world["cluster_a1"].id
    student_a1 = seed_world["student_a1"].id
    student_a2 = seed_world["student_a2"].id

    pair_resp = client.post(
        f"/api/v1/institutions/{inst_a}/devices/pair",
        headers=teacher_headers,
        json={
            "cluster_id": cluster_a1,
            "student_profile_id": student_a1,
            "device_name": "Classroom Tablet 1",
            "device_platform": "android",
        },
    )
    assert pair_resp.status_code == 201
    device_token = pair_resp.json()["device_token"]
    device_id = pair_resp.json()["device_id"]
    device_headers = {"X-Device-Token": device_token}

    # Simulate an isolated student device (no teacher browser cookies)
    client.cookies.clear()

    # Student can access their own profile
    own = client.get(f"/api/v1/students/{student_a1}", headers=device_headers)
    assert own.status_code == 200
    assert own.json()["display_name"] == "Ananya"

    # Student can update own accessibility preferences & progress
    patch = client.patch(
        f"/api/v1/students/{student_a1}",
        headers=device_headers,
        json={"accessibility_preferences": {"high_contrast": True}},
    )
    assert patch.status_code == 200
    assert patch.json()["accessibility_preferences"]["high_contrast"] is True

    # Student attempting to access another student's records -> 403
    other = client.get(f"/api/v1/students/{student_a2}", headers=device_headers)
    assert other.status_code == 403

    # Student device cannot access teacher/admin endpoints -> 401
    assert client.get(f"/api/v1/institutions/{inst_a}/clusters", headers=device_headers).status_code == 401

    # Revoking the device blocks further access
    revoke = client.post(
        f"/api/v1/institutions/{inst_a}/devices/{device_id}/revoke",
        headers=teacher_headers,
    )
    assert revoke.status_code == 200
    after_revoke = client.get(f"/api/v1/students/{student_a1}", headers=device_headers)
    assert after_revoke.status_code == 401


def test_institution_read_endpoints_enforce_scope_and_role(
    client: TestClient,
    seed_world: dict,
) -> None:
    teacher_headers = _login_bearer(client, "meera@sunrise.example", "TeacherAPass123!")
    admin_a_headers = _login_bearer(client, "admin.a@sunrise.example", "AdminAPass123!")
    admin_b_headers = _login_bearer(client, "admin.b@horizon.example", "AdminBPass123!")
    inst_a = seed_world["inst_a"].id
    inst_b = seed_world["inst_b"].id

    # Institution detail accessible to own admin & teacher, blocked for other institution
    assert client.get(f"/api/v1/institutions/{inst_a}", headers=admin_a_headers).status_code == 200
    assert client.get(f"/api/v1/institutions/{inst_a}", headers=teacher_headers).status_code == 200
    assert client.get(f"/api/v1/institutions/{inst_b}", headers=admin_a_headers).status_code == 403

    # Teachers list & Devices list are Institution Admin only
    teachers_ok = client.get(f"/api/v1/institutions/{inst_a}/teachers", headers=admin_a_headers)
    assert teachers_ok.status_code == 200
    assert len(teachers_ok.json()) == 1
    assert client.get(f"/api/v1/institutions/{inst_a}/teachers", headers=teacher_headers).status_code == 403
    assert client.get(f"/api/v1/institutions/{inst_a}/teachers", headers=admin_b_headers).status_code == 403

    assert client.get(f"/api/v1/institutions/{inst_a}/devices", headers=admin_a_headers).status_code == 200
    assert client.get(f"/api/v1/institutions/{inst_a}/devices", headers=teacher_headers).status_code == 403
    assert client.get(f"/api/v1/institutions/{inst_a}/devices", headers=admin_b_headers).status_code == 403

    # Students list: admin sees all 2 students in inst_a; teacher sees only Ananya in cluster_a1
    admin_students = client.get(f"/api/v1/institutions/{inst_a}/students", headers=admin_a_headers)
    assert admin_students.status_code == 200
    assert len(admin_students.json()) == 2

    teacher_students = client.get(f"/api/v1/institutions/{inst_a}/students", headers=teacher_headers)
    assert teacher_students.status_code == 200
    assert [s["display_name"] for s in teacher_students.json()] == ["Ananya"]
    assert client.get(f"/api/v1/institutions/{inst_b}/students", headers=admin_a_headers).status_code == 403


def test_institution_admin_deactivates_teacher_and_student_with_revocation(
    client: TestClient,
    seed_world: dict,
) -> None:
    admin_a_headers = _login_bearer(client, "admin.a@sunrise.example", "AdminAPass123!")
    teacher_headers = _login_bearer(client, "meera@sunrise.example", "TeacherAPass123!")
    inst_a = seed_world["inst_a"].id
    tp_id = seed_world["teacher_a_profile"].id
    student_a1 = seed_world["student_a1"].id

    # Pair a device for student_a1
    pair = client.post(
        f"/api/v1/institutions/{inst_a}/devices/pair",
        headers=admin_a_headers,
        json={
            "cluster_id": seed_world["cluster_a1"].id,
            "student_profile_id": student_a1,
            "device_name": "Tab A1",
            "device_platform": "android",
        },
    )
    assert pair.status_code == 201
    dev_hdr = {"X-Device-Token": pair.json()["device_token"]}

    # Deactivating student revokes paired devices
    deact_s = client.patch(
        f"/api/v1/institutions/{inst_a}/students/{student_a1}/status",
        headers=admin_a_headers,
        json={"status": "inactive"},
    )
    assert deact_s.status_code == 200
    assert deact_s.json()["status"] == "inactive"
    assert client.get(f"/api/v1/students/{student_a1}", headers=dev_hdr).status_code == 401

    # Deactivating teacher revokes teacher sessions
    deact_t = client.patch(
        f"/api/v1/institutions/{inst_a}/teachers/{tp_id}/status",
        headers=admin_a_headers,
        json={"is_active": False},
    )
    assert deact_t.status_code == 200
    assert client.get("/api/v1/users/me", headers=teacher_headers).status_code == 401


