import smtplib
from unittest.mock import MagicMock

from fastapi.testclient import TestClient
import requests

from app.core.config import Settings
from app.providers.email import (
    MockEmailProvider,
    SmtpEmailProvider,
    render_branded_email_html,
)
from app.providers.sms import (
    Msg91SmsProvider,
    TwilioSmsProvider,
    WebhookSmsProvider,
    build_sms_provider,
)
from tests.conftest import extract_invite_token_from_text


def _login_bearer(client: TestClient, email: str, password: str) -> dict[str, str]:
    resp = client.post("/api/v1/auth/login", json={"email": email, "password": password})
    assert resp.status_code == 200
    assert resp.headers.get("X-CSRF-Token")
    return {"Authorization": f"Bearer {resp.json()['access_token']}"}


def test_branded_html_email_and_smtp_success_and_failure(monkeypatch) -> None:
    html_body = render_branded_email_html(
        title="Welcome to Coiny",
        greeting="Hello Meera,",
        paragraphs=["Please activate your account."],
        highlight_label="Invitation Token",
        highlight_value="tok_abc123",
        action_url="https://app.coiny.example/invitations/accept?token=tok_abc123",
        action_label="Activate Account",
    )
    assert "Coiny" in html_body
    assert "tok_abc123" in html_body
    assert "Activate Account" in html_body

    # Success via STARTTLS SMTP
    sent_messages = []

    class FakeSmtp:
        def __init__(self, host, port, timeout=15):
            self.host = host
            self.port = port
            self.started_tls = False
            self.logged_in = False

        def __enter__(self):
            return self

        def __exit__(self, *args):
            return False

        def starttls(self):
            self.started_tls = True

        def login(self, user, pw):
            self.logged_in = True

        def send_message(self, msg):
            sent_messages.append(msg)

    monkeypatch.setattr(smtplib, "SMTP", FakeSmtp)

    settings = Settings(
        app_env="test",
        email_provider="smtp",
        smtp_host="smtp.coiny.example",
        smtp_port=587,
        smtp_username="mailer",
        smtp_password="secret",
        smtp_from_address="no-reply@coiny.example",
        smtp_use_tls=True,
    )
    provider = SmtpEmailProvider(settings)
    ok = provider.send_email(
        to_email="teacher@coiny.example",
        subject="Test Subject",
        body_text="Plain fallback",
        body_html=html_body,
    )
    assert ok.status == "sent"
    assert ok.provider == "smtp"
    assert len(sent_messages) == 1
    assert sent_messages[0].is_multipart()

    # Failure via SMTPException returns failed status instead of crashing or falsely reporting sent
    class FailingSmtp(FakeSmtp):
        def send_message(self, msg):
            raise smtplib.SMTPException("relay denied")

    monkeypatch.setattr(smtplib, "SMTP", FailingSmtp)
    failed = provider.send_email(
        to_email="teacher@coiny.example",
        subject="Test Subject",
        body_text="Plain fallback",
    )
    assert failed.status == "failed"
    assert failed.provider == "smtp"


def test_sms_providers_twilio_msg91_and_webhook(monkeypatch) -> None:
    # Twilio success
    fake_twilio_resp = MagicMock()
    fake_twilio_resp.content = b'{"sid": "SM12345", "status": "queued"}'
    fake_twilio_resp.json.return_value = {"sid": "SM12345", "status": "queued"}
    fake_twilio_resp.raise_for_status.return_value = None
    monkeypatch.setattr(requests, "post", lambda *a, **kw: fake_twilio_resp)

    twilio_settings = Settings(
        app_env="test",
        sms_provider="twilio",
        twilio_account_sid="AC123",
        twilio_auth_token="tok_secret",
        twilio_from_number="+15550001111",
    )
    twilio_provider = build_sms_provider(twilio_settings)
    assert isinstance(twilio_provider, TwilioSmsProvider)
    res_t = twilio_provider.send_sms(to_phone="+919876543210", message="Code 123456")
    assert res_t.status == "queued"
    assert res_t.provider_message_id == "SM12345"

    # MSG91 success
    fake_msg91_resp = MagicMock()
    fake_msg91_resp.content = b'{"type": "success", "message": "req_999"}'
    fake_msg91_resp.json.return_value = {"type": "success", "message": "req_999"}
    fake_msg91_resp.raise_for_status.return_value = None
    monkeypatch.setattr(requests, "post", lambda *a, **kw: fake_msg91_resp)

    msg91_settings = Settings(
        app_env="test",
        sms_provider="msg91",
        msg91_auth_key="auth_key_123",
        msg91_template_id="tpl_123",
    )
    msg91_provider = build_sms_provider(msg91_settings)
    assert isinstance(msg91_provider, Msg91SmsProvider)
    res_m = msg91_provider.send_sms(to_phone="+919876543210", message="Code 123456")
    assert res_m.status == "queued"
    assert res_m.provider_message_id == "req_999"

    # Webhook failure handled cleanly
    def _boom(*args, **kwargs):
        raise requests.ConnectionError("gateway offline")

    monkeypatch.setattr(requests, "post", _boom)
    webhook_settings = Settings(
        app_env="test",
        sms_provider="webhook",
        sms_api_url="https://sms.coiny.example/send",
        sms_api_key="key123",
    )
    webhook_provider = build_sms_provider(webhook_settings)
    assert isinstance(webhook_provider, WebhookSmsProvider)
    res_w = webhook_provider.send_sms(to_phone="+919876543210", message="Code 123456")
    assert res_w.status == "failed"


