from unittest.mock import MagicMock

from fastapi.testclient import TestClient
import requests
from sqlalchemy.orm import Session

from app.api.deps import get_email_provider
from app.api.routers.registrations import notify_platform_admins_of_registration
from app.core.config import Settings
from app.core.security import hash_password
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
