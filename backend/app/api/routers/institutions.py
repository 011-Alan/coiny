from typing import Annotated

from fastapi import APIRouter, Depends, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import (
    RequestContext,
    get_current_user,
    get_email_provider,
    get_request_context,
    get_sms_provider,
    get_teacher_profile_for_institution,
    is_institution_admin,
    require_cluster_access,
    require_institution_admin,
    require_student_access,
    require_verified_institution,
)
from app.core.config import Settings, get_settings
from app.core.database import get_db
from app.core.exceptions import AppError, AuthorizationError, ConflictError, NotFoundError
from app.core.security import utc_now
from app.models.enums import DeviceStatus, PracticeAssignmentStatus, StudentStatus
from app.models.institution import Cluster, Institution
from app.models.student import (
    PracticeAssignment,
    StudentClusterMembership,
    StudentDeviceRegistration,
    StudentProfile,
    TeacherClusterMembership,
)
from app.models.user import TeacherProfile, User
from app.providers.email import EmailProvider
from app.providers.sms import SmsProvider
from app.schemas.auth import MessageResponse
from app.schemas.invitation import InvitationResponse
from app.schemas.rbac import (
    AssignStudentClusterRequest,
    AssignTeacherClusterRequest,
    ClusterCreateRequest,
    ClusterResponse,
    ClusterUpdateRequest,
    DevicePairRequest,
    DevicePairResponse,
    DeviceSummaryResponse,
    InstitutionResponse,
    PracticeAssignmentCreateRequest,
    PracticeAssignmentResponse,
    PracticeAssignmentUpdateRequest,
    StudentCreateRequest,
    StudentResponse,
    StudentStatusUpdateRequest,
    StudentUpdateRequest,
    TeacherStatusUpdateRequest,
    TeacherSummaryResponse,
    TransferStudentClusterRequest,
)
from app.services.audit import record_audit_event
from app.services.device import pair_student_device, revoke_student_device
from app.services.invitation import (
    list_institution_invitations,
    resend_invitation,
    revoke_invitation,
)
from app.services.session import revoke_all_user_sessions

router = APIRouter(prefix="/institutions/{institution_id}", tags=["institutions"])


def _student_to_response(db: Session, student: StudentProfile) -> StudentResponse:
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


@router.get("", response_model=InstitutionResponse)
def get_institution(
    institution_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
) -> InstitutionResponse:
    """Return institution metadata for authorised Institution Admins or Teachers."""
    if not is_institution_admin(db, current_user.id, institution_id):
        teacher = get_teacher_profile_for_institution(db, current_user.id, institution_id)
        if teacher is None:
            raise AuthorizationError(
                "You do not have permission to access this institution.",
                code="institution_access_denied",
            )
    institution = require_verified_institution(db, institution_id)
    return InstitutionResponse(
        id=institution.id,
        name=institution.name,
        code=institution.code,
        status=institution.status,
        contact_email=institution.contact_email,
        contact_phone=institution.contact_phone,
        address=institution.address,
        verified_at=institution.verified_at,
        created_at=institution.created_at,
    )


@router.get("/teachers", response_model=list[TeacherSummaryResponse])
def list_teachers(
    institution_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
) -> list[TeacherSummaryResponse]:
    """List teachers belonging to this institution (Institution Admin only)."""
    require_institution_admin(db, current_user, institution_id)
    profiles = db.execute(
        select(TeacherProfile)
        .where(TeacherProfile.institution_id == institution_id)
        .order_by(TeacherProfile.display_name)
    ).scalars().all()
    results: list[TeacherSummaryResponse] = []
    for tp in profiles:
        user = db.get(User, tp.user_id)
        cluster_ids = db.execute(
            select(TeacherClusterMembership.cluster_id).where(
                TeacherClusterMembership.teacher_profile_id == tp.id
            )
        ).scalars().all()
        results.append(
            TeacherSummaryResponse(
                teacher_profile_id=tp.id,
                user_id=tp.user_id,
                institution_id=tp.institution_id,
                display_name=tp.display_name,
                primary_email=user.primary_email if user else None,
                primary_phone=user.primary_phone if user else None,
                is_active=tp.is_active,
                cluster_ids=list(cluster_ids),
            )
        )
    return results


