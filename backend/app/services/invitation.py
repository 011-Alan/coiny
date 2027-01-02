from datetime import timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import Settings
from app.core.exceptions import AppError, AuthorizationError, ConflictError, NotFoundError
from app.core.security import (
    ensure_utc,
    generate_secure_token,
    hash_password,
    hash_secret_token,
    normalize_email,
    normalize_phone,
    utc_now,
    validate_password_strength,
)
from app.models.auth import Invitation
from app.models.enums import (
    AuthProviderType,
    InstitutionStatus,
    InvitationStatus,
    InvitedRole,
    UserStatus,
)
from app.models.institution import Cluster, Institution
from app.models.student import TeacherClusterMembership
from app.models.user import InstitutionAdminMembership, TeacherProfile, User
from app.providers.email import EmailDeliveryResult, EmailProvider, render_branded_email_html
from app.providers.sms import SmsDeliveryResult, SmsProvider
from app.services.audit import record_audit_event
from app.services.auth import _ensure_auth_identity


def _combine_delivery_status(
    email_result: EmailDeliveryResult | None,
    sms_result: SmsDeliveryResult | None,
) -> tuple[str, str | None]:
    results = [r for r in (email_result, sms_result) if r is not None]
    if not results:
        return "failed", "No delivery channel was selected."
    statuses = [r.status for r in results]
    details = [r.detail for r in results if r.detail]
    if all(s == "failed" for s in statuses):
        return "failed", "; ".join(details) if details else "Delivery failed."
    if any(s == "failed" for s in statuses):
        return "partial_failure", "; ".join(details) if details else "One delivery channel failed."
    if any(s == "sent" for s in statuses):
        return "sent", None
    if any(s == "queued" for s in statuses):
        return "queued", None
    return "mock_logged", details[0] if details else None


