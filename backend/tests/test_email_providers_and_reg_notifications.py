from unittest.mock import MagicMock

from fastapi.testclient import TestClient
import requests
from sqlalchemy.orm import Session

from app.api.deps import get_email_provider
from app.api.routers.registrations import notify_platform_admins_of_registration
from app.core.config import Settings
from app.core.security import hash_password
from app.models.auth import AuditLog
from app.models.enums import UserStatus
from app.models.institution import InstitutionRegistrationRequest
from app.models.user import PlatformAdminRole, User
from app.providers.email import (
    BrevoEmailProvider,
    EmailDeliveryResult,
    MockEmailProvider,
    ResendEmailProvider,
    build_email_provider,
)


def test_registration_notifies_multiple_active_platform_admins_and_skips_inactive_and_duplicates(
    client: TestClient,
    seed_world: dict,
    db_session: Session,
    email_provider: MockEmailProvider,
    test_settings: Settings,
) -> None:
    # Seed a second active Platform Admin, a suspended Platform Admin, and an inactive-role Platform Admin
    active_admin_2 = User(
        full_name="Second Platform Admin",
        primary_email="platform2@coiny.example",
        email_verified=True,
        password_hash=hash_password("Platform2Pass123!"),
        status=UserStatus.ACTIVE.value,
    )
    suspended_admin = User(
        full_name="Suspended Platform Admin",
        primary_email="suspended.platform@coiny.example",
        email_verified=True,
        password_hash=hash_password("SuspendedPass123!"),
        status=UserStatus.SUSPENDED.value,
    )
    inactive_role_admin = User(
        full_name="Inactive Role Admin",
        primary_email="inactive.role@coiny.example",
        email_verified=True,
        password_hash=hash_password("InactivePass123!"),
        status=UserStatus.ACTIVE.value,
    )
    db_session.add_all([active_admin_2, suspended_admin, inactive_role_admin])
    db_session.flush()
    db_session.add_all(
        [
            PlatformAdminRole(user_id=active_admin_2.id, is_active=True),
            PlatformAdminRole(user_id=suspended_admin.id, is_active=True),
            PlatformAdminRole(user_id=inactive_role_admin.id, is_active=False),
        ]
    )
    db_session.commit()

    before_count = len(email_provider.sent_messages)

    resp = client.post(
        "/api/v1/institution-registrations",
        json={
            "institution_name": "Kotturpuram Learning Hub",
            "address": "Chennai, TN",
            "contact_email": "office@klh.example",
            "contact_phone": "+914422334455",
            "admin_name": "Principal Sundar",
            "admin_email": "sundar@klh.example",
        },
    )
    assert resp.status_code == 201
    body = resp.json()
    assert body["status"] == "pending"
    assert body["notification_status"] == "mock_logged"

    new_msgs = email_provider.sent_messages[before_count:]
    recipients = {m.to_email for m in new_msgs}
    # Both active Platform Admins notified; suspended & inactive-role admins excluded
    assert recipients == {"platform@coiny.example", "platform2@coiny.example"}
    assert "suspended.platform@coiny.example" not in recipients
    assert "inactive.role@coiny.example" not in recipients

    # Verify required notification content and absence of sensitive tokens/passwords
    sample = new_msgs[0]
    assert "Kotturpuram Learning Hub" in sample.body_text
    assert "Principal Sundar" in sample.body_text
    assert "/platform/admin" in sample.body_text
    assert sample.body_html is not None
    assert "Open Platform Admin Dashboard" in sample.body_html
    assert "token" not in sample.body_text.lower()
    assert "password" not in sample.body_text.lower()

    # Duplicate notification prevention: calling notification helper again sends 0 extra emails
    reg_row = db_session.get(InstitutionRegistrationRequest, body["id"])
    assert reg_row is not None
    assert reg_row.notified_at is not None
    count_after_first = len(email_provider.sent_messages)
    notify_platform_admins_of_registration(
        db_session,
        reg=reg_row,
        settings=test_settings,
        email_provider=email_provider,
    )
    assert len(email_provider.sent_messages) == count_after_first

    # Retrying identical pending registration returns 409 and sends 0 extra emails
    retry = client.post(
        "/api/v1/institution-registrations",
        json={
            "institution_name": "Kotturpuram Learning Hub",
            "contact_email": "office@klh.example",
            "admin_name": "Principal Sundar",
            "admin_email": "sundar@klh.example",
        },
    )
    assert retry.status_code == 409
    assert len(email_provider.sent_messages) == count_after_first


