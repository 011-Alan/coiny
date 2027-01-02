"""Add institution_registration_requests and practice_assignments tables.

Revision ID: 0003_inst_reg_and_practice
Revises: 0002_institution_contact_fields
Create Date: 2027-01-02 13:25:00
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "0003_inst_reg_and_practice"
down_revision: Union[str, None] = "0002_institution_contact_fields"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "institution_registration_requests",
        sa.Column("id", sa.String(length=36), primary_key=True),
        sa.Column("institution_name", sa.String(length=200), nullable=False),
        sa.Column("institution_code", sa.String(length=64), nullable=True),
        sa.Column("address", sa.Text(), nullable=True),
        sa.Column("contact_email", sa.String(length=255), nullable=False),
        sa.Column("contact_phone", sa.String(length=32), nullable=True),
        sa.Column("admin_name", sa.String(length=200), nullable=False),
        sa.Column("admin_email", sa.String(length=255), nullable=False),
        sa.Column("status", sa.String(length=32), nullable=False, server_default="pending"),
        sa.Column("rejection_reason", sa.Text(), nullable=True),
        sa.Column(
            "reviewed_by_user_id",
            sa.String(length=36),
            sa.ForeignKey("users.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("reviewed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_institution_id",
            sa.String(length=36),
            sa.ForeignKey("institutions.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column(
            "created_invitation_id",
            sa.String(length=36),
            sa.ForeignKey("invitations.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index(
        "ix_inst_reg_requests_status",
        "institution_registration_requests",
        ["status"],
    )
    op.create_index(
        "ix_inst_reg_requests_admin_email",
        "institution_registration_requests",
        ["admin_email"],
    )

    op.create_table(
        "practice_assignments",
        sa.Column("id", sa.String(length=36), primary_key=True),
        sa.Column(
            "institution_id",
            sa.String(length=36),
            sa.ForeignKey("institutions.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "cluster_id",
            sa.String(length=36),
            sa.ForeignKey("clusters.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column(
            "student_profile_id",
            sa.String(length=36),
            sa.ForeignKey("student_profiles.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "assigned_by_user_id",
            sa.String(length=36),
            sa.ForeignKey("users.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("learning_grade", sa.String(length=32), nullable=False),
        sa.Column("topic", sa.String(length=150), nullable=False),
        sa.Column("activity_title", sa.String(length=200), nullable=False),
        sa.Column("notes", sa.Text(), nullable=True),
        sa.Column("status", sa.String(length=32), nullable=False, server_default="assigned"),
        sa.Column("completed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index(
        "ix_practice_assignments_inst_student",
        "practice_assignments",
        ["institution_id", "student_profile_id"],
    )
    op.create_index(
        "ix_practice_assignments_inst_cluster",
        "practice_assignments",
        ["institution_id", "cluster_id"],
    )
    op.create_index(
        "ix_practice_assignments_status",
        "practice_assignments",
        ["status"],
    )


def downgrade() -> None:
    op.drop_index("ix_practice_assignments_status", table_name="practice_assignments")
    op.drop_index("ix_practice_assignments_inst_cluster", table_name="practice_assignments")
    op.drop_index("ix_practice_assignments_inst_student", table_name="practice_assignments")
    op.drop_table("practice_assignments")

    op.drop_index("ix_inst_reg_requests_admin_email", table_name="institution_registration_requests")
    op.drop_index("ix_inst_reg_requests_status", table_name="institution_registration_requests")
    op.drop_table("institution_registration_requests")
