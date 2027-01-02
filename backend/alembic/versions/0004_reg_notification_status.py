"""Add notification_status and notified_at to institution_registration_requests.

Revision ID: 0004_reg_notification_status
Revises: 0003_inst_reg_and_practice
Create Date: 2027-01-02 14:05:00
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "0004_reg_notification_status"
down_revision: Union[str, None] = "0003_inst_reg_and_practice"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "institution_registration_requests",
        sa.Column("notification_status", sa.String(length=32), nullable=True),
    )
    op.add_column(
        "institution_registration_requests",
        sa.Column("notified_at", sa.DateTime(timezone=True), nullable=True),
    )


def downgrade() -> None:
    op.drop_column("institution_registration_requests", "notified_at")
    op.drop_column("institution_registration_requests", "notification_status")
