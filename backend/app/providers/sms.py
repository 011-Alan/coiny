from dataclasses import dataclass
from datetime import datetime, timezone
import logging
from pathlib import Path
from typing import Literal, Protocol

import requests

from app.core.config import Settings

logger = logging.getLogger(__name__)
_DEV_OUTBOX_PATH = Path(__file__).resolve().parents[2] / "dev_outbox.log"

SmsDeliveryStatus = Literal["sent", "queued", "mock_logged", "failed"]


@dataclass(frozen=True)
class SmsDeliveryResult:
    status: SmsDeliveryStatus
    provider: str
    provider_message_id: str | None = None
    detail: str | None = None


@dataclass(frozen=True)
class SentSms:
    to_phone: str
    message: str


class SmsProvider(Protocol):
    """Modular SMS provider interface so providers can be swapped without touching auth logic."""

    def send_sms(self, *, to_phone: str, message: str) -> SmsDeliveryResult:
        ...


class MockSmsProvider:
    """Safe development/test SMS provider. Never logs OTPs or message bodies."""

    def __init__(
        self,
        *,
        capture_messages: bool = False,
        dev_outbox_path: Path | None = None,
    ) -> None:
        self.capture_messages = capture_messages
        self.dev_outbox_path = dev_outbox_path
        self.sent_messages: list[SentSms] = []

    def send_sms(self, *, to_phone: str, message: str) -> SmsDeliveryResult:
        if self.capture_messages:
            self.sent_messages.append(SentSms(to_phone=to_phone, message=message))
        if self.dev_outbox_path is not None:
            timestamp = datetime.now(timezone.utc).isoformat()
            entry = (
                f"\n--- [DEV SMS {timestamp}] ---\n"
                f"To: {to_phone}\n"
                f"{message}\n"
                f"--- [END DEV SMS] ---\n"
            )
            self.dev_outbox_path.parent.mkdir(parents=True, exist_ok=True)
            with self.dev_outbox_path.open("a", encoding="utf-8") as fh:
                fh.write(entry)
        # Never log message body because it contains OTPs or invitation tokens.
        logger.info("MockSmsProvider dispatched SMS to=%s", to_phone)
        return SmsDeliveryResult(
            status="mock_logged",
            provider="mock",
            detail="Development mock mode (no external SMS sent).",
        )


class WebhookSmsProvider:
    """Generic HTTPS SMS gateway adapter configured via environment variables."""

    def __init__(self, settings: Settings) -> None:
        self._settings = settings

    def send_sms(self, *, to_phone: str, message: str) -> SmsDeliveryResult:
        if not self._settings.sms_api_url or not self._settings.sms_api_key:
            logger.error("WebhookSmsProvider missing SMS_API_URL or SMS_API_KEY.")
            return SmsDeliveryResult(
                status="failed",
                provider="webhook",
                detail="SMS webhook URL or API key is not configured.",
            )
        try:
            response = requests.post(
                self._settings.sms_api_url,
                json={
                    "to": to_phone,
                    "sender_id": self._settings.sms_sender_id,
                    "message": message,
                },
                headers={"Authorization": f"Bearer {self._settings.sms_api_key}"},
                timeout=15,
            )
            response.raise_for_status()
            provider_id: str | None = None
            status_val: SmsDeliveryStatus = "queued"
            try:
                data = response.json()
                if isinstance(data, dict):
                    raw_id = data.get("id") or data.get("message_id")
                    if raw_id is not None:
                        provider_id = str(raw_id)
                    if str(data.get("status", "")).lower() in {"sent", "delivered"}:
                        status_val = "sent"
            except ValueError:
                pass
            logger.info("WebhookSmsProvider accepted SMS to=%s status=%s", to_phone, status_val)
            return SmsDeliveryResult(
                status=status_val,
                provider="webhook",
                provider_message_id=provider_id,
            )
        except requests.RequestException as exc:
            logger.warning(
                "WebhookSmsProvider delivery failed to=%s error_type=%s",
                to_phone,
                type(exc).__name__,
            )
            return SmsDeliveryResult(
                status="failed",
                provider="webhook",
                detail="SMS gateway could not deliver the message.",
            )


