/// Domain models mirroring Coiny FastAPI Pydantic response schemas.
enum PortalRole {
  teacher,
  institutionAdmin,
  platformAdmin,
}

/// Restricts which roles a given login screen is allowed to admit.
enum PortalLoginScope {
  teacher,
  institutionAdmin,
  platformAdmin,
  admin,
}

class AuthIdentitySummary {
  const AuthIdentitySummary({
    required this.id,
    required this.providerType,
    required this.identifier,
    required this.isVerified,
    required this.linkedAt,
  });

  final String id;
  final String providerType;
  final String? identifier;
  final bool isVerified;
  final DateTime linkedAt;

  factory AuthIdentitySummary.fromJson(Map<String, dynamic> json) {
    return AuthIdentitySummary(
      id: json['id'] as String,
      providerType: json['provider_type'] as String,
      identifier: json['identifier'] as String?,
      isVerified: json['is_verified'] as bool? ?? false,
      linkedAt: DateTime.parse(json['linked_at'] as String),
    );
  }
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.primaryEmail,
    required this.emailVerified,
    required this.primaryPhone,
    required this.phoneVerified,
    required this.status,
    required this.hasPassword,
    required this.identities,
    required this.createdAt,
    required this.lastLoginAt,
  });

  final String id;
  final String fullName;
  final String? primaryEmail;
  final bool emailVerified;
  final String? primaryPhone;
  final bool phoneVerified;
  final String status;
  final bool hasPassword;
  final List<AuthIdentitySummary> identities;
  final DateTime createdAt;
  final DateTime? lastLoginAt;

  bool get isSuspended => status == 'suspended';

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawIdentities = json['identities'] as List<dynamic>? ?? const [];
    return UserProfile(
      id: json['id'] as String,
      fullName: json['full_name'] as String,
      primaryEmail: json['primary_email'] as String?,
      emailVerified: json['email_verified'] as bool? ?? false,
      primaryPhone: json['primary_phone'] as String?,
      phoneVerified: json['phone_verified'] as bool? ?? false,
      status: json['status'] as String? ?? 'active',
      hasPassword: json['has_password'] as bool? ?? false,
      identities: rawIdentities
          .whereType<Map<String, dynamic>>()
          .map(AuthIdentitySummary.fromJson)
          .toList(growable: false),
      createdAt: DateTime.parse(json['created_at'] as String),
      lastLoginAt: json['last_login_at'] != null
          ? DateTime.tryParse(json['last_login_at'] as String)
          : null,
    );
  }
}

class TeacherScope {
  const TeacherScope({
    required this.teacherProfileId,
    required this.institutionId,
    required this.clusterIds,
    required this.manageableClusterIds,
  });

  final String teacherProfileId;
  final String institutionId;
  final List<String> clusterIds;
  final List<String> manageableClusterIds;

  bool canManageCluster(String clusterId) =>
      manageableClusterIds.contains(clusterId);

  factory TeacherScope.fromJson(Map<String, dynamic> json) {
    return TeacherScope(
      teacherProfileId: json['teacher_profile_id'] as String,
      institutionId: json['institution_id'] as String,
      clusterIds: List<String>.unmodifiable(
        (json['cluster_ids'] as List<dynamic>? ?? const []).cast<String>(),
      ),
      manageableClusterIds: List<String>.unmodifiable(
        (json['manageable_cluster_ids'] as List<dynamic>? ?? const [])
            .cast<String>(),
      ),
    );
  }
}

class UserPermissions {
  const UserPermissions({
    required this.userId,
    required this.isPlatformAdmin,
    required this.institutionAdminIds,
    required this.teacherScopes,
  });

  final String userId;
  final bool isPlatformAdmin;
  final List<String> institutionAdminIds;
  final List<TeacherScope> teacherScopes;

  bool get isTeacher => teacherScopes.isNotEmpty;
  bool get isInstitutionAdmin => institutionAdminIds.isNotEmpty;

  factory UserPermissions.fromJson(Map<String, dynamic> json) {
    final rawScopes = json['teacher_scopes'] as List<dynamic>? ?? const [];
    return UserPermissions(
      userId: json['user_id'] as String,
      isPlatformAdmin: json['is_platform_admin'] as bool? ?? false,
      institutionAdminIds: List<String>.unmodifiable(
        (json['institution_admin_ids'] as List<dynamic>? ?? const [])
            .cast<String>(),
      ),
      teacherScopes: rawScopes
          .whereType<Map<String, dynamic>>()
          .map(TeacherScope.fromJson)
          .toList(growable: false),
    );
  }
}

class InstitutionAdminSummary {
  const InstitutionAdminSummary({
    required this.userId,
    required this.fullName,
    this.email,
    required this.isActive,
  });