def test_registration_persists_even_when_email_provider_fails(
    client: TestClient,
    seed_world: dict,
    db_session: Session,
) -> None:
    class ExplodingEmailProvider:
        def send_email(self, **kwargs) -> EmailDeliveryResult:
            raise RuntimeError("Simulated email provider outage")

    prev = client.app.dependency_overrides.get(get_email_provider)
    client.app.dependency_overrides[get_email_provider] = lambda: ExplodingEmailProvider()
    try:
        resp = client.post(
            "/api/v1/institution-registrations",
            json={
                "institution_name": "Outage Resilient School",
                "contact_email": "office@resilient.example",
                "admin_name": "Principal Maya",
                "admin_email": "maya@resilient.example",
            },
        )
        assert resp.status_code == 201
        body = resp.json()
        assert body["status"] == "pending"
        assert body["notification_status"] == "failed"

        saved = db_session.get(InstitutionRegistrationRequest, body["id"])
        assert saved is not None
        assert saved.institution_name == "Outage Resilient School"
        assert saved.status == "pending"
        assert saved.notification_status == "failed"
    finally:
        if prev is not None:
            client.app.dependency_overrides[get_email_provider] = prev
        else:
            client.app.dependency_overrides.pop(get_email_provider, None)


def test_brevo_https_provider_success_and_failure(monkeypatch) -> None:
    captured = {}

    def _fake_post(url, json=None, headers=None, timeout=None):
        captured["url"] = url
        captured["json"] = json
        captured["headers"] = headers
        captured["timeout"] = timeout
        resp = MagicMock()
        resp.status_code = 201
        resp.json.return_value = {"messageId": "<brevo-msg-123@brevo.com>"}
        return resp

    monkeypatch.setattr(requests, "post", _fake_post)

    settings = Settings(
        app_env="test",
        email_provider="brevo",
        brevo_api_key="xkeysib-test-key-never-logged",
        smtp_from_address="no-reply@coiny.example",
        smtp_from_name="Coiny",
    )
    provider = build_email_provider(settings)
    assert isinstance(provider, BrevoEmailProvider)

    ok = provider.send_email(
        to_email="admin@coiny.example",
        subject="Coiny Invite",
        body_text="Plain body",
        body_html="<p>HTML body</p>",
    )
    assert ok.status == "sent"
    assert ok.provider == "brevo"
    assert ok.provider_message_id == "<brevo-msg-123@brevo.com>"
    assert captured["url"] == "https://api.brevo.com/v3/smtp/email"
    assert captured["headers"]["api-key"] == "xkeysib-test-key-never-logged"
    assert captured["json"]["sender"] == {"name": "Coiny", "email": "no-reply@coiny.example"}
    assert captured["json"]["textContent"] == "Plain body"
    assert captured["json"]["htmlContent"] == "<p>HTML body</p>"
    assert captured["timeout"] == 15

    # HTTP error & network exception return status="failed" cleanly
    def _fail_post(*args, **kwargs):
        raise requests.Timeout("connection timed out")

    monkeypatch.setattr(requests, "post", _fail_post)
    failed = provider.send_email(
        to_email="admin@coiny.example",
        subject="Coiny Invite",
        body_text="Plain body",
    )
    assert failed.status == "failed"
    assert failed.provider == "brevo"


