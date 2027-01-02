from datetime import datetime

from pydantic import BaseModel, EmailStr, Field

from app.models.enums import InvitedRole


class InvitationCreateRequest(BaseModel):
    institution_id: str
    invited_role: InvitedRole
    target_name: str = Field(..., min_length=1, max_length=200)
    target_email: EmailStr | None = None
    target_phone: str | None = Field(default=None, min_length=7, max_length=32)
    assigned_cluster_ids: list[str] = Field(default_factory=list)
    can_manage_students: bool = False


class InvitationResponse(BaseModel):
    id: str
    institution_id: str
    invited_role: str
    target_name: str
    target_email: str | None
    target_phone: str | None
    assigned_cluster_ids: list[str]
    can_manage_students: bool
    status: str
    expires_at: datetime
    created_at: datetime
    delivery_status: str | None = None
    delivery_detail: str | None = None


class InvitationVerifyRequest(BaseModel):
    token: str = Field(..., min_length=16)


class InvitationVerifyResponse(BaseModel):
    invitation_id: str
    institution_id: str
    institution_name: str
    invited_role: str
    target_name: str
    has_registered_email: bool
    has_registered_phone: bool
    expires_at: datetime


class InvitationAcceptRequest(BaseModel):
    token: str = Field(..., min_length=16)
    contact_email: EmailStr | None = None
    contact_phone: str | None = Field(default=None, min_length=7, max_length=32)
    full_name: str | None = Field(default=None, min_length=1, max_length=200)
    password: str | None = Field(default=None, min_length=10, max_length=128)


class InvitationAcceptResponse(BaseModel):
    user_id: str
    full_name: str
    status: str
    invited_role: str
    institution_id: str
    message: str
