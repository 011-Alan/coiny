from dataclasses import dataclass
from datetime import datetime, timezone
from email.message import EmailMessage
from email.utils import formataddr
import html
import logging
from pathlib import Path
import smtplib
from typing import Literal, Protocol

import requests

from app.core.config import Settings

logger = logging.getLogger(__name__)
_DEV_OUTBOX_PATH = Path(__file__).resolve().parents[2] / "dev_outbox.log"

DeliveryStatus = Literal["sent", "queued", "mock_logged", "failed"]


@dataclass(frozen=True)
class EmailDeliveryResult:
    status: DeliveryStatus
    provider: str
    provider_message_id: str | None = None
    detail: str | None = None


@dataclass(frozen=True)
class SentEmail:
    to_email: str
    subject: str
    body_text: str
    body_html: str | None = None


class EmailProvider(Protocol):
    def send_email(
        self,
        *,
        to_email: str,
        subject: str,
        body_text: str,
        body_html: str | None = None,
    ) -> EmailDeliveryResult:
        ...


def render_branded_email_html(
    *,
    title: str,
    greeting: str,
    paragraphs: list[str],
    highlight_label: str | None = None,
    highlight_value: str | None = None,
    action_url: str | None = None,
    action_label: str | None = None,
    footer_note: str = "If you did not expect this email, you can safely ignore it.",
) -> str:
    """Render an accessible, Coiny-branded HTML email using warm gold & cream styling."""
    esc_title = html.escape(title)
    esc_greeting = html.escape(greeting)
    esc_paragraphs = "".join(
        f'<p style="margin:0 0 14px;font-size:15px;line-height:1.55;color:#2E2416;">{html.escape(p)}</p>'
        for p in paragraphs
    )
    highlight_block = ""
    if highlight_value:
        label_html = (
            f'<div style="font-size:12px;text-transform:uppercase;letter-spacing:0.6px;'
            f'color:#6E4B1F;margin-bottom:6px;">{html.escape(highlight_label or "Code")}</div>'
        )
        highlight_block = (
            '<div style="margin:18px 0;padding:16px;background:#FFF7D6;border:1px solid #E5B94C;'
            'border-radius:12px;text-align:center;">'
            f"{label_html}"
            f'<div style="font-family:monospace;font-size:20px;font-weight:700;color:#4D2B00;'
            f'word-break:break-all;">{html.escape(highlight_value)}</div>'
            "</div>"
        )

    action_block = ""
    if action_url and action_label:
        esc_url = html.escape(action_url, quote=True)
        esc_label = html.escape(action_label)
        action_block = (
            '<div style="margin:22px 0;text-align:center;">'
            f'<a href="{esc_url}" style="display:inline-block;padding:12px 24px;'
            'background:#C88412;color:#FFFFFF;text-decoration:none;border-radius:10px;'
            f'font-size:15px;font-weight:600;">{esc_label}</a>'
            "</div>"
        )

    esc_footer = html.escape(footer_note)
    return (
        "<!DOCTYPE html>"
        '<html lang="en"><body style="margin:0;padding:24px;background:#FAF5E8;'
        'font-family:-apple-system,BlinkMacSystemFont,\'Segoe UI\',Roboto,Arial,sans-serif;">'
        '<div style="max-width:560px;margin:0 auto;background:#FFFDF7;'
        'border:1px solid #EADBB9;border-radius:16px;overflow:hidden;">'
        '<div style="background:#F7C948;padding:20px 24px;border-bottom:1px solid #E5B94C;">'
        '<div style="font-size:20px;font-weight:700;color:#4D2B00;">Coiny</div>'
        '<div style="font-size:13px;color:#6E4B1F;">A Little World of Money &amp; Learning</div>'
        "</div>"
        '<div style="padding:24px;">'
        f'<h1 style="margin:0 0 14px;font-size:20px;color:#3B2300;">{esc_title}</h1>'
        f'<p style="margin:0 0 14px;font-size:15px;line-height:1.55;color:#2E2416;">{esc_greeting}</p>'
        f"{esc_paragraphs}"
        f"{action_block}"
        f"{highlight_block}"
        '<hr style="border:none;border-top:1px solid #EFE4CA;margin:20px 0;">'
        f'<p style="margin:0;font-size:12px;line-height:1.5;color:#6B5B45;">{esc_footer}</p>'
        "</div></div></body></html>"
    )