def create_invitation(
    db: Session,
    *,
    institution_id: str,
    invited_role: InvitedRole,
    target_name: str,
    target_email: str | None,
    target_phone: str | None,
    assigned_cluster_ids: list[str],
    can_manage_students: bool,
    created_by_user_id: str,
    settings: Settings,
    email_provider: EmailProvider,
    sms_provider: SmsProvider,
    ip_address: str | None = None,
    user_agent: str | None = None,
    commit: bool = True,
) -> tuple[Invitation, str]:
    institution = db.get(Institution, institution_id)
    if institution is None:
        raise NotFoundError("Institution not found.", code="institution_not_found")
    if institution.status == InstitutionStatus.PENDING_VERIFICATION.value:
        raise AuthorizationError(
            "This institution must be verified by a platform administrator before invitations can be sent.",
            code="institution_not_verified",
        )
    if institution.status == InstitutionStatus.SUSPENDED.value:
        raise AuthorizationError(
            "Cannot issue invitations for a suspended institution.",
            code="institution_suspended",
        )
    if institution.status != InstitutionStatus.VERIFIED.value:
        raise AuthorizationError(
            "Cannot issue invitations for an inactive institution.",
            code="institution_inactive",
        )

    norm_email = normalize_email(target_email) if target_email else None
    norm_phone = None
    if target_phone:
        try:
            norm_phone = normalize_phone(target_phone)
        except ValueError as exc:
            raise AppError(str(exc), code="invalid_phone_format") from exc

    if not norm_email and not norm_phone:
        raise AppError(
            "An invitation must specify at least a target email address or phone number.",
            code="contact_required",
        )

    # Validate that all assigned clusters exist and belong to this institution
    unique_cluster_ids = list(dict.fromkeys(assigned_cluster_ids))
    if invited_role == InvitedRole.TEACHER and unique_cluster_ids:
        clusters = db.execute(
            select(Cluster).where(
                Cluster.id.in_(unique_cluster_ids),
                Cluster.institution_id == institution_id,
            )
        ).scalars().all()
        if len(clusters) != len(unique_cluster_ids):
            raise AppError(
                "One or more assigned clusters do not belong to the specified institution.",
                code="invalid_cluster_assignment",
            )

    raw_token = generate_secure_token(32)
    token_hash = hash_secret_token(raw_token)
    now = utc_now()

    invitation = Invitation(
        institution_id=institution_id,
        invited_role=invited_role.value,
        target_name=target_name.strip(),
        target_email=norm_email,
        target_phone=norm_phone,
        assigned_cluster_ids=unique_cluster_ids if invited_role == InvitedRole.TEACHER else [],
        can_manage_students=can_manage_students if invited_role == InvitedRole.TEACHER else False,
        token_hash=token_hash,
        status=InvitationStatus.PENDING.value,
        expires_at=now + timedelta(hours=settings.invitation_expire_hours),
        created_by_user_id=created_by_user_id,
    )
    db.add(invitation)
    db.flush()

    invite_link = settings.invitation_accept_url(raw_token)
    role_label = invited_role.value.replace("_", " ").title()
    email_res: EmailDeliveryResult | None = None
    sms_res: SmsDeliveryResult | None = None
    if norm_email:
        body_html = render_branded_email_html(
            title=f"You are invited to join {institution.name} on Coiny",
            greeting=f"Hello {invitation.target_name},",
            paragraphs=[
                f"You have been invited as a {role_label} for {institution.name} on Coiny.",
                "Select the button below to activate your account on Web, or copy the invitation token into Coiny on Android, Windows, or Web.",
                f"This invitation expires in {settings.invitation_expire_hours} hours and can only be used once.",
            ],
            highlight_label="Invitation Token",
            highlight_value=raw_token,
            action_url=invite_link,
            action_label="Activate My Coiny Account",
            footer_note="If you were not expecting an invitation from this institution, please ignore this email.",
        )
        email_res = email_provider.send_email(
            to_email=norm_email,
            subject=f"You are invited to join {institution.name} on Coiny",
            body_text=(
                f"Hello {invitation.target_name},\n\n"
                f"You have been invited as a {invited_role.value.replace('_', ' ')} "
                f"for {institution.name} on Coiny.\n"
                f"Use this invitation link to activate your account: {invite_link}\n"
                f"Invitation token: {raw_token}\n"
                f"This invitation expires in {settings.invitation_expire_hours} hours."
            ),
            body_html=body_html,
        )
    if norm_phone:
        sms_res = sms_provider.send_sms(
            to_phone=norm_phone,
            message=(
                f"Coiny invitation for {institution.name}. "
                f"Activate your account using token: {raw_token}"
            ),
        )

    delivery_status, delivery_detail = _combine_delivery_status(email_res, sms_res)
    invitation._delivery_status = delivery_status  # type: ignore[attr-defined]
    invitation._delivery_detail = delivery_detail  # type: ignore[attr-defined]

    record_audit_event(
        db,
        event_type="invitation.created",
        success=(delivery_status != "failed"),
        actor_user_id=created_by_user_id,
        institution_id=institution_id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={
            "invitation_id": invitation.id,
            "invited_role": invited_role.value,
            "cluster_count": len(invitation.assigned_cluster_ids),
            "delivery_status": delivery_status,
        },
    )
    if commit:
        db.commit()
    return invitation, raw_token


def verify_invitation_token(db: Session, *, raw_token: str) -> tuple[Invitation, Institution]:
    token_hash = hash_secret_token(raw_token.strip())
    invitation = db.execute(
        select(Invitation).where(Invitation.token_hash == token_hash)
    ).scalar_one_or_none()

    if invitation is None:
        raise AppError(
            "This invitation is invalid or has expired. Please contact your institution administrator.",
            code="invalid_invitation",
        )

    if invitation.status == InvitationStatus.ACCEPTED.value:
        raise AppError(
            "This invitation has already been used. Please sign in to your account.",
            code="invitation_already_used",
        )

    if invitation.status == InvitationStatus.REVOKED.value:
        raise AppError(
            "This invitation has been revoked. Please contact your institution administrator for a new one.",
            code="invitation_revoked",
        )

    if ensure_utc(invitation.expires_at) <= utc_now():
        invitation.status = InvitationStatus.EXPIRED.value
        db.commit()
        raise AppError(
            "This invitation has expired. Please ask your administrator to resend it.",
            code="invitation_expired",
        )

    institution = db.get(Institution, invitation.institution_id)
    if institution is None:
        raise NotFoundError("Institution not found.", code="institution_not_found")
    if institution.status == InstitutionStatus.PENDING_VERIFICATION.value:
        raise AuthorizationError(
            "This institution is awaiting verification by a platform administrator.",
            code="institution_not_verified",
        )
    if institution.status == InstitutionStatus.SUSPENDED.value:
        raise AuthorizationError(
            "This institution is currently suspended. Please contact your administrator.",
            code="institution_suspended",
        )

    return invitation, institution


