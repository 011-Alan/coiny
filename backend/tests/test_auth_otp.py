from datetime import timedelta

from fastapi.testclient import TestClient
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.security import utc_now
from app.models.auth import OtpVerification
from app.models.user import User
from app.providers.email import MockEmailProvider
from app.providers.sms import MockSmsProvider
from tests.conftest import extract_otp_from_text


def test_email_otp_valid_and_single_use(
    client: TestClient,
    seed_world: dict,
    email_provider: MockEmailProvider,
) -> None:
    req = client.post("/api/v1/auth/email-otp/request", json={"email": "meera@sunrise.example"})
    assert req.status_code == 202
    assert len(email_provider.sent_messages) == 1
    code = extract_otp_from_text(email_provider.sent_messages[-1].body_text)

    # First verification succeeds
    verify = client.post(
        "/api/v1/auth/email-otp/verify",
        json={"email": "meera@sunrise.example", "code": code},
    )
    assert verify.status_code == 200
    assert verify.json()["access_token"]

    # Reusing the same OTP must fail
    reuse = client.post(
        "/api/v1/auth/email-otp/verify",
        json={"email": "meera@sunrise.example", "code": code},
    )
    assert reuse.status_code == 401


def test_email_otp_expired_and_incorrect(
    client: TestClient,
    seed_world: dict,
    email_provider: MockEmailProvider,
    db_session: Session,
) -> None:
    client.post("/api/v1/auth/email-otp/request", json={"email": "meera@sunrise.example"})
    code = extract_otp_from_text(email_provider.sent_messages[-1].body_text)

    # Incorrect code fails
    wrong = client.post(
        "/api/v1/auth/email-otp/verify",
        json={"email": "meera@sunrise.example", "code": "000000" if code != "000000" else "999999"},
    )
    assert wrong.status_code == 401

    # Force expiry in DB and verify rejection
    otp = db_session.execute(select(OtpVerification)).scalars().first()
    assert otp is not None
    otp.expires_at = utc_now() - timedelta(minutes=1)
    db_session.commit()

    expired = client.post(
        "/api/v1/auth/email-otp/verify",
        json={"email": "meera@sunrise.example", "code": code},
    )
    assert expired.status_code == 401
    assert expired.json()["error"]["code"] == "otp_expired"


def test_unregistered_email_otp_does_not_create_account(
    client: TestClient,
    seed_world: dict,
    email_provider: MockEmailProvider,
    db_session: Session,
) -> None:
    resp = client.post("/api/v1/auth/email-otp/request", json={"email": "unknown@external.example"})
    assert resp.status_code == 202
    assert len(email_provider.sent_messages) == 0

    user = db_session.execute(
        select(User).where(User.primary_email == "unknown@external.example")
    ).scalar_one_or_none()
    assert user is None


def test_phone_otp_with_mock_provider(
    client: TestClient,
    seed_world: dict,
    sms_provider: MockSmsProvider,
) -> None:
    req = client.post("/api/v1/auth/phone-otp/request", json={"phone": "+919811112222"})
    assert req.status_code == 202
    assert len(sms_provider.sent_messages) == 1
    code = extract_otp_from_text(sms_provider.sent_messages[-1].message)

    verify = client.post(
        "/api/v1/auth/phone-otp/verify",
        json={"phone": "+919811112222", "code": code},
    )
    assert verify.status_code == 200
    access = verify.json()["access_token"]

    me = client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {access}"})
    assert me.status_code == 200
    assert me.json()["id"] == seed_world["teacher_a"].id