def test_platform_admin_list_resend_and_revoke_institution_admin_invitations(
    client: TestClient,
    seed_world: dict,
    email_provider: MockEmailProvider,
) -> None:
    platform_headers = _login_bearer(client, "platform@coiny.example", "PlatformPass123!")
    admin_a_headers = _login_bearer(client, "admin.a@sunrise.example", "AdminAPass123!")
    inst_a = seed_world["inst_a"].id

    # Platform Admin invites a second Institution Admin
    create_admin_inv = client.post(
        "/api/v1/invitations",
        headers=platform_headers,
        json={
            "institution_id": inst_a,
            "invited_role": "institution_admin",
            "target_name": "Vice Principal Arun",
            "target_email": "arun.admin@sunrise.example",
        },
    )
    assert create_admin_inv.status_code == 201
    assert create_admin_inv.json()["delivery_status"] == "mock_logged"
    inv_id = create_admin_inv.json()["id"]
    first_token = extract_invite_token_from_text(email_provider.sent_messages[-1].body_text)
    assert email_provider.sent_messages[-1].body_html is not None
    assert "Activate My Coiny Account" in email_provider.sent_messages[-1].body_html

    # Institution Admin also creates a teacher invitation
    create_teacher_inv = client.post(
        "/api/v1/invitations",
        headers=admin_a_headers,
        json={
            "institution_id": inst_a,
            "invited_role": "teacher",
            "target_name": "Teacher Kavya",
            "target_email": "kavya@sunrise.example",
            "assigned_cluster_ids": [seed_world["cluster_a1"].id],
        },
    )
    assert create_teacher_inv.status_code == 201
    teacher_inv_id = create_teacher_inv.json()["id"]

    # Platform Admin lists ONLY institution_admin invitations (role-scoped)
    listed = client.get(
        f"/api/v1/platform/institutions/{inst_a}/invitations",
        headers=platform_headers,
    )
    assert listed.status_code == 200
    assert [i["id"] for i in listed.json()] == [inv_id]

    # Institution Admin cannot access platform invitation management endpoints
    assert (
        client.get(
            f"/api/v1/platform/institutions/{inst_a}/invitations",
            headers=admin_a_headers,
        ).status_code
        == 403
    )

    # Platform Admin cannot resend a teacher invitation via platform endpoint
    assert (
        client.post(
            f"/api/v1/platform/institutions/{inst_a}/invitations/{teacher_inv_id}/resend",
            headers=platform_headers,
        ).status_code
        == 403
    )

    # Platform Admin resends Institution Admin invitation -> rotates token
    resent = client.post(
        f"/api/v1/platform/institutions/{inst_a}/invitations/{inv_id}/resend",
        headers=platform_headers,
    )
    assert resent.status_code == 200
    assert resent.json()["delivery_status"] == "mock_logged"
    second_token = extract_invite_token_from_text(email_provider.sent_messages[-1].body_text)
    assert second_token != first_token
    assert client.post("/api/v1/invitations/verify", json={"token": first_token}).status_code == 400
    assert client.post("/api/v1/invitations/verify", json={"token": second_token}).status_code == 200

    # Platform Admin revokes Institution Admin invitation
    revoked = client.post(
        f"/api/v1/platform/institutions/{inst_a}/invitations/{inv_id}/revoke",
        headers=platform_headers,
    )
    assert revoked.status_code == 200
    assert client.post("/api/v1/invitations/verify", json={"token": second_token}).status_code == 400
