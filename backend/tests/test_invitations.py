from datetime import timedelta

from fastapi.testclient import TestClient
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.security import utc_now
from app.models.auth import Invitation
from app.models.user import User
from app.providers.email import MockEmailProvider
from tests.conftest import extract_invite_token_from_text


def _login_bearer(client: TestClient, email: str, password: str) -> dict[str, str]:
    resp = client.post("/api/v1/auth/login", json={"email": email, "password": password})
    assert resp.status_code == 200
    return {"Authorization": f"Bearer {resp.json()['access_token']}"}


def test_valid_teacher_invitation_verify_accept_and_reuse_rejected(
    client: TestClient,
    seed_world: dict,
    email_provider: MockEmailProvider,
) -> None:
    admin_headers = _login_bearer(client, "admin.a@sunrise.example", "AdminAPass123!")

    create_resp = client.post(
        "/api/v1/invitations",
        headers=admin_headers,
        json={
            "institution_id": seed_world["inst_a"].id,
            "invited_role": "teacher",
            "target_name": "New Teacher Ravi",
            "target_email": "ravi@sunrise.example",
            "assigned_cluster_ids": [seed_world["cluster_a1"].id],
            "can_manage_students": False,
        },
    )
    assert create_resp.status_code == 201
    token = extract_invite_token_from_text(email_provider.sent_messages[-1].body_text)

    # Verify invitation
    verify_resp = client.post("/api/v1/invitations/verify", json={"token": token})
    assert verify_resp.status_code == 200
    assert verify_resp.json()["institution_name"] == "Sunrise School"
    assert verify_resp.json()["invited_role"] == "teacher"

    # Accept invitation
    accept_resp = client.post(
        "/api/v1/invitations/accept",
        json={
            "token": token,
            "contact_email": "ravi@sunrise.example",
            "password": "RaviPassword123!",
        },
    )
    assert accept_resp.status_code == 200
    assert accept_resp.json()["invited_role"] == "teacher"

    # Reusing invitation must fail
    reuse_resp = client.post(
        "/api/v1/invitations/accept",
        json={
            "token": token,
            "contact_email": "ravi@sunrise.example",
            "password": "RaviPassword123!",
        },
    )
    assert reuse_resp.status_code == 400
    assert reuse_resp.json()["error"]["code"] == "invitation_already_used"

    # New teacher can log in and access assigned cluster_a1
    ravi_headers = _login_bearer(client, "ravi@sunrise.example", "RaviPassword123!")
    clusters_resp = client.get(
        f"/api/v1/institutions/{seed_world['inst_a'].id}/clusters",
        headers=ravi_headers,
    )
    assert clusters_resp.status_code == 200
    assert [c["id"] for c in clusters_resp.json()] == [seed_world["cluster_a1"].id]


def test_expired_and_invalid_invitations(
    client: TestClient,
    seed_world: dict,
    email_provider: MockEmailProvider,
    db_session: Session,
) -> None:
    # Invalid token
    invalid = client.post(
        "/api/v1/invitations/verify",
        json={"token": "nonexistent-invitation-token-123456"},
    )
    assert invalid.status_code == 400
    assert invalid.json()["error"]["code"] == "invalid_invitation"

    # Create invitation then expire it
    admin_headers = _login_bearer(client, "admin.a@sunrise.example", "AdminAPass123!")
    client.post(
        "/api/v1/invitations",
        headers=admin_headers,
        json={
            "institution_id": seed_world["inst_a"].id,
            "invited_role": "teacher",
            "target_name": "Expired Teacher",
            "target_email": "expired@sunrise.example",
            "assigned_cluster_ids": [seed_world["cluster_a1"].id],
        },
    )
    token = extract_invite_token_from_text(email_provider.sent_messages[-1].body_text)

    inv = db_session.execute(
        select(Invitation).where(Invitation.target_email == "expired@sunrise.example")
    ).scalar_one()
    inv.expires_at = utc_now() - timedelta(hours=1)
    db_session.commit()

    exp_resp = client.post("/api/v1/invitations/verify", json={"token": token})
    assert exp_resp.status_code == 400
    assert exp_resp.json()["error"]["code"] == "invitation_expired"