@router.get("/students", response_model=list[StudentResponse])
def list_institution_students(
    institution_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
) -> list[StudentResponse]:
    """Institution Admins see all institution students; Teachers see only students in their assigned clusters."""
    if is_institution_admin(db, current_user.id, institution_id):
        require_verified_institution(db, institution_id)
        students = db.execute(
            select(StudentProfile)
            .where(StudentProfile.institution_id == institution_id)
            .order_by(StudentProfile.display_name)
        ).scalars().all()
        return [_student_to_response(db, s) for s in students]

    teacher = get_teacher_profile_for_institution(db, current_user.id, institution_id)
    if teacher is None:
        raise AuthorizationError(
            "You do not have permission to view students in this institution.",
            code="institution_access_denied",
        )
    require_verified_institution(db, institution_id)
    cluster_ids = db.execute(
        select(TeacherClusterMembership.cluster_id).where(
            TeacherClusterMembership.teacher_profile_id == teacher.id
        )
    ).scalars().all()
    if not cluster_ids:
        return []
    student_ids = db.execute(
        select(StudentClusterMembership.student_profile_id).where(
            StudentClusterMembership.cluster_id.in_(cluster_ids)
        )
    ).scalars().all()
    if not student_ids:
        return []
    students = db.execute(
        select(StudentProfile)
        .where(
            StudentProfile.id.in_(set(student_ids)),
            StudentProfile.institution_id == institution_id,
        )
        .order_by(StudentProfile.display_name)
    ).scalars().all()
    return [_student_to_response(db, s) for s in students]


@router.get("/devices", response_model=list[DeviceSummaryResponse])
def list_institution_devices(
    institution_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
) -> list[DeviceSummaryResponse]:
    """List paired student devices for this institution (Institution Admin only)."""
    require_institution_admin(db, current_user, institution_id)
    devices = db.execute(
        select(StudentDeviceRegistration)
        .where(StudentDeviceRegistration.institution_id == institution_id)
        .order_by(StudentDeviceRegistration.created_at.desc())
    ).scalars().all()
    return [
        DeviceSummaryResponse(
            device_id=d.id,
            institution_id=d.institution_id,
            cluster_id=d.cluster_id,
            student_profile_id=d.student_profile_id,
            device_name=d.device_name,
            device_platform=d.device_platform,
            status=d.status,
            expires_at=d.expires_at,
            last_seen_at=d.last_seen_at,
            revoked_at=d.revoked_at,
            created_at=d.created_at,
        )
        for d in devices
    ]


@router.get("/clusters", response_model=list[ClusterResponse])
def list_clusters(
    institution_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
) -> list[ClusterResponse]:
    """Institution Admins see all clusters in their institution; Teachers see only assigned clusters."""
    if is_institution_admin(db, current_user.id, institution_id):
        require_verified_institution(db, institution_id)
        clusters = db.execute(
            select(Cluster).where(Cluster.institution_id == institution_id).order_by(Cluster.name)
        ).scalars().all()
    else:
        teacher = get_teacher_profile_for_institution(db, current_user.id, institution_id)
        if teacher is None:
            raise AuthorizationError(
                "You do not have permission to access clusters in this institution.",
                code="institution_access_denied",
            )
        require_verified_institution(db, institution_id)
        cluster_ids = db.execute(
            select(TeacherClusterMembership.cluster_id).where(
                TeacherClusterMembership.teacher_profile_id == teacher.id
            )
        ).scalars().all()
        if not cluster_ids:
            clusters = []
        else:
            clusters = db.execute(
                select(Cluster)
                .where(Cluster.id.in_(cluster_ids), Cluster.institution_id == institution_id)
                .order_by(Cluster.name)
            ).scalars().all()

    return [
        ClusterResponse(
            id=c.id,
            institution_id=c.institution_id,
            name=c.name,
            description=c.description,
            is_active=c.is_active,
            created_at=c.created_at,
        )
        for c in clusters
    ]


