from fastapi.testclient import TestClient

from app.providers.email import MockEmailProvider
from tests.conftest import extract_invite_token_from_text


def _login_bearer(client: TestClient, email: str, password: str) -> dict[str, str]:
    resp = client.post("/api/v1/auth/login", json={"email": email, "password": password})
    assert resp.status_code == 200
    return {"Authorization": f"Bearer {resp.json()['access_token']}"}


def test_institution_registration_request_approve_reject_and_activation(
    client: TestClient,
    seed_world: dict,
    email_provider: MockEmailProvider,
) -> None:
    # 1. Public representative submits Institution Registration Request (starts PENDING)
    req_a = client.post(
        "/api/v1/institution-registrations",
        json={
            "institution_name": "Vidya Sagar Pilot",
            "address": "1 Ranjith Road, Chennai",
            "contact_email": "office@vidyasagar-pilot.example",
            "contact_phone": "+914422334455",
            "admin_name": "Principal Lakshmi",
            "admin_email": "lakshmi.admin@vidyasagar-pilot.example",
        },
    )
    assert req_a.status_code == 201
    reg_a = req_a.json()
    assert reg_a["status"] == "pending"
    assert reg_a["created_institution_id"] is None

    # Submitting a registration request MUST NOT grant immediate login or admin access
    no_login = client.post(
        "/api/v1/auth/login",
        json={"email": "lakshmi.admin@vidyasagar-pilot.example", "password": "AnyPassword123!"},
    )
    assert no_login.status_code == 401

    # Duplicate pending submission rejected
    dup = client.post(
        "/api/v1/institution-registrations",
        json={
            "institution_name": "Vidya Sagar Pilot",
            "contact_email": "office@vidyasagar-pilot.example",
            "admin_name": "Principal Lakshmi",
            "admin_email": "lakshmi.admin@vidyasagar-pilot.example",
        },
    )
    assert dup.status_code == 409

    # Submit a second request to test rejection with a reason
    req_b = client.post(
        "/api/v1/institution-registrations",
        json={
            "institution_name": "Incomplete Test School",
            "contact_email": "info@incomplete.example",
            "admin_name": "Test Rep",
            "admin_email": "rep@incomplete.example",
        },
    )
    assert req_b.status_code == 201
    reg_b_id = req_b.json()["id"]

    # Institution Admin cannot view or approve platform registration requests
    admin_a_headers = _login_bearer(client, "admin.a@sunrise.example", "AdminAPass123!")
    assert client.get("/api/v1/platform/institution-registrations", headers=admin_a_headers).status_code == 403
    assert (
        client.post(
            f"/api/v1/platform/institution-registrations/{reg_a['id']}/approve",
            headers=admin_a_headers,
        ).status_code
        == 403
    )

    # 2. Platform Admin lists pending registrations, rejects req_b with reason, and approves req_a
    platform_headers = _login_bearer(client, "platform@coiny.example", "PlatformPass123!")
    pending = client.get(
        "/api/v1/platform/institution-registrations?status=pending",
        headers=platform_headers,
    )
    assert pending.status_code == 200
    assert len(pending.json()) == 2

    rejected = client.post(
        f"/api/v1/platform/institution-registrations/{reg_b_id}/reject",
        headers=platform_headers,
        json={"reason": "Unable to verify institutional credentials."},
    )
    assert rejected.status_code == 200
    assert rejected.json()["status"] == "rejected"
    assert rejected.json()["rejection_reason"] == "Unable to verify institutional credentials."

    approved = client.post(
        f"/api/v1/platform/institution-registrations/{reg_a['id']}/approve",
        headers=platform_headers,
    )
    assert approved.status_code == 200
    approved_body = approved.json()
    assert approved_body["status"] == "approved"
    assert approved_body["institution_code"] == "vidya-sagar-pilot"
    new_inst_id = approved_body["created_institution_id"]
    assert new_inst_id is not None
    assert approved_body["created_invitation_id"] is not None

    # 3. Administrator receives invitation, activates account, and accesses ONLY their new institution
    invite_token = extract_invite_token_from_text(email_provider.sent_messages[-1].body_text)
    accepted = client.post(
        "/api/v1/invitations/accept",
        json={
            "token": invite_token,
            "contact_email": "lakshmi.admin@vidyasagar-pilot.example",
            "password": "LakshmiStrongPass123!",
        },
    )
    assert accepted.status_code == 200
    assert accepted.json()["invited_role"] == "institution_admin"

    lakshmi_headers = _login_bearer(
        client, "lakshmi.admin@vidyasagar-pilot.example", "LakshmiStrongPass123!"
    )
    # Can manage own approved institution
    assert client.get(f"/api/v1/institutions/{new_inst_id}", headers=lakshmi_headers).status_code == 200
    # Cannot access Institution A (Sunrise School)
    assert (
        client.get(
            f"/api/v1/institutions/{seed_world['inst_a'].id}/clusters",
            headers=lakshmi_headers,
        ).status_code
        == 403
    )


