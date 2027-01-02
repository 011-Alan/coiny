from datetime import datetime
from typing import Any

from pydantic import BaseModel, EmailStr, Field


class InstitutionCreateRequest(BaseModel):
    name: str = Field(..., min_length=2, max_length=200)
    code: str = Field(..., min_length=2, max_length=64, pattern=r"^[a-zA-Z0-9_-]+$")
    contact_email: EmailStr | None = None
    contact_phone: str | None = Field(default=None, max_length=32)
    address: str | None = Field(default=None, max_length=500)


class InstitutionUpdateRequest(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=200)
    contact_email: EmailStr | None = None
    contact_phone: str | None = Field(default=None, max_length=32)
    address: str | None = Field(default=None, max_length=500)


class InstitutionStatusUpdateRequest(BaseModel):
    status: str = Field(..., pattern=r"^(verified|suspended)$")


class InstitutionAdminSummary(BaseModel):
    user_id: str
    full_name: str
    email: str | None = None
    is_active: bool = True


class InstitutionResponse(BaseModel):
    id: str
    name: str
    code: str
    status: str
    contact_email: str | None
    contact_phone: str | None = None
    address: str | None = None
    verified_at: datetime | None
    created_at: datetime
    admins: list[InstitutionAdminSummary] = Field(default_factory=list)


class ClusterCreateRequest(BaseModel):
    name: str = Field(..., min_length=1, max_length=150)
    description: str | None = None


class ClusterUpdateRequest(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=150)
    description: str | None = None
    is_active: bool | None = None


class ClusterResponse(BaseModel):
    id: str
    institution_id: str
    name: str
    description: str | None
    is_active: bool
    created_at: datetime


class StudentCreateRequest(BaseModel):
    display_name: str = Field(..., min_length=1, max_length=200)
    learning_grade: str = Field(default="kg", max_length=32)
    cluster_id: str
    accessibility_preferences: dict[str, Any] = Field(default_factory=dict)


class StudentUpdateRequest(BaseModel):
    display_name: str | None = Field(default=None, min_length=1, max_length=200)
    learning_grade: str | None = Field(default=None, max_length=32)
    accessibility_preferences: dict[str, Any] | None = None


class StudentSelfUpdateRequest(BaseModel):
    accessibility_preferences: dict[str, Any] | None = None
    progress_summary: dict[str, Any] | None = None


class StudentResponse(BaseModel):
    id: str
    institution_id: str
    display_name: str
    learning_grade: str
    accessibility_preferences: dict[str, Any]
    progress_summary: dict[str, Any]
    status: str
    cluster_ids: list[str] = Field(default_factory=list)


class AssignTeacherClusterRequest(BaseModel):
    teacher_profile_id: str
    cluster_id: str
    can_manage_students: bool = False


class AssignStudentClusterRequest(BaseModel):
    student_profile_id: str
    cluster_id: str


class TransferStudentClusterRequest(BaseModel):
    to_cluster_id: str
    from_cluster_id: str | None = None


class DevicePairRequest(BaseModel):
    cluster_id: str
    student_profile_id: str
    device_name: str = Field(..., min_length=1, max_length=150)
    device_platform: str = Field(default="android", pattern=r"^(android|windows)$")


class DevicePairResponse(BaseModel):
    device_id: str
    institution_id: str
    cluster_id: str
    student_profile_id: str
    device_name: str
    device_platform: str
    device_token: str
    expires_at: datetime


class DeviceSummaryResponse(BaseModel):
    device_id: str
    institution_id: str
    cluster_id: str
    student_profile_id: str
    device_name: str
    device_platform: str
    status: str
    expires_at: datetime
    last_seen_at: datetime | None
    revoked_at: datetime | None
    created_at: datetime


class TeacherSummaryResponse(BaseModel):
    teacher_profile_id: str
    user_id: str
    institution_id: str
    display_name: str
    primary_email: str | None
    primary_phone: str | None
    is_active: bool
    cluster_ids: list[str] = Field(default_factory=list)


class UserStatusUpdateRequest(BaseModel):
    status: str = Field(..., pattern=r"^(active|suspended)$")


class TeacherStatusUpdateRequest(BaseModel):
    is_active: bool


class StudentStatusUpdateRequest(BaseModel):
    status: str = Field(..., pattern=r"^(active|inactive)$")


class InstitutionRegistrationCreateRequest(BaseModel):
    institution_name: str = Field(..., min_length=2, max_length=200)
    institution_code: str | None = Field(
        default=None, min_length=2, max_length=64, pattern=r"^[a-zA-Z0-9_-]+$"
    )
    address: str | None = Field(default=None, max_length=500)
    contact_email: EmailStr
    contact_phone: str | None = Field(default=None, max_length=32)
    admin_name: str = Field(..., min_length=2, max_length=200)
    admin_email: EmailStr


class InstitutionRegistrationResponse(BaseModel):
    id: str
    institution_name: str
    institution_code: str | None
    address: str | None
    contact_email: str
    contact_phone: str | None
    admin_name: str
    admin_email: str
    status: str
    rejection_reason: str | None
    reviewed_at: datetime | None
    created_institution_id: str | None
    created_invitation_id: str | None
    notification_status: str | None = None
    delivery_status: str | None = None
    delivery_detail: str | None = None
    created_at: datetime


class InstitutionRegistrationApproveRequest(BaseModel):
    institution_code: str | None = Field(
        default=None, min_length=2, max_length=64, pattern=r"^[a-zA-Z0-9_-]+$"
    )


class InstitutionRegistrationRejectRequest(BaseModel):
    reason: str = Field(..., min_length=3, max_length=500)


class PracticeAssignmentCreateRequest(BaseModel):
    student_profile_id: str
    cluster_id: str | None = None
    learning_grade: str = Field(..., min_length=1, max_length=32)
    topic: str = Field(..., min_length=1, max_length=150)
    activity_title: str = Field(..., min_length=1, max_length=200)
    notes: str | None = Field(default=None, max_length=500)


class PracticeAssignmentUpdateRequest(BaseModel):
    status: str | None = Field(default=None, pattern=r"^(assigned|in_progress|completed)$")
    notes: str | None = Field(default=None, max_length=500)


class PracticeAssignmentResponse(BaseModel):
    id: str
    institution_id: str
    cluster_id: str | None
    student_profile_id: str
    assigned_by_user_id: str | None
    learning_grade: str
    topic: str
    activity_title: str
    notes: str | None
    status: str
    completed_at: datetime | None
    created_at: datetime