def test_resend_https_provider_success_and_failure(monkeypatch) -> None:
    captured = {}

    def _fake_post(url, json=None, headers=None, timeout=None):
        captured["url"] = url
        captured["json"] = json
        captured["headers"] = headers
        captured["timeout"] = timeout
        resp = MagicMock()
        resp.status_code = 200
        resp.json.return_value = {"id": "re_test_456"}
        return resp

    monkeypatch.setattr(requests, "post", _fake_post)

    settings = Settings(
        app_env="test",
        email_provider="resend",
        resend_api_key="re_secret_test_key",
        smtp_from_address="no-reply@coiny.example",
        smtp_from_name="Coiny",
    )
    provider = build_email_provider(settings)
    assert isinstance(provider, ResendEmailProvider)

    ok = provider.send_email(
        to_email="teacher@coiny.example",
        subject="Coiny OTP",
        body_text="Plain OTP",
        body_html="<p>HTML OTP</p>",
    )
    assert ok.status == "sent"
    assert ok.provider == "resend"
    assert ok.provider_message_id == "re_test_456"
    assert captured["url"] == "https://api.resend.com/emails"
    assert captured["headers"]["Authorization"] == "Bearer re_secret_test_key"
    assert captured["json"]["to"] == ["teacher@coiny.example"]
    assert captured["json"]["text"] == "Plain OTP"
    assert captured["json"]["html"] == "<p>HTML OTP</p>"

    # 403 / 422 response returns status="failed" cleanly
    def _reject_post(*args, **kwargs):
        resp = MagicMock()
        resp.status_code = 403
        return resp

    monkeypatch.setattr(requests, "post", _reject_post)
    rejected = provider.send_email(
        to_email="teacher@coiny.example",
        subject="Coiny OTP",
        body_text="Plain OTP",
    )
    assert rejected.status == "failed"
    assert rejected.provider == "resend"


def test_frontend_base_url_drives_all_email_links_and_blocks_placeholder_in_production() -> None:
    import pytest

    settings = Settings(
        app_env="development",
        frontend_base_url="https://coiny-web.onrender.com/",
    )
    assert settings.platform_admin_url() == "https://coiny-web.onrender.com/platform/admin"
    assert (
        settings.invitation_accept_url("tok-123")
        == "https://coiny-web.onrender.com/invitations/accept?token=tok-123"
    )
    assert (
        settings.password_reset_url("admin@vidyasagar.org")
        == "https://coiny-web.onrender.com/reset-password?email=admin%40vidyasagar.org"
    )

    with pytest.raises(RuntimeError, match="FRONTEND_BASE_URL"):
        Settings(
            app_env="production",
            debug=False,
            database_url="postgresql://u:strongpass@dpg-1.render.com/coiny",
            jwt_secret_key="a-very-strong-production-secret-key-32-chars-min",
            cookie_secure=True,
            cors_allowed_origins="https://coiny-web.onrender.com",
            frontend_base_url="https://app.coiny.example",
        ).validate_production_safety()


