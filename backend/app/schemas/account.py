from datetime import datetime

from pydantic import BaseModel, EmailStr, Field


class AuthIdentitySummary(BaseModel):
    id: str
    provider_type: str
    identifier: str | None
    is_verified: bool
    linked_at: datetime


class UserMeResponse(BaseModel):
    id: str
    full_name: str
    primary_email: str | None
    email_verified: bool
    primary_phone: str | None
    phone_verified: bool
    status: str
    has_password: bool
    identities: list[AuthIdentitySummary]
    created_at: datetime
    last_login_at: datetime | None


class TeacherScopeSummary(BaseModel):
    teacher_profile_id: str
    institution_id: str
    cluster_ids: list[str]
    manageable_cluster_ids: list[str]


class UserPermissionsResponse(BaseModel):
    user_id: str
    is_platform_admin: bool
    institution_admin_ids: list[str]
    teacher_scopes: list[TeacherScopeSummary]


class LinkGoogleRequest(BaseModel):
    id_token: str = Field(..., min_length=10)


class LinkEmailRequest(BaseModel):
    email: EmailStr


class LinkEmailConfirmRequest(BaseModel):
    email: EmailStr
    code: str = Field(..., min_length=4, max_length=12)
    password: str | None = Field(default=None, min_length=10, max_length=128)


class LinkPhoneRequest(BaseModel):
    phone: str = Field(..., min_length=7, max_length=32)


class LinkPhoneConfirmRequest(BaseModel):
    phone: str = Field(..., min_length=7, max_length=32)
    code: str = Field(..., min_length=4, max_length=12)