@router.post("/clusters", response_model=ClusterResponse, status_code=status.HTTP_201_CREATED)
def create_cluster(
    institution_id: str,
    payload: ClusterCreateRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> ClusterResponse:
    require_institution_admin(db, current_user, institution_id)
    if db.get(Institution, institution_id) is None:
        raise NotFoundError("Institution not found.", code="institution_not_found")

    existing = db.execute(
        select(Cluster).where(
            Cluster.institution_id == institution_id,
            Cluster.name == payload.name.strip(),
        )
    ).scalar_one_or_none()
    if existing is not None:
        raise ConflictError("A cluster with this name already exists in this institution.", code="cluster_exists")

    cluster = Cluster(
        institution_id=institution_id,
        name=payload.name.strip(),
        description=payload.description,
    )
    db.add(cluster)
    db.flush()

    record_audit_event(
        db,
        event_type="cluster.created",
        success=True,
        actor_user_id=current_user.id,
        institution_id=institution_id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={"cluster_id": cluster.id},
    )
    db.commit()
    return ClusterResponse(
        id=cluster.id,
        institution_id=cluster.institution_id,
        name=cluster.name,
        description=cluster.description,
        is_active=cluster.is_active,
        created_at=cluster.created_at,
    )


@router.patch("/clusters/{cluster_id}", response_model=ClusterResponse)
def update_cluster(
    institution_id: str,
    cluster_id: str,
    payload: ClusterUpdateRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> ClusterResponse:
    require_institution_admin(db, current_user, institution_id)
    cluster = db.get(Cluster, cluster_id)
    if cluster is None or cluster.institution_id != institution_id:
        raise NotFoundError("Cluster not found in this institution.", code="cluster_not_found")

    fields_set = payload.model_fields_set
    if "name" in fields_set and payload.name is not None:
        cleaned_name = payload.name.strip()
        conflict = db.execute(
            select(Cluster).where(
                Cluster.institution_id == institution_id,
                Cluster.name == cleaned_name,
                Cluster.id != cluster.id,
            )
        ).scalar_one_or_none()
        if conflict is not None:
            raise ConflictError(
                "Another cluster with this name already exists in this institution.",
                code="cluster_exists",
            )
        cluster.name = cleaned_name
    if "description" in fields_set:
        cluster.description = (
            payload.description.strip() if payload.description and payload.description.strip() else None
        )
    if "is_active" in fields_set and payload.is_active is not None:
        cluster.is_active = payload.is_active

    record_audit_event(
        db,
        event_type="cluster.updated",
        success=True,
        actor_user_id=current_user.id,
        institution_id=institution_id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={
            "cluster_id": cluster.id,
            "is_active": cluster.is_active,
            "updated_fields": sorted(fields_set),
        },
    )
    db.commit()
    return ClusterResponse(
        id=cluster.id,
        institution_id=cluster.institution_id,
        name=cluster.name,
        description=cluster.description,
        is_active=cluster.is_active,
        created_at=cluster.created_at,
    )


@router.delete("/clusters/{cluster_id}/teachers/{teacher_profile_id}", response_model=MessageResponse)
def remove_teacher_from_cluster(
    institution_id: str,
    cluster_id: str,
    teacher_profile_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    require_institution_admin(db, current_user, institution_id)
    teacher = db.get(TeacherProfile, teacher_profile_id)
    if teacher is None or teacher.institution_id != institution_id:
        raise NotFoundError("Teacher profile not found in this institution.", code="teacher_not_found")

    cluster = db.get(Cluster, cluster_id)
    if cluster is None or cluster.institution_id != institution_id:
        raise NotFoundError("Cluster not found in this institution.", code="cluster_not_found")

    membership = db.execute(
        select(TeacherClusterMembership).where(
            TeacherClusterMembership.teacher_profile_id == teacher.id,
            TeacherClusterMembership.cluster_id == cluster.id,
        )
    ).scalar_one_or_none()
    if membership is None:
        raise NotFoundError("Teacher is not assigned to this cluster.", code="cluster_membership_not_found")

    db.delete(membership)
    record_audit_event(
        db,
        event_type="role.cluster_unassigned",
        success=True,
        actor_user_id=current_user.id,
        target_user_id=teacher.user_id,
        institution_id=institution_id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={"teacher_profile_id": teacher.id, "cluster_id": cluster.id},
    )
    db.commit()
    return MessageResponse(message="Teacher removed from cluster.")


@router.get("/clusters/{cluster_id}/students", response_model=list[StudentResponse])
def list_cluster_students(
    institution_id: str,
    cluster_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
) -> list[StudentResponse]:
    require_cluster_access(db, current_user, institution_id, cluster_id, require_manage=False)
    student_ids = db.execute(
        select(StudentClusterMembership.student_profile_id).where(
            StudentClusterMembership.cluster_id == cluster_id
        )
    ).scalars().all()
    if not student_ids:
        return []
    students = db.execute(
        select(StudentProfile)
        .where(
            StudentProfile.id.in_(student_ids),
            StudentProfile.institution_id == institution_id,
        )
        .order_by(StudentProfile.display_name)
    ).scalars().all()
    return [_student_to_response(db, s) for s in students]


@router.post("/students", response_model=StudentResponse, status_code=status.HTTP_201_CREATED)
def create_student(
    institution_id: str,
    payload: StudentCreateRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> StudentResponse:
    require_cluster_access(db, current_user, institution_id, payload.cluster_id, require_manage=True)

    student = StudentProfile(
        institution_id=institution_id,
        display_name=payload.display_name.strip(),
        learning_grade=payload.learning_grade,
        accessibility_preferences=payload.accessibility_preferences,
        progress_summary={},
    )
    db.add(student)
    db.flush()

    db.add(
        StudentClusterMembership(
            student_profile_id=student.id,
            cluster_id=payload.cluster_id,
        )
    )
    record_audit_event(
        db,
        event_type="student.created",
        success=True,
        actor_user_id=current_user.id,
        institution_id=institution_id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={"student_id": student.id, "cluster_id": payload.cluster_id},
    )
    db.commit()
    return _student_to_response(db, student)


@router.get("/students/{student_id}", response_model=StudentResponse)
def get_student(
    institution_id: str,
    student_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
) -> StudentResponse:
    student = require_student_access(
        db, current_user, institution_id, student_id, require_manage=False
    )
    return _student_to_response(db, student)


@router.patch("/students/{student_id}", response_model=StudentResponse)
def update_student(
    institution_id: str,
    student_id: str,
    payload: StudentUpdateRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
) -> StudentResponse:
    student = require_student_access(
        db, current_user, institution_id, student_id, require_manage=True
    )
    if payload.display_name is not None:
        student.display_name = payload.display_name.strip()
    if payload.learning_grade is not None:
        student.learning_grade = payload.learning_grade
    if payload.accessibility_preferences is not None:
        student.accessibility_preferences = payload.accessibility_preferences
    db.commit()
    return _student_to_response(db, student)


@router.post("/assign-teacher-cluster", response_model=MessageResponse)
def assign_teacher_to_cluster(
    institution_id: str,
    payload: AssignTeacherClusterRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    require_institution_admin(db, current_user, institution_id)

    teacher = db.get(TeacherProfile, payload.teacher_profile_id)
    if teacher is None or teacher.institution_id != institution_id:
        raise NotFoundError("Teacher profile not found in this institution.", code="teacher_not_found")

    cluster = db.get(Cluster, payload.cluster_id)
    if cluster is None or cluster.institution_id != institution_id:
        raise NotFoundError("Cluster not found in this institution.", code="cluster_not_found")

    existing = db.execute(
        select(TeacherClusterMembership).where(
            TeacherClusterMembership.teacher_profile_id == teacher.id,
            TeacherClusterMembership.cluster_id == cluster.id,
        )
    ).scalar_one_or_none()
    if existing is None:
        db.add(
            TeacherClusterMembership(
                teacher_profile_id=teacher.id,
                cluster_id=cluster.id,
                can_manage_students=payload.can_manage_students,
            )
        )
    else:
        existing.can_manage_students = payload.can_manage_students

    record_audit_event(
        db,
        event_type="role.cluster_assigned",
        success=True,
        actor_user_id=current_user.id,
        target_user_id=teacher.user_id,
        institution_id=institution_id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={
            "teacher_profile_id": teacher.id,
            "cluster_id": cluster.id,
            "can_manage_students": payload.can_manage_students,
        },
    )
    db.commit()
    return MessageResponse(message="Teacher assigned to cluster.")


@router.post("/assign-student-cluster", response_model=MessageResponse)
def assign_student_to_cluster(
    institution_id: str,
    payload: AssignStudentClusterRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
) -> MessageResponse:
    require_institution_admin(db, current_user, institution_id)

    student = db.get(StudentProfile, payload.student_profile_id)
    if student is None or student.institution_id != institution_id:
        raise NotFoundError("Student not found in this institution.", code="student_not_found")

    cluster = db.get(Cluster, payload.cluster_id)
    if cluster is None or cluster.institution_id != institution_id:
        raise NotFoundError("Cluster not found in this institution.", code="cluster_not_found")

    existing = db.execute(
        select(StudentClusterMembership).where(
            StudentClusterMembership.student_profile_id == student.id,
            StudentClusterMembership.cluster_id == cluster.id,
        )
    ).scalar_one_or_none()
    if existing is None:
        db.add(
            StudentClusterMembership(
                student_profile_id=student.id,
                cluster_id=cluster.id,
            )
        )
        db.commit()
    return MessageResponse(message="Student assigned to cluster.")


@router.post("/students/{student_id}/transfer-cluster", response_model=StudentResponse)
def transfer_student_cluster(
    institution_id: str,
    student_id: str,
    payload: TransferStudentClusterRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> StudentResponse:
    """Transfer a student between clusters within the same institution without deleting learning progress."""
    require_institution_admin(db, current_user, institution_id)

    student = db.get(StudentProfile, student_id)
    if student is None or student.institution_id != institution_id:
        raise NotFoundError("Student not found in this institution.", code="student_not_found")

    target_cluster = db.get(Cluster, payload.to_cluster_id)
    if target_cluster is None or target_cluster.institution_id != institution_id:
        raise NotFoundError("Target cluster not found in this institution.", code="cluster_not_found")
    if not target_cluster.is_active:
        raise AppError(
            "Cannot transfer a student to an inactive cluster.",
            code="cluster_inactive",
        )

    existing_memberships = db.execute(
        select(StudentClusterMembership).where(
            StudentClusterMembership.student_profile_id == student.id
        )
    ).scalars().all()

    removed_cluster_ids: list[str] = []
    if payload.from_cluster_id:
        for membership in existing_memberships:
            if membership.cluster_id == payload.from_cluster_id and membership.cluster_id != target_cluster.id:
                removed_cluster_ids.append(membership.cluster_id)
                db.delete(membership)
    else:
        for membership in existing_memberships:
            if membership.cluster_id != target_cluster.id:
                removed_cluster_ids.append(membership.cluster_id)
                db.delete(membership)

    already_in_target = any(m.cluster_id == target_cluster.id for m in existing_memberships)
    if not already_in_target:
        db.add(
            StudentClusterMembership(
                student_profile_id=student.id,
                cluster_id=target_cluster.id,
            )
        )

    # Keep active paired devices aligned with the student's new cluster
    active_devices = db.execute(
        select(StudentDeviceRegistration).where(
            StudentDeviceRegistration.student_profile_id == student.id,
            StudentDeviceRegistration.status == DeviceStatus.ACTIVE.value,
        )
    ).scalars().all()
    for dev in active_devices:
        if not payload.from_cluster_id or dev.cluster_id == payload.from_cluster_id:
            dev.cluster_id = target_cluster.id

    record_audit_event(
        db,
        event_type="student.cluster_transferred",
        success=True,
        actor_user_id=current_user.id,
        institution_id=institution_id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={
            "student_id": student.id,
            "from_cluster_ids": removed_cluster_ids,
            "to_cluster_id": target_cluster.id,
        },
    )
    db.commit()
    return _student_to_response(db, student)


@router.post("/devices/pair", response_model=DevicePairResponse, status_code=status.HTTP_201_CREATED)
def pair_device(
    institution_id: str,
    payload: DevicePairRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    settings: Annotated[Settings, Depends(get_settings)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> DevicePairResponse:
    require_cluster_access(db, current_user, institution_id, payload.cluster_id, require_manage=True)

    registration, raw_token = pair_student_device(
        db,
        institution_id=institution_id,
        cluster_id=payload.cluster_id,
        student_profile_id=payload.student_profile_id,
        device_name=payload.device_name,
        device_platform=payload.device_platform,
        paired_by_user_id=current_user.id,
        settings=settings,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return DevicePairResponse(
        device_id=registration.id,
        institution_id=registration.institution_id,
        cluster_id=registration.cluster_id,
        student_profile_id=registration.student_profile_id,
        device_name=registration.device_name,
        device_platform=registration.device_platform,
        device_token=raw_token,
        expires_at=registration.expires_at,
    )


@router.post("/devices/{device_id}/revoke", response_model=MessageResponse)
def revoke_device(
    institution_id: str,
    device_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    device = db.get(StudentDeviceRegistration, device_id)
    if device is None or device.institution_id != institution_id:
        raise NotFoundError("Device registration not found.", code="device_not_found")

    require_cluster_access(db, current_user, institution_id, device.cluster_id, require_manage=True)
    revoke_student_device(
        db,
        device=device,
        actor_user_id=current_user.id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(message="Student device pairing revoked.")


@router.get("/invitations", response_model=list[InvitationResponse])
def get_institution_invitations(
    institution_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
) -> list[InvitationResponse]:
    require_institution_admin(db, current_user, institution_id)
    invitations = list_institution_invitations(db, institution_id=institution_id)
    return [
        InvitationResponse(
            id=inv.id,
            institution_id=inv.institution_id,
            invited_role=inv.invited_role,
            target_name=inv.target_name,
            target_email=inv.target_email,
            target_phone=inv.target_phone,
            assigned_cluster_ids=list(inv.assigned_cluster_ids),
            can_manage_students=inv.can_manage_students,
            status=inv.status,
            expires_at=inv.expires_at,
            created_at=inv.created_at,
        )
        for inv in invitations
    ]


@router.post("/invitations/{invitation_id}/resend", response_model=InvitationResponse)
def resend_institution_invitation(
    institution_id: str,
    invitation_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    settings: Annotated[Settings, Depends(get_settings)],
    email_provider: Annotated[EmailProvider, Depends(get_email_provider)],
    sms_provider: Annotated[SmsProvider, Depends(get_sms_provider)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> InvitationResponse:
    require_institution_admin(db, current_user, institution_id)
    inv, _ = resend_invitation(
        db,
        institution_id=institution_id,
        invitation_id=invitation_id,
        actor_user_id=current_user.id,
        settings=settings,
        email_provider=email_provider,
        sms_provider=sms_provider,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return InvitationResponse(
        id=inv.id,
        institution_id=inv.institution_id,
        invited_role=inv.invited_role,
        target_name=inv.target_name,
        target_email=inv.target_email,
        target_phone=inv.target_phone,
        assigned_cluster_ids=list(inv.assigned_cluster_ids),
        can_manage_students=inv.can_manage_students,
        status=inv.status,
        expires_at=inv.expires_at,
        created_at=inv.created_at,
        delivery_status=getattr(inv, "_delivery_status", None),
        delivery_detail=getattr(inv, "_delivery_detail", None),
    )


@router.post("/invitations/{invitation_id}/revoke", response_model=MessageResponse)
def revoke_institution_invitation(
    institution_id: str,
    invitation_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    require_institution_admin(db, current_user, institution_id)
    revoke_invitation(
        db,
        institution_id=institution_id,
        invitation_id=invitation_id,
        actor_user_id=current_user.id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
    )
    return MessageResponse(message="Invitation revoked.")


@router.patch("/teachers/{teacher_profile_id}/status", response_model=MessageResponse)
def update_teacher_status(
    institution_id: str,
    teacher_profile_id: str,
    payload: TeacherStatusUpdateRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> MessageResponse:
    require_institution_admin(db, current_user, institution_id)
    teacher = db.get(TeacherProfile, teacher_profile_id)
    if teacher is None or teacher.institution_id != institution_id:
        raise NotFoundError("Teacher profile not found in this institution.", code="teacher_not_found")

    teacher.is_active = payload.is_active
    if not payload.is_active:
        revoke_all_user_sessions(
            db,
            user_id=teacher.user_id,
            reason="teacher_deactivated",
            actor_user_id=current_user.id,
            ip_address=ctx.ip_address,
            user_agent=ctx.user_agent,
        )

    record_audit_event(
        db,
        event_type="teacher.status_updated",
        success=True,
        actor_user_id=current_user.id,
        target_user_id=teacher.user_id,
        institution_id=institution_id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={"teacher_profile_id": teacher.id, "is_active": payload.is_active},
    )
    db.commit()
    return MessageResponse(
        message="Teacher activated." if payload.is_active else "Teacher deactivated."
    )


@router.patch("/students/{student_id}/status", response_model=StudentResponse)
def update_student_status(
    institution_id: str,
    student_id: str,
    payload: StudentStatusUpdateRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> StudentResponse:
    require_institution_admin(db, current_user, institution_id)
    student = db.get(StudentProfile, student_id)
    if student is None or student.institution_id != institution_id:
        raise NotFoundError("Student not found in this institution.", code="student_not_found")

    student.status = payload.status
    if payload.status == StudentStatus.INACTIVE.value:
        active_devices = db.execute(
            select(StudentDeviceRegistration).where(
                StudentDeviceRegistration.student_profile_id == student.id,
                StudentDeviceRegistration.status == DeviceStatus.ACTIVE.value,
            )
        ).scalars().all()
        now = utc_now()
        for dev in active_devices:
            dev.status = DeviceStatus.REVOKED.value
            dev.revoked_at = now

    record_audit_event(
        db,
        event_type="student.status_updated",
        success=True,
        actor_user_id=current_user.id,
        institution_id=institution_id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={"student_id": student.id, "status": payload.status},
    )
    db.commit()
    return _student_to_response(db, student)


def _practice_to_response(item: PracticeAssignment) -> PracticeAssignmentResponse:
    return PracticeAssignmentResponse(
        id=item.id,
        institution_id=item.institution_id,
        cluster_id=item.cluster_id,
        student_profile_id=item.student_profile_id,
        assigned_by_user_id=item.assigned_by_user_id,
        learning_grade=item.learning_grade,
        topic=item.topic,
        activity_title=item.activity_title,
        notes=item.notes,
        status=item.status,
        completed_at=item.completed_at,
        created_at=item.created_at,
    )


@router.get("/practice-assignments", response_model=list[PracticeAssignmentResponse])
def list_practice_assignments(
    institution_id: str,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    student_id: str | None = None,
) -> list[PracticeAssignmentResponse]:
    """Institution Admins see all practice assignments in their institution; Teachers see only
    assignments for students belonging to their assigned clusters."""
    if is_institution_admin(db, current_user.id, institution_id):
        require_verified_institution(db, institution_id)
        query = select(PracticeAssignment).where(
            PracticeAssignment.institution_id == institution_id
        )
        if student_id:
            query = query.where(PracticeAssignment.student_profile_id == student_id)
        rows = db.execute(query.order_by(PracticeAssignment.created_at.desc())).scalars().all()
        return [_practice_to_response(r) for r in rows]

    teacher = get_teacher_profile_for_institution(db, current_user.id, institution_id)
    if teacher is None:
        raise AuthorizationError(
            "You do not have permission to view practice assignments in this institution.",
            code="institution_access_denied",
        )
    require_verified_institution(db, institution_id)
    cluster_ids = db.execute(
        select(TeacherClusterMembership.cluster_id).where(
            TeacherClusterMembership.teacher_profile_id == teacher.id
        )
    ).scalars().all()
    if not cluster_ids:
        return []
    allowed_student_ids = set(
        db.execute(
            select(StudentClusterMembership.student_profile_id).where(
                StudentClusterMembership.cluster_id.in_(cluster_ids)
            )
        ).scalars().all()
    )
    if not allowed_student_ids:
        return []
    if student_id:
        if student_id not in allowed_student_ids:
            raise AuthorizationError(
                "You do not have permission to access this student's practice assignments.",
                code="student_access_denied",
            )
        target_ids = {student_id}
    else:
        target_ids = allowed_student_ids

    rows = db.execute(
        select(PracticeAssignment)
        .where(
            PracticeAssignment.institution_id == institution_id,
            PracticeAssignment.student_profile_id.in_(target_ids),
        )
        .order_by(PracticeAssignment.created_at.desc())
    ).scalars().all()
    return [_practice_to_response(r) for r in rows]


@router.post(
    "/practice-assignments",
    response_model=PracticeAssignmentResponse,
    status_code=status.HTTP_201_CREATED,
)
def create_practice_assignment(
    institution_id: str,
    payload: PracticeAssignmentCreateRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> PracticeAssignmentResponse:
    """Assign a practice activity to an authorised student within the verified institution."""
    student = require_student_access(
        db,
        current_user,
        institution_id,
        payload.student_profile_id,
        require_manage=False,
    )

    resolved_cluster_id: str | None = payload.cluster_id
    if resolved_cluster_id is not None:
        cluster = db.get(Cluster, resolved_cluster_id)
        if cluster is None or cluster.institution_id != institution_id:
            raise NotFoundError("Cluster not found in this institution.", code="cluster_not_found")
    else:
        resolved_cluster_id = db.execute(
            select(StudentClusterMembership.cluster_id).where(
                StudentClusterMembership.student_profile_id == student.id
            )
        ).scalars().first()

    assignment = PracticeAssignment(
        institution_id=institution_id,
        cluster_id=resolved_cluster_id,
        student_profile_id=student.id,
        assigned_by_user_id=current_user.id,
        learning_grade=payload.learning_grade.strip(),
        topic=payload.topic.strip(),
        activity_title=payload.activity_title.strip(),
        notes=(payload.notes.strip() if payload.notes and payload.notes.strip() else None),
        status=PracticeAssignmentStatus.ASSIGNED.value,
    )
    db.add(assignment)
    db.flush()

    record_audit_event(
        db,
        event_type="practice_assignment.created",
        success=True,
        actor_user_id=current_user.id,
        institution_id=institution_id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={
            "assignment_id": assignment.id,
            "student_profile_id": student.id,
            "topic": assignment.topic,
        },
    )
    db.commit()
    return _practice_to_response(assignment)


@router.patch(
    "/practice-assignments/{assignment_id}",
    response_model=PracticeAssignmentResponse,
)
def update_practice_assignment(
    institution_id: str,
    assignment_id: str,
    payload: PracticeAssignmentUpdateRequest,
    db: Annotated[Session, Depends(get_db)],
    current_user: Annotated[User, Depends(get_current_user)],
    ctx: Annotated[RequestContext, Depends(get_request_context)],
) -> PracticeAssignmentResponse:
    assignment = db.get(PracticeAssignment, assignment_id)
    if assignment is None or assignment.institution_id != institution_id:
        raise NotFoundError(
            "Practice assignment not found in this institution.",
            code="practice_assignment_not_found",
        )
    require_student_access(
        db,
        current_user,
        institution_id,
        assignment.student_profile_id,
        require_manage=False,
    )

    if payload.status is not None:
        assignment.status = payload.status
        if payload.status == PracticeAssignmentStatus.COMPLETED.value:
            assignment.completed_at = utc_now()
        else:
            assignment.completed_at = None
    if payload.notes is not None:
        assignment.notes = payload.notes.strip() or None

    record_audit_event(
        db,
        event_type="practice_assignment.updated",
        success=True,
        actor_user_id=current_user.id,
        institution_id=institution_id,
        ip_address=ctx.ip_address,
        user_agent=ctx.user_agent,
        metadata={"assignment_id": assignment.id, "status": assignment.status},
    )
    db.commit()
    return _practice_to_response(assignment)
