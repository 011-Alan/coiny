from enum import StrEnum


class UserStatus(StrEnum):
    PENDING = "pending"
    ACTIVE = "active"
    SUSPENDED = "suspended"
    DEACTIVATED = "deactivated"


class InstitutionStatus(StrEnum):
    PENDING_VERIFICATION = "pending_verification"
    VERIFIED = "verified"
    SUSPENDED = "suspended"


class AuthProviderType(StrEnum):
    GOOGLE = "google"
    EMAIL_PASSWORD = "email_password"
    EMAIL_OTP = "email_otp"
    PHONE_OTP = "phone_otp"


class InvitedRole(StrEnum):
    TEACHER = "teacher"
    INSTITUTION_ADMIN = "institution_admin"


class InvitationStatus(StrEnum):
    PENDING = "pending"
    ACCEPTED = "accepted"
    REVOKED = "revoked"
    EXPIRED = "expired"


class OtpChannel(StrEnum):
    EMAIL = "email"
    PHONE = "phone"


class OtpPurpose(StrEnum):
    LOGIN = "login"
    PASSWORD_RESET = "password_reset"
    VERIFY_EMAIL = "verify_email"
    VERIFY_PHONE = "verify_phone"


class StudentStatus(StrEnum):
    ACTIVE = "active"
    INACTIVE = "inactive"


class DeviceStatus(StrEnum):
    ACTIVE = "active"
    REVOKED = "revoked"