def test_multi_institution_practice_assignment_and_idor_isolation(
    client: TestClient,
    seed_world: dict,
) -> None:
    admin_a = _login_bearer(client, "admin.a@sunrise.example", "AdminAPass123!")
    admin_b = _login_bearer(client, "admin.b@horizon.example", "AdminBPass123!")
    teacher_a = _login_bearer(client, "meera@sunrise.example", "TeacherAPass123!")
    platform_headers = _login_bearer(client, "platform@coiny.example", "PlatformPass123!")

    inst_a = seed_world["inst_a"].id
    inst_b = seed_world["inst_b"].id
    student_a1 = seed_world["student_a1"].id  # in cluster_a1 (assigned to teacher_a)
    student_a2 = seed_world["student_a2"].id  # in cluster_a2 (NOT assigned to teacher_a)
    student_b1 = seed_world["student_b1"].id  # in inst_b

    # 1. Teacher A assigns practice to authorised student_a1 -> 201
    created = client.post(
        f"/api/v1/institutions/{inst_a}/practice-assignments",
        headers=teacher_a,
        json={
            "student_profile_id": student_a1,
            "learning_grade": "class_1",
            "topic": "Counting Coins",
            "activity_title": "Match Coin Values",
            "notes": "Focus on 1, 2, and 5 rupee coins",
        },
    )
    assert created.status_code == 201
    asgn_a1 = created.json()
    assert asgn_a1["institution_id"] == inst_a
    assert asgn_a1["student_profile_id"] == student_a1
    assert asgn_a1["status"] == "assigned"

    # 2. Teacher A CANNOT assign practice to student_a2 (unassigned cluster) -> 403
    assert (
        client.post(
            f"/api/v1/institutions/{inst_a}/practice-assignments",
            headers=teacher_a,
            json={
                "student_profile_id": student_a2,
                "learning_grade": "class_2",
                "topic": "Making Change",
                "activity_title": "Shopkeeper Checkout",
            },
        ).status_code
        == 403
    )

    # 3. Teacher A CANNOT assign practice to student_b1 (another institution) -> 403/404
    assert (
        client.post(
            f"/api/v1/institutions/{inst_b}/practice-assignments",
            headers=teacher_a,
            json={
                "student_profile_id": student_b1,
                "learning_grade": "kg",
                "topic": "Counting Coins",
                "activity_title": "Match Coin Values",
            },
        ).status_code
        == 403
    )

    # 4. Institution A Admin creates assignment for student_a2; Institution B Admin cannot see or edit Inst A's
    asgn_a2 = client.post(
        f"/api/v1/institutions/{inst_a}/practice-assignments",
        headers=admin_a,
        json={
            "student_profile_id": student_a2,
            "learning_grade": "class_2",
            "topic": "Making Change",
            "activity_title": "Shopkeeper Checkout",
        },
    )
    assert asgn_a2.status_code == 201
    asgn_a2_id = asgn_a2.json()["id"]

    # Institution B Admin blocked from Institution A practice assignments
    assert (
        client.get(
            f"/api/v1/institutions/{inst_a}/practice-assignments",
            headers=admin_b,
        ).status_code
        == 403
    )
    assert (
        client.patch(
            f"/api/v1/institutions/{inst_a}/practice-assignments/{asgn_a1['id']}",
            headers=admin_b,
            json={"status": "completed"},
        ).status_code
        == 403
    )

    # Platform Admin does NOT have routine access to student practice assignments
    assert (
        client.get(
            f"/api/v1/institutions/{inst_a}/practice-assignments",
            headers=platform_headers,
        ).status_code
        == 403
    )

    # Teacher A sees ONLY student_a1's assignment (NOT student_a2's)
    teacher_list = client.get(
        f"/api/v1/institutions/{inst_a}/practice-assignments",
        headers=teacher_a,
    )
    assert teacher_list.status_code == 200
    assert [a["id"] for a in teacher_list.json()] == [asgn_a1["id"]]

    # Teacher A cannot update student_a2's assignment by guessing ID (IDOR test)
    assert (
        client.patch(
            f"/api/v1/institutions/{inst_a}/practice-assignments/{asgn_a2_id}",
            headers=teacher_a,
            json={"status": "completed"},
        ).status_code
        == 403
    )

    # Teacher A CAN mark student_a1's assignment completed
    done = client.patch(
        f"/api/v1/institutions/{inst_a}/practice-assignments/{asgn_a1['id']}",
        headers=teacher_a,
        json={"status": "completed"},
    )
    assert done.status_code == 200
    assert done.json()["status"] == "completed"
    assert done.json()["completed_at"] is not None

    # 5. Student paired device can read ONLY its own practice assignments (IDOR to student_a2/b1 blocked)
    pair = client.post(
        f"/api/v1/institutions/{inst_a}/devices/pair",
        headers=admin_a,
        json={
            "cluster_id": seed_world["cluster_a1"].id,
            "student_profile_id": student_a1,
            "device_name": "Tab 1",
            "device_platform": "android",
        },
    )
    assert pair.status_code == 201
    dev_hdr = {"X-Device-Token": pair.json()["device_token"]}
    client.cookies.clear()

    own_asgns = client.get(f"/api/v1/students/{student_a1}/practice-assignments", headers=dev_hdr)
    assert own_asgns.status_code == 200
    assert [a["id"] for a in own_asgns.json()] == [asgn_a1["id"]]

    assert client.get(f"/api/v1/students/{student_a2}/practice-assignments", headers=dev_hdr).status_code == 403
    assert client.get(f"/api/v1/students/{student_b1}/practice-assignments", headers=dev_hdr).status_code == 403
