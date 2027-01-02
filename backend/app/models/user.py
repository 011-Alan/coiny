from datetime import datetime
import uuid

from sqlalchemy import Boolean, DateTime, ForeignKey, Index, String, Text, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base
from app.core.security import utc_now
from app.models.enums import UserStatus


def _uuid_str() -> str:
    return str(uuid.uuid4())


class User(Base):
    """Canonical Coiny user account shared across all authentication methods."""

    __tablename__ = "users"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid_str)
    full_name: Mapped[str] = mapped_column(String(200), nullable=False)
    primary_email: Mapped[str | None] = mapped_column(
        String(255), nullable=True, unique=True, index=True
    )
    email_verified: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    primary_phone: Mapped[str | None] = mapped_column(
        String(32), nullable=True, unique=True, index=True
    )
    phone_verified: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    password_hash: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(
        String(32), nullable=False, default=UserStatus.ACTIVE.value, index=True
    )
    last_login_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now, onupdate=utc_now
    )

    auth_identities: Mapped[list["UserAuthIdentity"]] = relationship(
        back_populates="user", cascade="all, delete-orphan"
    )
    teacher_profiles: Mapped[list["TeacherProfile"]] = relationship(
        back_populates="user", cascade="all, delete-orphan"
    )
    institution_admin_memberships: Mapped[list["InstitutionAdminMembership"]] = relationship(
        back_populates="user", cascade="all, delete-orphan"
    )
    platform_admin_role: Mapped["PlatformAdminRole | None"] = relationship(
        back_populates="user", uselist=False, cascade="all, delete-orphan"
    )


class UserAuthIdentity(Base):
    """Links an external or local authentication method to a canonical User."""

    __tablename__ = "user_auth_identities"
    __table_args__ = (
        UniqueConstraint(
            "provider_type",
            "provider_subject",
            name="uq_user_auth_identities_provider_subject",
        ),
        Index("ix_user_auth_identities_user_id", "user_id"),
    )

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid_str)
    user_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    provider_type: Mapped[str] = mapped_column(String(32), nullable=False)
    provider_subject: Mapped[str] = mapped_column(String(255), nullable=False)
    identifier: Mapped[str | None] = mapped_column(String(255), nullable=True)
    is_verified: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    linked_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now
    )

    user: Mapped["User"] = relationship(back_populates="auth_identities")


class TeacherProfile(Base):
    """Educational teacher profile scoped to a single institution."""

    __tablename__ = "teacher_profiles"
    __table_args__ = (
        UniqueConstraint("user_id", "institution_id", name="uq_teacher_user_institution"),
        Index("ix_teacher_profiles_institution_id", "institution_id"),
    )

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid_str)
    user_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    institution_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("institutions.id", ondelete="CASCADE"), nullable=False
    )
    display_name: Mapped[str] = mapped_column(String(200), nullable=False)
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now, onupdate=utc_now
    )

    user: Mapped["User"] = relationship(back_populates="teacher_profiles")


class InstitutionAdminMembership(Base):
    """Scoped Institution Administrator membership for a specific institution."""

    __tablename__ = "institution_admin_memberships"
    __table_args__ = (
        UniqueConstraint("user_id", "institution_id", name="uq_inst_admin_user_institution"),
        Index("ix_institution_admin_memberships_institution_id", "institution_id"),
    )

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid_str)
    user_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    institution_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("institutions.id", ondelete="CASCADE"), nullable=False
    )
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now
    )

    user: Mapped["User"] = relationship(back_populates="institution_admin_memberships")


class PlatformAdminRole(Base):
    """Privileged platform-level administrator role (no routine access to student data)."""

    __tablename__ = "platform_admin_roles"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid_str)
    user_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, unique=True
    )
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    granted_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False, default=utc_now
    )
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)

    user: Mapped["User"] = relationship(back_populates="platform_admin_role")