class TwilioSmsProvider:
    """Twilio REST API SMS adapter configured exclusively via backend environment variables."""

    def __init__(self, settings: Settings) -> None:
        self._settings = settings

    def send_sms(self, *, to_phone: str, message: str) -> SmsDeliveryResult:
        sid = self._settings.twilio_account_sid.strip()
        token = self._settings.twilio_auth_token.strip()
        from_num = self._settings.twilio_from_number.strip()
        if not sid or not token or not from_num:
            logger.error("TwilioSmsProvider missing TWILIO_ACCOUNT_SID/AUTH_TOKEN/FROM_NUMBER.")
            return SmsDeliveryResult(
                status="failed",
                provider="twilio",
                detail="Twilio SMS credentials are not fully configured on the server.",
            )
        url = f"https://api.twilio.com/2010-04-01/Accounts/{sid}/Messages.json"
        try:
            response = requests.post(
                url,
                data={"To": to_phone, "From": from_num, "Body": message},
                auth=(sid, token),
                timeout=15,
            )
            response.raise_for_status()
            data = response.json() if response.content else {}
            twilio_status = str(data.get("status", "queued")).lower()
            mapped: SmsDeliveryStatus = (
                "sent" if twilio_status in {"sent", "delivered"} else "queued"
            )
            provider_id = str(data["sid"]) if "sid" in data else None
            logger.info("TwilioSmsProvider dispatched SMS to=%s status=%s", to_phone, mapped)
            return SmsDeliveryResult(
                status=mapped,
                provider="twilio",
                provider_message_id=provider_id,
            )
        except requests.RequestException as exc:
            logger.warning(
                "TwilioSmsProvider delivery failed to=%s error_type=%s",
                to_phone,
                type(exc).__name__,
            )
            return SmsDeliveryResult(
                status="failed",
                provider="twilio",
                detail="Twilio could not deliver the SMS message.",
            )


class Msg91SmsProvider:
    """MSG91 HTTPS SMS adapter (India DLT-ready) configured via environment variables."""

    MSG91_FLOW_URL = "https://control.msg91.com/api/v5/flow/"

    def __init__(self, settings: Settings) -> None:
        self._settings = settings

    def send_sms(self, *, to_phone: str, message: str) -> SmsDeliveryResult:
        auth_key = self._settings.msg91_auth_key.strip()
        template_id = self._settings.msg91_template_id.strip()
        if not auth_key or not template_id:
            logger.error("Msg91SmsProvider missing MSG91_AUTH_KEY or MSG91_TEMPLATE_ID.")
            return SmsDeliveryResult(
                status="failed",
                provider="msg91",
                detail="MSG91 credentials are not fully configured on the server.",
            )
        normalized_mobile = to_phone.lstrip("+")
        try:
            response = requests.post(
                self.MSG91_FLOW_URL,
                json={
                    "template_id": template_id,
                    "sender": self._settings.sms_sender_id,
                    "recipients": [
                        {
                            "mobiles": normalized_mobile,
                            "message": message,
                        }
                    ],
                },
                headers={
                    "authkey": auth_key,
                    "Content-Type": "application/json",
                },
                timeout=15,
            )
            response.raise_for_status()
            data = response.json() if response.content else {}
            if str(data.get("type", "")).lower() == "error":
                return SmsDeliveryResult(
                    status="failed",
                    provider="msg91",
                    detail="MSG91 rejected the SMS request.",
                )
            req_id = str(data["message"]) if data.get("message") else None
            logger.info("Msg91SmsProvider queued SMS to=%s", to_phone)
            return SmsDeliveryResult(
                status="queued",
                provider="msg91",
                provider_message_id=req_id,
            )
        except requests.RequestException as exc:
            logger.warning(
                "Msg91SmsProvider delivery failed to=%s error_type=%s",
                to_phone,
                type(exc).__name__,
            )
            return SmsDeliveryResult(
                status="failed",
                provider="msg91",
                detail="MSG91 could not deliver the SMS message.",
            )


def build_sms_provider(settings: Settings) -> SmsProvider:
    if settings.sms_provider == "twilio":
        return TwilioSmsProvider(settings)
    if settings.sms_provider == "msg91":
        return Msg91SmsProvider(settings)
    if settings.sms_provider == "webhook":
        return WebhookSmsProvider(settings)
    return MockSmsProvider(
        capture_messages=(settings.app_env == "test"),
        dev_outbox_path=(_DEV_OUTBOX_PATH if settings.app_env == "development" else None),
    )
