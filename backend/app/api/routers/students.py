from typing import Annotated

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import get_current_student_device
from app.core.database import get_db
from app.core.exceptions import AuthorizationError, NotFoundError
from app.models.student import (
    StudentClusterMembership,
    StudentDeviceRegistration,
    StudentProfile,
)
from app.schemas.rbac import StudentResponse, StudentSelfUpdateRequest

router = APIRouter(prefix="/students", tags=["students"])


def _build_student_response(db: Session, student: StudentProfile) -> StudentResponse:
    cluster_ids = db.execute(
        select(StudentClusterMembership.cluster_id).where(
            StudentClusterMembership.student_profile_id == student.id
        )
    ).scalars().all()
    return StudentResponse(
        id=student.id,
        institution_id=student.institution_id,
        display_name=student.display_name,
        learning_grade=student.learning_grade,
        accessibility_preferences=student.accessibility_preferences,
        progress_summary=student.progress_summary,
        status=student.status,
        cluster_ids=list(cluster_ids),
    )


@router.get("/me", response_model=StudentResponse)
def get_paired_student_me(
    db: Annotated[Session, Depends(get_db)],
    device: Annotated[StudentDeviceRegistration, Depends(get_current_student_device)],
) -> StudentResponse:
    student = db.get(StudentProfile, device.student_profile_id)
    if student is None:
        raise NotFoundError("Student profile not found.", code="student_not_found")
    return _build_student_response(db, student)


@router.get("/{student_id}", response_model=StudentResponse)
def get_own_student_profile(
    student_id: str,
    db: Annotated[Session, Depends(get_db)],
    device: Annotated[StudentDeviceRegistration, Depends(get_current_student_device)],
) -> StudentResponse:
    """Paired student devices may only access their own paired student profile."""
    if device.student_profile_id != student_id:
        raise AuthorizationError(
            "Students can only access their own profile.",
            code="student_self_access_only",
        )
    student = db.get(StudentProfile, student_id)
    if student is None:
        raise NotFoundError("Student profile not found.", code="student_not_found")
    return _build_student_response(db, student)


@router.patch("/{student_id}", response_model=StudentResponse)
def update_own_student_preferences_or_progress(
    student_id: str,
    payload: StudentSelfUpdateRequest,
    db: Annotated[Session, Depends(get_db)],
    device: Annotated[StudentDeviceRegistration, Depends(get_current_student_device)],
) -> StudentResponse:
    if device.student_profile_id != student_id:
        raise AuthorizationError(
            "Students can only update their own preferences and progress.",
            code="student_self_access_only",
        )
    student = db.get(StudentProfile, student_id)
    if student is None:
        raise NotFoundError("Student profile not found.", code="student_not_found")

    if payload.accessibility_preferences is not None:
        student.accessibility_preferences = payload.accessibility_preferences
    if payload.progress_summary is not None:
        student.progress_summary = payload.progress_summary
    db.commit()
    return _build_student_response(db, student)
