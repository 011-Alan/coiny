"""Add optional contact_phone and address columns to institutions.

Revision ID: 0002_institution_contact_fields
Revises: 0001_initial_auth_foundation
Create Date: 2027-01-01 17:00:00
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "0002_institution_contact_fields"
down_revision: Union[str, None] = "0001_initial_auth_foundation"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "institutions",
        sa.Column("contact_phone", sa.String(length=32), nullable=True),
    )
    op.add_column(
        "institutions",
        sa.Column("address", sa.Text(), nullable=True),
    )


def downgrade() -> None:
    op.drop_column("institutions", "address")
    op.drop_column("institutions", "contact_phone")