  final String userId;
  final String fullName;
  final String? email;
  final bool isActive;

  factory InstitutionAdminSummary.fromJson(Map<String, dynamic> json) {
    return InstitutionAdminSummary(
      userId: json['user_id'] as String,
      fullName: json['full_name'] as String,
      email: json['email'] as String?,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class InstitutionSummary {
  const InstitutionSummary({
    required this.id,
    required this.name,
    required this.code,
    required this.status,
    required this.contactEmail,
    this.contactPhone,
    this.address,
    this.admins = const <InstitutionAdminSummary>[],
    required this.verifiedAt,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String code;
  final String status;
  final String? contactEmail;
  final String? contactPhone;
  final String? address;
  final List<InstitutionAdminSummary> admins;
  final DateTime? verifiedAt;
  final DateTime createdAt;

  bool get isVerified => status == 'verified';
  bool get isPendingVerification => status == 'pending_verification';
  bool get isSuspended => status == 'suspended';

  factory InstitutionSummary.fromJson(Map<String, dynamic> json) {
    final rawAdmins = json['admins'] as List<dynamic>? ?? const [];
    return InstitutionSummary(
      id: json['id'] as String,
      name: json['name'] as String,
      code: json['code'] as String,
      status: json['status'] as String,
      contactEmail: json['contact_email'] as String?,
      contactPhone: json['contact_phone'] as String?,
      address: json['address'] as String?,
      admins: rawAdmins
          .whereType<Map<String, dynamic>>()
          .map(InstitutionAdminSummary.fromJson)
          .toList(growable: false),
      verifiedAt: json['verified_at'] != null
          ? DateTime.tryParse(json['verified_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class ClusterSummary {
  const ClusterSummary({
    required this.id,
    required this.institutionId,
    required this.name,
    required this.description,
    required this.isActive,
    required this.createdAt,
  });

  final String id;
  final String institutionId;
  final String name;
  final String? description;
  final bool isActive;
  final DateTime createdAt;

  factory ClusterSummary.fromJson(Map<String, dynamic> json) {
    return ClusterSummary(
      id: json['id'] as String,
      institutionId: json['institution_id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class BackendStudent {
  const BackendStudent({
    required this.id,
    required this.institutionId,
    required this.displayName,
    required this.learningGrade,
    required this.accessibilityPreferences,
    required this.progressSummary,
    required this.status,
    required this.clusterIds,
  });

  final String id;
  final String institutionId;
  final String displayName;
  final String learningGrade;
  final Map<String, dynamic> accessibilityPreferences;
  final Map<String, dynamic> progressSummary;
  final String status;
  final List<String> clusterIds;

  String? get lastActivityLabel {
    final value = progressSummary['last_activity_at'] ??
        progressSummary['last_activity'];
    return value?.toString();
  }

  int? get completedActivitiesCount {
    final raw = progressSummary['completed_activities'];
    if (raw is int) return raw;
    if (raw is List) return raw.length;
    return null;
  }

  List<String> get topicsNeedingPractice {
    final raw = progressSummary['topics_needing_practice'];
    if (raw is List) {
      return raw.map((e) => e.toString()).toList(growable: false);
    }
    return const <String>[];
  }

  factory BackendStudent.fromJson(Map<String, dynamic> json) {
    return BackendStudent(
      id: json['id'] as String,
      institutionId: json['institution_id'] as String,
      displayName: json['display_name'] as String,
      learningGrade: json['learning_grade'] as String? ?? 'kg',
      accessibilityPreferences: Map<String, dynamic>.from(
        json['accessibility_preferences'] as Map<String, dynamic>? ??
            const <String, dynamic>{},
      ),
      progressSummary: Map<String, dynamic>.from(
        json['progress_summary'] as Map<String, dynamic>? ??
            const <String, dynamic>{},
      ),
      status: json['status'] as String? ?? 'active',
      clusterIds: List<String>.unmodifiable(
        (json['cluster_ids'] as List<dynamic>? ?? const []).cast<String>(),
      ),
    );
  }
}

class TeacherSummary {
  const TeacherSummary({
    required this.teacherProfileId,
    required this.userId,
    required this.institutionId,
    required this.displayName,
    required this.primaryEmail,
    required this.primaryPhone,
    required this.isActive,
    required this.clusterIds,
  });

  final String teacherProfileId;
  final String userId;
  final String institutionId;
  final String displayName;
  final String? primaryEmail;
  final String? primaryPhone;
  final bool isActive;
  final List<String> clusterIds;

  factory TeacherSummary.fromJson(Map<String, dynamic> json) {
    return TeacherSummary(
      teacherProfileId: json['teacher_profile_id'] as String,
      userId: json['user_id'] as String,
      institutionId: json['institution_id'] as String,
      displayName: json['display_name'] as String,
      primaryEmail: json['primary_email'] as String?,
      primaryPhone: json['primary_phone'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      clusterIds: List<String>.unmodifiable(
        (json['cluster_ids'] as List<dynamic>? ?? const []).cast<String>(),
      ),
    );
  }
}

class DeviceSummary {
  const DeviceSummary({
    required this.deviceId,
    required this.institutionId,
    required this.clusterId,
    required this.studentProfileId,
    required this.deviceName,
    required this.devicePlatform,
    required this.status,
    required this.expiresAt,
    required this.lastSeenAt,
    required this.revokedAt,
    required this.createdAt,
  });

  final String deviceId;
  final String institutionId;
  final String clusterId;
  final String studentProfileId;
  final String deviceName;
  final String devicePlatform;
  final String status;
  final DateTime expiresAt;
  final DateTime? lastSeenAt;
  final DateTime? revokedAt;
  final DateTime createdAt;

  bool get isActive => status == 'active' && revokedAt == null;

  factory DeviceSummary.fromJson(Map<String, dynamic> json) {
    return DeviceSummary(
      deviceId: json['device_id'] as String,
      institutionId: json['institution_id'] as String,
      clusterId: json['cluster_id'] as String,
      studentProfileId: json['student_profile_id'] as String,
      deviceName: json['device_name'] as String,
      devicePlatform: json['device_platform'] as String,
      status: json['status'] as String,
      expiresAt: DateTime.parse(json['expires_at'] as String),
      lastSeenAt: json['last_seen_at'] != null
          ? DateTime.tryParse(json['last_seen_at'] as String)
          : null,
      revokedAt: json['revoked_at'] != null
          ? DateTime.tryParse(json['revoked_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class DevicePairResult {
  const DevicePairResult({
    required this.deviceId,
    required this.institutionId,
    required this.clusterId,
    required this.studentProfileId,
    required this.deviceName,
    required this.devicePlatform,
    required this.deviceToken,
    required this.expiresAt,
  });

  final String deviceId;
  final String institutionId;
  final String clusterId;
  final String studentProfileId;
  final String deviceName;
  final String devicePlatform;
  final String deviceToken;
  final DateTime expiresAt;

  factory DevicePairResult.fromJson(Map<String, dynamic> json) {
    return DevicePairResult(
      deviceId: json['device_id'] as String,
      institutionId: json['institution_id'] as String,
      clusterId: json['cluster_id'] as String,
      studentProfileId: json['student_profile_id'] as String,
      deviceName: json['device_name'] as String,
      devicePlatform: json['device_platform'] as String,
      deviceToken: json['device_token'] as String,
      expiresAt: DateTime.parse(json['expires_at'] as String),
    );
  }
}

class InvitationVerification {
  const InvitationVerification({
    required this.invitationId,
    required this.institutionId,
    required this.institutionName,
    required this.invitedRole,
    required this.targetName,
    required this.hasRegisteredEmail,
    required this.hasRegisteredPhone,
    required this.expiresAt,
  });

  final String invitationId;
  final String institutionId;
  final String institutionName;
  final String invitedRole;
  final String targetName;
  final bool hasRegisteredEmail;
  final bool hasRegisteredPhone;
  final DateTime expiresAt;

  factory InvitationVerification.fromJson(Map<String, dynamic> json) {
    return InvitationVerification(
      invitationId: json['invitation_id'] as String,
      institutionId: json['institution_id'] as String,
      institutionName: json['institution_name'] as String,
      invitedRole: json['invited_role'] as String,
      targetName: json['target_name'] as String,
      hasRegisteredEmail: json['has_registered_email'] as bool? ?? false,
      hasRegisteredPhone: json['has_registered_phone'] as bool? ?? false,
      expiresAt: DateTime.parse(json['expires_at'] as String),
    );
  }
}

class InvitationAcceptResult {
  const InvitationAcceptResult({
    required this.userId,
    required this.fullName,
    required this.status,
    required this.invitedRole,
    required this.institutionId,
    required this.message,
  });

  final String userId;
  final String fullName;
  final String status;
  final String invitedRole;
  final String institutionId;
  final String message;

  factory InvitationAcceptResult.fromJson(Map<String, dynamic> json) {
    return InvitationAcceptResult(
      userId: json['user_id'] as String,
      fullName: json['full_name'] as String,
      status: json['status'] as String,
      invitedRole: json['invited_role'] as String,
      institutionId: json['institution_id'] as String,
      message: json['message'] as String,
    );
  }
}

class InstitutionInvitation {
  const InstitutionInvitation({
    required this.id,
    required this.institutionId,
    required this.invitedRole,
    required this.targetName,
    required this.targetEmail,
    required this.targetPhone,
    required this.assignedClusterIds,
    required this.canManageStudents,
    required this.status,
    required this.expiresAt,
    required this.createdAt,
    this.deliveryStatus,
    this.deliveryDetail,
  });

  final String id;
  final String institutionId;
  final String invitedRole;
  final String targetName;
  final String? targetEmail;
  final String? targetPhone;
  final List<String> assignedClusterIds;
  final bool canManageStudents;
  final String status;
  final DateTime expiresAt;
  final DateTime createdAt;
  final String? deliveryStatus;
  final String? deliveryDetail;

  bool get canResend => status == 'pending' || status == 'expired';
  bool get canRevoke => status == 'pending';

  factory InstitutionInvitation.fromJson(Map<String, dynamic> json) {
    return InstitutionInvitation(
      id: json['id'] as String,
      institutionId: json['institution_id'] as String,
      invitedRole: json['invited_role'] as String,
      targetName: json['target_name'] as String,
      targetEmail: json['target_email'] as String?,
      targetPhone: json['target_phone'] as String?,
      assignedClusterIds: List<String>.unmodifiable(
        (json['assigned_cluster_ids'] as List<dynamic>? ?? const [])
            .cast<String>(),
      ),
      canManageStudents: json['can_manage_students'] as bool? ?? false,
      status: json['status'] as String,
      expiresAt: DateTime.parse(json['expires_at'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      deliveryStatus: json['delivery_status'] as String?,
      deliveryDetail: json['delivery_detail'] as String?,
    );
  }
}

class InstitutionRegistrationSummary {
  const InstitutionRegistrationSummary({
    required this.id,
    required this.institutionName,
    this.institutionCode,
    this.address,
    required this.contactEmail,
    this.contactPhone,
    required this.adminName,
    required this.adminEmail,
    required this.status,
    this.rejectionReason,
    this.reviewedAt,
    this.createdInstitutionId,
    this.createdInvitationId,
    this.deliveryStatus,
    this.deliveryDetail,
    required this.createdAt,
  });

  final String id;
  final String institutionName;
  final String? institutionCode;
  final String? address;
  final String contactEmail;
  final String? contactPhone;
  final String adminName;
  final String adminEmail;
  final String status;
  final String? rejectionReason;
  final DateTime? reviewedAt;
  final String? createdInstitutionId;
  final String? createdInvitationId;
  final String? deliveryStatus;
  final String? deliveryDetail;
  final DateTime createdAt;

  bool get isPending => status == 'pending';

  factory InstitutionRegistrationSummary.fromJson(Map<String, dynamic> json) {
    return InstitutionRegistrationSummary(
      id: json['id'] as String,
      institutionName: json['institution_name'] as String,
      institutionCode: json['institution_code'] as String?,
      address: json['address'] as String?,
      contactEmail: json['contact_email'] as String,
      contactPhone: json['contact_phone'] as String?,
      adminName: json['admin_name'] as String,
      adminEmail: json['admin_email'] as String,
      status: json['status'] as String,
      rejectionReason: json['rejection_reason'] as String?,
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.tryParse(json['reviewed_at'] as String)
          : null,
      createdInstitutionId: json['created_institution_id'] as String?,
      createdInvitationId: json['created_invitation_id'] as String?,
      deliveryStatus: json['delivery_status'] as String?,
      deliveryDetail: json['delivery_detail'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class PracticeAssignmentItem {
  const PracticeAssignmentItem({
    required this.id,
    required this.institutionId,
    this.clusterId,
    required this.studentProfileId,
    this.assignedByUserId,
    required this.learningGrade,
    required this.topic,
    required this.activityTitle,
    this.notes,
    required this.status,
    this.completedAt,
    required this.createdAt,
  });

  final String id;
  final String institutionId;
  final String? clusterId;
  final String studentProfileId;
  final String? assignedByUserId;
  final String learningGrade;
  final String topic;
  final String activityTitle;
  final String? notes;
  final String status;
  final DateTime? completedAt;
  final DateTime createdAt;

  bool get isCompleted => status == 'completed';

  factory PracticeAssignmentItem.fromJson(Map<String, dynamic> json) {
    return PracticeAssignmentItem(
      id: json['id'] as String,
      institutionId: json['institution_id'] as String,
      clusterId: json['cluster_id'] as String?,
      studentProfileId: json['student_profile_id'] as String,
      assignedByUserId: json['assigned_by_user_id'] as String?,
      learningGrade: json['learning_grade'] as String,
      topic: json['topic'] as String,
      activityTitle: json['activity_title'] as String,
      notes: json['notes'] as String?,
      status: json['status'] as String? ?? 'assigned',
      completedAt: json['completed_at'] != null
          ? DateTime.tryParse(json['completed_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