class MockEmailProvider:
    """Safe development/test email provider. Never logs OTPs or secrets in production."""

    def __init__(
        self,
        *,
        capture_messages: bool = False,
        dev_outbox_path: Path | None = None,
    ) -> None:
        self.capture_messages = capture_messages
        self.dev_outbox_path = dev_outbox_path
        self.sent_messages: list[SentEmail] = []

    def send_email(
        self,
        *,
        to_email: str,
        subject: str,
        body_text: str,
        body_html: str | None = None,
    ) -> EmailDeliveryResult:
        if self.capture_messages:
            self.sent_messages.append(
                SentEmail(
                    to_email=to_email,
                    subject=subject,
                    body_text=body_text,
                    body_html=body_html,
                )
            )
        if self.dev_outbox_path is not None:
            timestamp = datetime.now(timezone.utc).isoformat()
            entry = (
                f"\n--- [DEV EMAIL {timestamp}] ---\n"
                f"To: {to_email}\n"
                f"Subject: {subject}\n"
                f"{body_text}\n"
                f"--- [END DEV EMAIL] ---\n"
            )
            self.dev_outbox_path.parent.mkdir(parents=True, exist_ok=True)
            with self.dev_outbox_path.open("a", encoding="utf-8") as fh:
                fh.write(entry)
        # Never log body_text because it may contain an OTP or invitation token.
        logger.info("MockEmailProvider dispatched email to=%s subject=%s", to_email, subject)
        return EmailDeliveryResult(
            status="mock_logged",
            provider="mock",
            detail="Development mock mode (no external email sent).",
        )


class SmtpEmailProvider:
    """SMTP email provider configured purely via environment variables."""

    def __init__(self, settings: Settings) -> None:
        self._settings = settings

    def send_email(
        self,
        *,
        to_email: str,
        subject: str,
        body_text: str,
        body_html: str | None = None,
    ) -> EmailDeliveryResult:
        if not self._settings.smtp_host or not self._settings.smtp_host.strip():
            logger.error("SmtpEmailProvider called without SMTP_HOST configured.")
            return EmailDeliveryResult(
                status="failed",
                provider="smtp",
                detail="SMTP_HOST is not configured on the server.",
            )

        msg = EmailMessage()
        msg["Subject"] = subject
        msg["From"] = formataddr(
            (self._settings.smtp_from_name, self._settings.smtp_from_address)
        )
        msg["To"] = to_email
        msg.set_content(body_text)
        if body_html:
            msg.add_alternative(body_html, subtype="html")

        try:
            if self._settings.smtp_use_ssl or self._settings.smtp_port == 465:
                with smtplib.SMTP_SSL(
                    self._settings.smtp_host,
                    self._settings.smtp_port,
                    timeout=15,
                ) as client:
                    if self._settings.smtp_username:
                        client.login(
                            self._settings.smtp_username,
                            self._settings.smtp_password,
                        )
                    client.send_message(msg)
            else:
                with smtplib.SMTP(
                    self._settings.smtp_host,
                    self._settings.smtp_port,
                    timeout=15,
                ) as client:
                    if self._settings.smtp_use_tls:
                        client.starttls()
                    if self._settings.smtp_username:
                        client.login(
                            self._settings.smtp_username,
                            self._settings.smtp_password,
                        )
                    client.send_message(msg)
            logger.info("SmtpEmailProvider sent email to=%s subject=%s", to_email, subject)
            return EmailDeliveryResult(status="sent", provider="smtp")
        except (smtplib.SMTPException, OSError) as exc:
            logger.warning(
                "SmtpEmailProvider delivery failed to=%s error_type=%s",
                to_email,
                type(exc).__name__,
            )
            return EmailDeliveryResult(
                status="failed",
                provider="smtp",
                detail="Email delivery failed. Please verify SMTP server configuration.",
            )


