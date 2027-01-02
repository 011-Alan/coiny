from datetime import timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import Settings
from app.core.exceptions import AppError, AuthenticationError, NotFoundError
from app.core.security import ensure_utc, generate_secure_token, hash_secret_token, utc_now
from app.models.enums import DeviceStatus
from app.models.institution import Cluster
from app.models.student import (
    StudentClusterMembership,
    StudentDeviceRegistration,
    StudentProfile,
)
from app.services.audit import record_audit_event


def pair_student_device(
    db: Session,
    *,
    institution_id: str,
    cluster_id: str,
    student_profile_id: str,
    device_name: str,
    device_platform: str,
    paired_by_user_id: str,
    settings: Settings,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> tuple[StudentDeviceRegistration, str]:
    cluster = db.get(Cluster, cluster_id)
    if cluster is None or cluster.institution_id != institution_id:
        raise NotFoundError("Cluster not found in this institution.", code="cluster_not_found")

    student = db.get(StudentProfile, student_profile_id)
    if student is None or student.institution_id != institution_id:
        raise NotFoundError("Student not found in this institution.", code="student_not_found")

    membership = db.execute(
        select(StudentClusterMembership).where(
            StudentClusterMembership.student_profile_id == student_profile_id,
            StudentClusterMembership.cluster_id == cluster_id,
        )
    ).scalar_one_or_none()
    if membership is None:
        raise AppError(
            "Student is not assigned to the specified cluster.",
            code="student_not_in_cluster",
        )

    raw_device_token = generate_secure_token(48)
    now = utc_now()
    registration = StudentDeviceRegistration(
        institution_id=institution_id,
        cluster_id=cluster_id,
        student_profile_id=student_profile_id,
        device_name=device_name.strip(),
        device_platform=device_platform.strip().lower(),
        device_token_hash=hash_secret_token(raw_device_token),
        status=DeviceStatus.ACTIVE.value,
        paired_by_user_id=paired_by_user_id,
        expires_at=now + timedelta(days=settings.device_token_expire_days),
    )
    db.add(registration)
    db.flush()

    record_audit_event(
        db,
        event_type="student_device.paired",
        success=True,
        actor_user_id=paired_by_user_id,
        institution_id=institution_id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={
            "device_id": registration.id,
            "cluster_id": cluster_id,
            "student_profile_id": student_profile_id,
            "device_platform": registration.device_platform,
        },
    )
    db.commit()
    return registration, raw_device_token


def authenticate_student_device(db: Session, *, raw_device_token: str) -> StudentDeviceRegistration:
    token_hash = hash_secret_token(raw_device_token.strip())
    device = db.execute(
        select(StudentDeviceRegistration).where(
            StudentDeviceRegistration.device_token_hash == token_hash
        )
    ).scalar_one_or_none()

    if device is None or device.status != DeviceStatus.ACTIVE.value or device.revoked_at is not None:
        raise AuthenticationError("Invalid or revoked device credential.", code="invalid_device_token")

    now = utc_now()
    if ensure_utc(device.expires_at) <= now:
        raise AuthenticationError("Device pairing has expired.", code="device_token_expired")

    device.last_seen_at = now
    db.commit()
    return device


def revoke_student_device(
    db: Session,
    *,
    device: StudentDeviceRegistration,
    actor_user_id: str,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> StudentDeviceRegistration:
    device.status = DeviceStatus.REVOKED.value
    device.revoked_at = utc_now()
    record_audit_event(
        db,
        event_type="student_device.revoked",
        success=True,
        actor_user_id=actor_user_id,
        institution_id=device.institution_id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"device_id": device.id, "student_profile_id": device.student_profile_id},
    )
    db.commit()
    return device
