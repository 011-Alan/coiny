from datetime import datetime
import uuid

from sqlalchemy import JSON, Boolean, DateTime, ForeignKey, Index, String, Text, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base
from app.core.security import utc_now
from app.models.enums import DeviceStatus, PracticeAssignmentStatus, StudentStatus


def _uuid_str() -> str:
    return str(uuid.uuid4())


class StudentProfile(Base):
    """Educational profile for a student, logically separated from auth credentials."""

    __tablename__ = "student_profiles"
    __table_args__ = (
        Index("ix_student_profiles_institution_id", "institution_id"),
    )

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid_str)
    institution_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("institutions.id", ondelete="CASCADE"), nullable=False
    )
    display_name: Mapped[str] = mapped_column(String(200), nullable=False)
    learning_grade: Mapped[str] = mapped_column(String(32), nullable=False, default="kg")
    accessibility_preferences: Mapped[dict] = mapped_column(JSON, nullable=False, default=dict)
    progress_summary: Mapped[dict] = mapped_column(JSON, nullable=False, default=dict)
    status: Mapped[str] = mapped_column(
        String(32), nullable=False, default=StudentStatus.ACTIVE.value, index=True
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now, onupdate=utc_now
    )


class TeacherClusterMembership(Base):
    """Assigns a teacher to an authorised cluster within their institution."""

    __tablename__ = "teacher_cluster_memberships"
    __table_args__ = (
        UniqueConstraint("teacher_profile_id", "cluster_id", name="uq_teacher_cluster"),
        Index("ix_teacher_cluster_cluster_id", "cluster_id"),
    )

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid_str)
    teacher_profile_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("teacher_profiles.id", ondelete="CASCADE"), nullable=False
    )
    cluster_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("clusters.id", ondelete="CASCADE"), nullable=False
    )
    can_manage_students: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    assigned_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now
    )


class StudentClusterMembership(Base):
    """Assigns a student to an authorised cluster within their institution."""

    __tablename__ = "student_cluster_memberships"
    __table_args__ = (
        UniqueConstraint("student_profile_id", "cluster_id", name="uq_student_cluster"),
        Index("ix_student_cluster_cluster_id", "cluster_id"),
    )

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid_str)
    student_profile_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("student_profiles.id", ondelete="CASCADE"), nullable=False
    )
    cluster_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("clusters.id", ondelete="CASCADE"), nullable=False
    )
    assigned_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now
    )


class StudentDeviceRegistration(Base):
    """Controlled device pairing for passwordless student application sync/access."""

    __tablename__ = "student_device_registrations"
    __table_args__ = (
        Index("ix_student_devices_institution_cluster", "institution_id", "cluster_id"),
        Index("ix_student_devices_student_id", "student_profile_id"),
    )

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid_str)
    institution_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("institutions.id", ondelete="CASCADE"), nullable=False
    )
    cluster_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("clusters.id", ondelete="CASCADE"), nullable=False
    )
    student_profile_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("student_profiles.id", ondelete="CASCADE"), nullable=False
    )
    device_name: Mapped[str] = mapped_column(String(150), nullable=False)
    device_platform: Mapped[str] = mapped_column(String(32), nullable=False, default="android")
    device_token_hash: Mapped[str] = mapped_column(String(64), nullable=False, unique=True, index=True)
    status: Mapped[str] = mapped_column(
        String(32), nullable=False, default=DeviceStatus.ACTIVE.value, index=True
    )
    paired_by_user_id: Mapped[str | None] = mapped_column(
        String(36), ForeignKey("users.id", ondelete="SET NULL"), nullable=True
    )
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    last_seen_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now
    )


class PracticeAssignment(Base):
    """Institution- and cluster-scoped practice activity assigned to a student."""

    __tablename__ = "practice_assignments"
    __table_args__ = (
        Index("ix_practice_assignments_inst_student", "institution_id", "student_profile_id"),
        Index("ix_practice_assignments_inst_cluster", "institution_id", "cluster_id"),
        Index("ix_practice_assignments_status", "status"),
    )

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid_str)
    institution_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("institutions.id", ondelete="CASCADE"), nullable=False
    )
    cluster_id: Mapped[str | None] = mapped_column(
        String(36), ForeignKey("clusters.id", ondelete="SET NULL"), nullable=True
    )
    student_profile_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("student_profiles.id", ondelete="CASCADE"), nullable=False
    )
    assigned_by_user_id: Mapped[str | None] = mapped_column(
        String(36), ForeignKey("users.id", ondelete="SET NULL"), nullable=True
    )
    learning_grade: Mapped[str] = mapped_column(String(32), nullable=False)
    topic: Mapped[str] = mapped_column(String(150), nullable=False)
    activity_title: Mapped[str] = mapped_column(String(200), nullable=False)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(
        String(32),
        nullable=False,
        default=PracticeAssignmentStatus.ASSIGNED.value,
    )
    completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now, onupdate=utc_now
    )