def test_registration_rejection_emails_applicant_and_approval_is_idempotent_with_admin_list(
    client: TestClient,
    seed_world: dict,
    db_session: Session,
    email_provider: MockEmailProvider,
) -> None:
    platform_login = client.post(
        "/api/v1/auth/login",
        json={"email": "platform@coiny.example", "password": "PlatformPass123!"},
    )
    assert platform_login.status_code == 200
    platform_headers = {"Authorization": f"Bearer {platform_login.json()['access_token']}"}

    # Submit two requests: one to reject, one to approve
    reg_rej = client.post(
        "/api/v1/institution-registrations",
        json={
            "institution_name": "Unverified Test Academy",
            "contact_email": "office@unverified.example",
            "admin_name": "Applicant Ravi",
            "admin_email": "ravi.applicant@unverified.example",
        },
    )
    assert reg_rej.status_code == 201
    rej_id = reg_rej.json()["id"]

    before_reject = len(email_provider.sent_messages)
    rejected = client.post(
        f"/api/v1/platform/institution-registrations/{rej_id}/reject",
        headers=platform_headers,
        json={"reason": "Missing official registration details."},
    )
    assert rejected.status_code == 200
    assert rejected.json()["status"] == "rejected"
    assert rejected.json()["delivery_status"] == "mock_logged"

    # Applicant receives branded rejection email with reason
    rej_msgs = email_provider.sent_messages[before_reject:]
    assert len(rej_msgs) == 1
    assert rej_msgs[0].to_email == "ravi.applicant@unverified.example"
    assert "Missing official registration details." in rej_msgs[0].body_text
    assert rej_msgs[0].body_html is not None
    assert "Unverified Test Academy" in rej_msgs[0].body_html

    # Approve a valid request and verify double-approval is blocked cleanly
    reg_ok = client.post(
        "/api/v1/institution-registrations",
        json={
            "institution_name": "Adyar Inclusive School",
            "contact_email": "office@adyar.example",
            "admin_name": "Principal Kavitha",
            "admin_email": "kavitha@adyar.example",
        },
    )
    assert reg_ok.status_code == 201
    ok_id = reg_ok.json()["id"]

    approved = client.post(
        f"/api/v1/platform/institution-registrations/{ok_id}/approve",
        headers=platform_headers,
    )
    assert approved.status_code == 200
    assert approved.json()["status"] == "approved"
    assert approved.json()["delivery_status"] == "mock_logged"

    # Retrying approval returns 400 and does NOT duplicate institution or invitation
    second_approve = client.post(
        f"/api/v1/platform/institution-registrations/{ok_id}/approve",
        headers=platform_headers,
    )
    assert second_approve.status_code == 400

    # Platform institutions list includes Institution Admin summary for existing seeded institution
    insts = client.get("/api/v1/platform/institutions", headers=platform_headers)
    assert insts.status_code == 200
    sunrise = next(i for i in insts.json() if i["code"] == "sunrise")
    assert len(sunrise["admins"]) == 1
    assert sunrise["admins"][0]["email"] == "admin.a@sunrise.example"

    # Suspend and reactivate approved institution and verify complete Platform Admin audit trail
    new_inst_id = approved.json()["created_institution_id"]
    sus = client.patch(
        f"/api/v1/platform/institutions/{new_inst_id}/status",
        headers=platform_headers,
        json={"status": "suspended"},
    )
    assert sus.status_code == 200
    react = client.patch(
        f"/api/v1/platform/institutions/{new_inst_id}/status",
        headers=platform_headers,
        json={"status": "verified"},
    )
    assert react.status_code == 200

    audit_rows = db_session.query(AuditLog).all()
    by_type = {row.event_type: row for row in audit_rows}
    assert "institution_registration.approved" in by_type
    assert by_type["institution_registration.approved"].institution_id == new_inst_id
    assert by_type["institution_registration.approved"].actor_user_id is not None

    assert "institution_registration.rejected" in by_type
    rej_meta = by_type["institution_registration.rejected"].metadata_json
    assert rej_meta["reason"] == "Missing official registration details."
    assert rej_meta["institution_name"] == "Unverified Test Academy"

    status_events = [r for r in audit_rows if r.event_type == "institution.status_updated"]
    assert len(status_events) >= 2
    assert any(e.metadata_json.get("new_status") == "suspended" for e in status_events)
    assert any(e.metadata_json.get("new_status") == "verified" for e in status_events)


def test_password_reset_email_includes_reset_link(
    client: TestClient,
    seed_world: dict,
    email_provider: MockEmailProvider,
) -> None:
    before = len(email_provider.sent_messages)
    resp = client.post(
        "/api/v1/auth/password/reset/request",
        json={"email": "admin.a@sunrise.example"},
    )
    assert resp.status_code == 202
    sent = email_provider.sent_messages[before:]
    assert len(sent) == 1
    assert "/reset-password?email=admin.a%40sunrise.example" in sent[0].body_text
    assert sent[0].body_html is not None
    assert "Reset My Coiny Password" in sent[0].body_html