class BrevoEmailProvider:
    """Brevo Transactional Email HTTPS API (port 443, Render Free-tier compatible)."""

    BREVO_API_URL = "https://api.brevo.com/v3/smtp/email"

    def __init__(self, settings: Settings) -> None:
        self._settings = settings

    def send_email(
        self,
        *,
        to_email: str,
        subject: str,
        body_text: str,
        body_html: str | None = None,
    ) -> EmailDeliveryResult:
        api_key = self._settings.brevo_api_key.strip()
        from_addr = self._settings.smtp_from_address.strip()
        from_name = self._settings.smtp_from_name.strip() or "Coiny"
        if not api_key or not from_addr:
            logger.error("BrevoEmailProvider missing BREVO_API_KEY or SMTP_FROM_ADDRESS.")
            return EmailDeliveryResult(
                status="failed",
                provider="brevo",
                detail="Brevo API key or sender email address is not configured on the server.",
            )

        payload: dict = {
            "sender": {"name": from_name, "email": from_addr},
            "to": [{"email": to_email}],
            "subject": subject,
            "textContent": body_text,
        }
        if body_html:
            payload["htmlContent"] = body_html

        try:
            response = requests.post(
                self.BREVO_API_URL,
                json=payload,
                headers={
                    "api-key": api_key,
                    "Content-Type": "application/json",
                    "Accept": "application/json",
                },
                timeout=15,
            )
            if 200 <= response.status_code < 300:
                msg_id: str | None = None
                try:
                    data = response.json()
                    if isinstance(data, dict) and data.get("messageId"):
                        msg_id = str(data["messageId"])
                except ValueError:
                    pass
                logger.info("BrevoEmailProvider accepted email to=%s subject=%s", to_email, subject)
                return EmailDeliveryResult(
                    status="sent",
                    provider="brevo",
                    provider_message_id=msg_id,
                )
            logger.warning(
                "BrevoEmailProvider rejected email to=%s http_status=%s",
                to_email,
                response.status_code,
            )
            return EmailDeliveryResult(
                status="failed",
                provider="brevo",
                detail=f"Brevo rejected the email request (HTTP {response.status_code}).",
            )
        except requests.RequestException as exc:
            logger.warning(
                "BrevoEmailProvider network failure to=%s error_type=%s",
                to_email,
                type(exc).__name__,
            )
            return EmailDeliveryResult(
                status="failed",
                provider="brevo",
                detail="Could not reach Brevo email API over HTTPS.",
            )


class ResendEmailProvider:
    """Resend Transactional Email HTTPS API (port 443, Render Free-tier compatible)."""

    RESEND_API_URL = "https://api.resend.com/emails"

    def __init__(self, settings: Settings) -> None:
        self._settings = settings

    def send_email(
        self,
        *,
        to_email: str,
        subject: str,
        body_text: str,
        body_html: str | None = None,
    ) -> EmailDeliveryResult:
        api_key = self._settings.resend_api_key.strip()
        from_addr = self._settings.smtp_from_address.strip()
        from_name = self._settings.smtp_from_name.strip() or "Coiny"
        if not api_key or not from_addr:
            logger.error("ResendEmailProvider missing RESEND_API_KEY or SMTP_FROM_ADDRESS.")
            return EmailDeliveryResult(
                status="failed",
                provider="resend",
                detail="Resend API key or sender email address is not configured on the server.",
            )

        payload: dict = {
            "from": formataddr((from_name, from_addr)),
            "to": [to_email],
            "subject": subject,
            "text": body_text,
        }
        if body_html:
            payload["html"] = body_html

        try:
            response = requests.post(
                self.RESEND_API_URL,
                json=payload,
                headers={
                    "Authorization": f"Bearer {api_key}",
                    "Content-Type": "application/json",
                    "Accept": "application/json",
                },
                timeout=15,
            )
            if 200 <= response.status_code < 300:
                msg_id: str | None = None
                try:
                    data = response.json()
                    if isinstance(data, dict) and data.get("id"):
                        msg_id = str(data["id"])
                except ValueError:
                    pass
                logger.info("ResendEmailProvider accepted email to=%s subject=%s", to_email, subject)
                return EmailDeliveryResult(
                    status="sent",
                    provider="resend",
                    provider_message_id=msg_id,
                )
            logger.warning(
                "ResendEmailProvider rejected email to=%s http_status=%s",
                to_email,
                response.status_code,
            )
            return EmailDeliveryResult(
                status="failed",
                provider="resend",
                detail=f"Resend rejected the email request (HTTP {response.status_code}).",
            )
        except requests.RequestException as exc:
            logger.warning(
                "ResendEmailProvider network failure to=%s error_type=%s",
                to_email,
                type(exc).__name__,
            )
            return EmailDeliveryResult(
                status="failed",
                provider="resend",
                detail="Could not reach Resend email API over HTTPS.",
            )


def build_email_provider(settings: Settings) -> EmailProvider:
    if settings.email_provider == "brevo":
        return BrevoEmailProvider(settings)
    if settings.email_provider == "resend":
        return ResendEmailProvider(settings)
    if settings.email_provider == "smtp":
        return SmtpEmailProvider(settings)
    return MockEmailProvider(
        capture_messages=(settings.app_env == "test"),
        dev_outbox_path=(_DEV_OUTBOX_PATH if settings.app_env == "development" else None),
    )