def test_invitation_linked_to_existing_account_without_duplicate(
    client: TestClient,
    seed_world: dict,
    email_provider: MockEmailProvider,
    db_session: Session,
) -> None:
    # Admin B invites existing user meera@sunrise.example as a teacher in Institution B
    admin_b_headers = _login_bearer(client, "admin.b@horizon.example", "AdminBPass123!")
    create_resp = client.post(
        "/api/v1/invitations",
        headers=admin_b_headers,
        json={
            "institution_id": seed_world["inst_b"].id,
            "invited_role": "teacher",
            "target_name": "Teacher Meera",
            "target_email": "meera@sunrise.example",
            "assigned_cluster_ids": [seed_world["cluster_b1"].id],
        },
    )
    assert create_resp.status_code == 201
    token = extract_invite_token_from_text(email_provider.sent_messages[-1].body_text)

    accept_resp = client.post(
        "/api/v1/invitations/accept",
        json={"token": token, "contact_email": "meera@sunrise.example"},
    )
    assert accept_resp.status_code == 200
    assert accept_resp.json()["user_id"] == seed_world["teacher_a"].id

    # Confirm only one User record exists for meera@sunrise.example
    users = db_session.execute(
        select(User).where(User.primary_email == "meera@sunrise.example")
    ).scalars().all()
    assert len(users) == 1


def test_institution_admin_list_resend_and_revoke_invitations(
    client: TestClient,
    seed_world: dict,
    email_provider: MockEmailProvider,
) -> None:
    admin_a_headers = _login_bearer(client, "admin.a@sunrise.example", "AdminAPass123!")
    admin_b_headers = _login_bearer(client, "admin.b@horizon.example", "AdminBPass123!")
    inst_a = seed_world["inst_a"].id

    create = client.post(
        "/api/v1/invitations",
        headers=admin_a_headers,
        json={
            "institution_id": inst_a,
            "invited_role": "teacher",
            "target_name": "Pending Teacher",
            "target_email": "pending.t@sunrise.example",
            "assigned_cluster_ids": [seed_world["cluster_a1"].id],
        },
    )
    assert create.status_code == 201
    inv_id = create.json()["id"]
    first_token = extract_invite_token_from_text(email_provider.sent_messages[-1].body_text)

    # Admin A can list; Admin B is forbidden
    listed = client.get(f"/api/v1/institutions/{inst_a}/invitations", headers=admin_a_headers)
    assert listed.status_code == 200
    assert any(i["id"] == inv_id for i in listed.json())
    assert client.get(f"/api/v1/institutions/{inst_a}/invitations", headers=admin_b_headers).status_code == 403

    # Resend rotates token and invalidates old token
    resent = client.post(
        f"/api/v1/institutions/{inst_a}/invitations/{inv_id}/resend",
        headers=admin_a_headers,
    )
    assert resent.status_code == 200
    second_token = extract_invite_token_from_text(email_provider.sent_messages[-1].body_text)
    assert second_token != first_token
    assert client.post("/api/v1/invitations/verify", json={"token": first_token}).status_code == 400
    assert client.post("/api/v1/invitations/verify", json={"token": second_token}).status_code == 200

    # Revoke blocks verification
    revoked = client.post(
        f"/api/v1/institutions/{inst_a}/invitations/{inv_id}/revoke",
        headers=admin_a_headers,
    )
    assert revoked.status_code == 200
    verify_after = client.post("/api/v1/invitations/verify", json={"token": second_token})
    assert verify_after.status_code == 400
    assert verify_after.json()["error"]["code"] == "invitation_revoked"