def accept_invitation(
    db: Session,
    *,
    raw_token: str,
    contact_email: str | None,
    contact_phone: str | None,
    password: str | None,
    full_name: str | None,
    settings: Settings,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> tuple[User, Invitation]:
    invitation, institution = verify_invitation_token(db, raw_token=raw_token)

    norm_email = normalize_email(contact_email) if contact_email else None
    norm_phone = None
    if contact_phone:
        try:
            norm_phone = normalize_phone(contact_phone)
        except ValueError as exc:
            raise AppError(str(exc), code="invalid_phone_format") from exc

    # Verify supplied contact matches the invitation's registered contact
    email_matches = bool(invitation.target_email and norm_email and norm_email == invitation.target_email)
    phone_matches = bool(invitation.target_phone and norm_phone and norm_phone == invitation.target_phone)

    if not (email_matches or phone_matches):
        record_audit_event(
            db,
            event_type="invitation.activation_failed",
            success=False,
            institution_id=institution.id,
            ip_address=ip_address,
            user_agent=user_agent,
            metadata={"invitation_id": invitation.id, "reason": "contact_mismatch"},
        )
        db.commit()
        raise AppError(
            "The supplied contact does not match the registered invitation contact.",
            code="invitation_contact_mismatch",
        )

    if password is not None:
        try:
            validate_password_strength(password, settings=settings)
        except ValueError as exc:
            raise AppError(str(exc), code="weak_password") from exc

    # Unified User Identity: locate existing Coiny user by verified email or phone
    # to avoid creating duplicate accounts.
    user: User | None = None
    if invitation.target_email:
        user = db.execute(
            select(User).where(User.primary_email == invitation.target_email)
        ).scalar_one_or_none()
    if user is None and invitation.target_phone:
        user = db.execute(
            select(User).where(User.primary_phone == invitation.target_phone)
        ).scalar_one_or_none()

    if user is None:
        user = User(
            full_name=(full_name.strip() if full_name else invitation.target_name),
            primary_email=invitation.target_email,
            email_verified=bool(email_matches),
            primary_phone=invitation.target_phone,
            phone_verified=bool(phone_matches),
            password_hash=(hash_password(password) if password else None),
            status=UserStatus.ACTIVE.value,
        )
        db.add(user)
        db.flush()
    else:
        if user.status == UserStatus.SUSPENDED.value:
            raise ConflictError("Account is suspended.", code="account_suspended")
        if email_matches:
            if user.primary_email is None:
                user.primary_email = invitation.target_email
            user.email_verified = True
        if phone_matches:
            if user.primary_phone is None:
                user.primary_phone = invitation.target_phone
            user.phone_verified = True
        if password and not user.password_hash:
            user.password_hash = hash_password(password)
        user.status = UserStatus.ACTIVE.value

    # Link verified auth identities
    if user.primary_email and user.email_verified:
        _ensure_auth_identity(
            db,
            user_id=user.id,
            provider_type=AuthProviderType.EMAIL_OTP,
            provider_subject=user.primary_email,
            identifier=user.primary_email,
            is_verified=True,
        )
        if user.password_hash:
            _ensure_auth_identity(
                db,
                user_id=user.id,
                provider_type=AuthProviderType.EMAIL_PASSWORD,
                provider_subject=user.primary_email,
                identifier=user.primary_email,
                is_verified=True,
            )
    if user.primary_phone and user.phone_verified:
        _ensure_auth_identity(
            db,
            user_id=user.id,
            provider_type=AuthProviderType.PHONE_OTP,
            provider_subject=user.primary_phone,
            identifier=user.primary_phone,
            is_verified=True,
        )

    # Grant the invited role scoped to the institution (and clusters for teachers)
    if invitation.invited_role == InvitedRole.TEACHER.value:
        teacher_profile = db.execute(
            select(TeacherProfile).where(
                TeacherProfile.user_id == user.id,
                TeacherProfile.institution_id == institution.id,
            )
        ).scalar_one_or_none()
        if teacher_profile is None:
            teacher_profile = TeacherProfile(
                user_id=user.id,
                institution_id=institution.id,
                display_name=user.full_name,
                is_active=True,
            )
            db.add(teacher_profile)
            db.flush()
        else:
            teacher_profile.is_active = True

        for cluster_id in invitation.assigned_cluster_ids:
            existing_membership = db.execute(
                select(TeacherClusterMembership).where(
                    TeacherClusterMembership.teacher_profile_id == teacher_profile.id,
                    TeacherClusterMembership.cluster_id == cluster_id,
                )
            ).scalar_one_or_none()
            if existing_membership is None:
                db.add(
                    TeacherClusterMembership(
                        teacher_profile_id=teacher_profile.id,
                        cluster_id=cluster_id,
                        can_manage_students=invitation.can_manage_students,
                    )
                )
    elif invitation.invited_role == InvitedRole.INSTITUTION_ADMIN.value:
        membership = db.execute(
            select(InstitutionAdminMembership).where(
                InstitutionAdminMembership.user_id == user.id,
                InstitutionAdminMembership.institution_id == institution.id,
            )
        ).scalar_one_or_none()
        if membership is None:
            db.add(
                InstitutionAdminMembership(
                    user_id=user.id,
                    institution_id=institution.id,
                    is_active=True,
                )
            )
        else:
            membership.is_active = True

    now = utc_now()
    invitation.status = InvitationStatus.ACCEPTED.value
    invitation.accepted_by_user_id = user.id
    invitation.accepted_at = now

    record_audit_event(
        db,
        event_type="account.activated",
        success=True,
        actor_user_id=user.id,
        target_user_id=user.id,
        institution_id=institution.id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={
            "invitation_id": invitation.id,
            "invited_role": invitation.invited_role,
        },
    )
    record_audit_event(
        db,
        event_type="role.assigned",
        success=True,
        actor_user_id=invitation.created_by_user_id,
        target_user_id=user.id,
        institution_id=institution.id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={
            "role": invitation.invited_role,
            "assigned_cluster_ids": invitation.assigned_cluster_ids,
        },
    )
    db.commit()
    return user, invitation


def list_institution_invitations(
    db: Session,
    *,
    institution_id: str,
    invited_role: InvitedRole | None = None,
) -> list[Invitation]:
    now = utc_now()
    query = select(Invitation).where(Invitation.institution_id == institution_id)
    if invited_role is not None:
        query = query.where(Invitation.invited_role == invited_role.value)
    invitations = db.execute(query.order_by(Invitation.created_at.desc())).scalars().all()
    changed = False
    for inv in invitations:
        if inv.status == InvitationStatus.PENDING.value and ensure_utc(inv.expires_at) <= now:
            inv.status = InvitationStatus.EXPIRED.value
            changed = True
    if changed:
        db.commit()
    return list(invitations)


def resend_invitation(
    db: Session,
    *,
    institution_id: str,
    invitation_id: str,
    actor_user_id: str,
    settings: Settings,
    email_provider: EmailProvider,
    sms_provider: SmsProvider,
    expected_role: InvitedRole | None = None,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> tuple[Invitation, str]:
    invitation = db.get(Invitation, invitation_id)
    if invitation is None or invitation.institution_id != institution_id:
        raise NotFoundError("Invitation not found in this institution.", code="invitation_not_found")
    if expected_role is not None and invitation.invited_role != expected_role.value:
        raise AuthorizationError(
            "You do not have permission to resend this invitation.",
            code="invitation_role_mismatch",
        )
    if invitation.status == InvitationStatus.ACCEPTED.value:
        raise AppError("Accepted invitations cannot be resent.", code="invitation_already_used")
    if invitation.status == InvitationStatus.REVOKED.value:
        raise AppError("Revoked invitations cannot be resent.", code="invitation_revoked")

    institution = db.get(Institution, institution_id)
    if institution is None:
        raise NotFoundError("Institution not found.", code="institution_not_found")
    if institution.status == InstitutionStatus.PENDING_VERIFICATION.value:
        raise AuthorizationError(
            "This institution must be verified before invitations can be resent.",
            code="institution_not_verified",
        )
    if institution.status == InstitutionStatus.SUSPENDED.value:
        raise AuthorizationError(
            "Cannot resend invitations for a suspended institution.",
            code="institution_suspended",
        )

    raw_token = generate_secure_token(32)
    invitation.token_hash = hash_secret_token(raw_token)
    invitation.status = InvitationStatus.PENDING.value
    invitation.expires_at = utc_now() + timedelta(hours=settings.invitation_expire_hours)

    invite_link = settings.invitation_accept_url(raw_token)
    email_res: EmailDeliveryResult | None = None
    sms_res: SmsDeliveryResult | None = None
    if invitation.target_email:
        body_html = render_branded_email_html(
            title=f"Reminder: Join {institution.name} on Coiny",
            greeting=f"Hello {invitation.target_name},",
            paragraphs=[
                f"Your Coiny invitation for {institution.name} has been reissued. Any earlier invitation token is no longer valid.",
                f"This new invitation expires in {settings.invitation_expire_hours} hours.",
            ],
            highlight_label="New Invitation Token",
            highlight_value=raw_token,
            action_url=invite_link,
            action_label="Activate My Coiny Account",
        )
        email_res = email_provider.send_email(
            to_email=invitation.target_email,
            subject=f"Reminder: Join {institution.name} on Coiny",
            body_text=(
                f"Hello {invitation.target_name},\n\n"
                f"Your Coiny invitation for {institution.name} has been reissued.\n"
                f"Use this link to activate your account: {invite_link}\n"
                f"Invitation token: {raw_token}\n"
                f"This invitation expires in {settings.invitation_expire_hours} hours."
            ),
            body_html=body_html,
        )
    if invitation.target_phone:
        sms_res = sms_provider.send_sms(
            to_phone=invitation.target_phone,
            message=(
                f"Coiny invitation reminder for {institution.name}. "
                f"Activate your account using token: {raw_token}"
            ),
        )

    delivery_status, delivery_detail = _combine_delivery_status(email_res, sms_res)
    invitation._delivery_status = delivery_status  # type: ignore[attr-defined]
    invitation._delivery_detail = delivery_detail  # type: ignore[attr-defined]

    record_audit_event(
        db,
        event_type="invitation.resent",
        success=(delivery_status != "failed"),
        actor_user_id=actor_user_id,
        institution_id=institution_id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"invitation_id": invitation.id, "delivery_status": delivery_status},
    )
    db.commit()
    return invitation, raw_token


def revoke_invitation(
    db: Session,
    *,
    institution_id: str,
    invitation_id: str,
    actor_user_id: str,
    expected_role: InvitedRole | None = None,
    ip_address: str | None = None,
    user_agent: str | None = None,
) -> Invitation:
    invitation = db.get(Invitation, invitation_id)
    if invitation is None or invitation.institution_id != institution_id:
        raise NotFoundError("Invitation not found in this institution.", code="invitation_not_found")
    if expected_role is not None and invitation.invited_role != expected_role.value:
        raise AuthorizationError(
            "You do not have permission to revoke this invitation.",
            code="invitation_role_mismatch",
        )
    if invitation.status == InvitationStatus.ACCEPTED.value:
        raise AppError("Accepted invitations cannot be revoked.", code="invitation_already_used")

    invitation.status = InvitationStatus.REVOKED.value
    record_audit_event(
        db,
        event_type="invitation.revoked",
        success=True,
        actor_user_id=actor_user_id,
        institution_id=institution_id,
        ip_address=ip_address,
        user_agent=user_agent,
        metadata={"invitation_id": invitation.id},
    )
    db.commit()
    return invitation
