import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../auth/auth_models.dart';
import '../auth/secure_token_storage.dart';
import '../config/api_config.dart';
import 'http_transport_io.dart'
    if (dart.library.js_interop) 'http_transport_web.dart';

/// Structured error returned by [CoinyApiClient].
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code = 'api_error',
    this.isNetworkError = false,
    this.retryAfterSeconds,
  });

  final String message;
  final int? statusCode;
  final String code;
  final bool isNetworkError;
  final int? retryAfterSeconds;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isRateLimited => statusCode == 429;
  bool get isAccountSuspended =>
      code == 'account_inactive' || code == 'account_suspended';
  bool get isSessionExpired =>
      code == 'token_expired' ||
      code == 'session_revoked' ||
      code == 'refresh_token_expired' ||
      code == 'refresh_token_reused' ||
      code == 'invalid_refresh_token';

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}

/// Low-level HTTP response container for dependency-free transport abstraction.
class HttpTransportResponse {
  const HttpTransportResponse({
    required this.statusCode,
    required this.body,
    this.headers = const <String, String>{},
  });

  final int statusCode;
  final String body;
  final Map<String, String> headers;
}

/// Swappable HTTP transport interface (native `dart:io` on Android/Windows,
/// browser `fetch` on Web, and mock in tests).
abstract class HttpTransport {
  Future<HttpTransportResponse> send({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
    required Duration timeout,
  });

  void close() {}
}

/// Centralized Coiny backend API client.
///
/// Manages backend URL construction, Bearer token attachment, automatic
/// single-flight refresh-token rotation on 401 expiry, and structured error
/// translation across all Teacher, Institution Admin, and Platform Admin flows.
class CoinyApiClient {
  CoinyApiClient({
    ApiConfig? config,
    HttpTransport? transport,
    SecureTokenStorage? tokenStorage,
    this.onSessionInvalidated,
  }) : config = config ?? const ApiConfig(),
       _transport = transport ?? createDefaultHttpTransport(),
       _tokenStorage = tokenStorage ?? PlatformSecureTokenStorage();

  final ApiConfig config;
  final HttpTransport _transport;
  final SecureTokenStorage _tokenStorage;
  void Function(String reason)? onSessionInvalidated;

  StoredSessionTokens? _cachedTokens;
  Future<bool>? _refreshInFlight;

  Future<StoredSessionTokens?> loadStoredTokens() async {
    _cachedTokens ??= await _tokenStorage.readTokens();
    return _cachedTokens;
  }

  Future<void> saveTokens(StoredSessionTokens tokens) async {
    _cachedTokens = tokens;
    await _tokenStorage.writeTokens(tokens);
  }

  Future<void> clearTokens() async {
    _cachedTokens = null;
    await _tokenStorage.clearTokens();
  }

  void dispose() {
    _transport.close();
  }

  // ---------------------------------------------------------------------------
  // Authentication Endpoints
  // ---------------------------------------------------------------------------

  Future<StoredSessionTokens> loginWithPassword({
    required String email,
    required String password,
  }) async {
    final data = await _requestJson(
      'POST',
      '/auth/login',
      body: <String, dynamic>{'email': email.trim(), 'password': password},
      authenticated: false,
    );
    final tokens = _parseTokenResponse(data);
    await saveTokens(tokens);
    return tokens;
  }

  Future<StoredSessionTokens> loginWithGoogle({
    required String idToken,
  }) async {
    final data = await _requestJson(
      'POST',
      '/auth/google',
      body: <String, dynamic>{'id_token': idToken},
      authenticated: false,
    );
    final tokens = _parseTokenResponse(data);
    await saveTokens(tokens);
    return tokens;
  }

  Future<String> requestEmailOtp({required String email}) async {
    final data = await _requestJson(
      'POST',
      '/auth/email-otp/request',
      body: <String, dynamic>{'email': email.trim()},
      authenticated: false,
    );
    return (data['message'] as String?) ??
        'If this email is registered and verified, a verification code has been sent.';
  }

  Future<StoredSessionTokens> verifyEmailOtp({
    required String email,
    required String code,
  }) async {
    final data = await _requestJson(
      'POST',
      '/auth/email-otp/verify',
      body: <String, dynamic>{'email': email.trim(), 'code': code.trim()},
      authenticated: false,
    );
    final tokens = _parseTokenResponse(data);
    await saveTokens(tokens);
    return tokens;
  }

  Future<String> requestPhoneOtp({required String phone}) async {
    final data = await _requestJson(
      'POST',
      '/auth/phone-otp/request',
      body: <String, dynamic>{'phone': phone.trim()},
      authenticated: false,
    );
    return (data['message'] as String?) ??
        'If this phone number is registered and verified, a verification code has been sent.';
  }

  Future<StoredSessionTokens> verifyPhoneOtp({
    required String phone,
    required String code,
  }) async {
    final data = await _requestJson(
      'POST',
      '/auth/phone-otp/verify',
      body: <String, dynamic>{'phone': phone.trim(), 'code': code.trim()},
      authenticated: false,
    );
    final tokens = _parseTokenResponse(data);
    await saveTokens(tokens);
    return tokens;
  }

  Future<String> requestPasswordReset({required String email}) async {
    final data = await _requestJson(
      'POST',
      '/auth/password/reset/request',
      body: <String, dynamic>{'email': email.trim()},
      authenticated: false,
    );
    return (data['message'] as String?) ??
        'If this email is registered and verified, a password reset code has been sent.';
  }

  Future<String> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    final data = await _requestJson(
      'POST',
      '/auth/password/reset/confirm',
      body: <String, dynamic>{
        'email': email.trim(),
        'code': code.trim(),
        'new_password': newPassword,
      },
      authenticated: false,
    );
    return (data['message'] as String?) ?? 'Password reset successfully.';
  }

  Future<String> changePassword({
    String? currentPassword,
    required String newPassword,
  }) async {
    final data = await _requestJson(
      'POST',
      '/auth/password/change',
      body: <String, dynamic>{
        if (currentPassword != null && currentPassword.isNotEmpty)
          'current_password': currentPassword,
        'new_password': newPassword,
      },
    );
    return (data['message'] as String?) ?? 'Password updated successfully.';
  }

  Future<void> logout({bool allSessions = false}) async {
    final tokens = await loadStoredTokens();
    try {
      if (tokens != null || kIsWeb) {
        await _requestJson(
          'POST',
          '/auth/logout',
          body: <String, dynamic>{
            if (tokens != null) 'refresh_token': tokens.refreshToken,
            'all_sessions': allSessions,
          },
          authenticated: true,
          retryOnUnauthorized: false,
        );
      }
    } catch (_) {
      // Always clear local credentials even if the server cannot be reached.
    } finally {
      await clearTokens();
    }
  }

  // ---------------------------------------------------------------------------
  // Invitations
  // ---------------------------------------------------------------------------

  Future<InvitationVerification> verifyInvitation({
    required String token,
  }) async {
    final data = await _requestJson(
      'POST',
      '/invitations/verify',
      body: <String, dynamic>{'token': token.trim()},
      authenticated: false,
    );
    return InvitationVerification.fromJson(data);
  }

  Future<InvitationAcceptResult> acceptInvitation({
    required String token,
    String? contactEmail,
    String? contactPhone,
    String? fullName,
    String? password,
  }) async {
    final payload = <String, dynamic>{'token': token.trim()};
    if (contactEmail != null && contactEmail.trim().isNotEmpty) {
      payload['contact_email'] = contactEmail.trim();
    }
    if (contactPhone != null && contactPhone.trim().isNotEmpty) {
      payload['contact_phone'] = contactPhone.trim();
    }
    if (fullName != null && fullName.trim().isNotEmpty) {
      payload['full_name'] = fullName.trim();
    }
    if (password != null && password.isNotEmpty) {
      payload['password'] = password;
    }
    final data = await _requestJson(
      'POST',
      '/invitations/accept',
      body: payload,
      authenticated: false,
    );
    return InvitationAcceptResult.fromJson(data);
  }

  Future<Map<String, dynamic>> createInvitation({
    required String institutionId,
    required String invitedRole,
    required String targetName,
    String? targetEmail,
    String? targetPhone,
    List<String> assignedClusterIds = const <String>[],
    bool canManageStudents = false,
  }) async {
    final payload = <String, dynamic>{
      'institution_id': institutionId,
      'invited_role': invitedRole,
      'target_name': targetName.trim(),
      'assigned_cluster_ids': assignedClusterIds,
      'can_manage_students': canManageStudents,
    };
    if (targetEmail != null && targetEmail.trim().isNotEmpty) {
      payload['target_email'] = targetEmail.trim();
    }
    if (targetPhone != null && targetPhone.trim().isNotEmpty) {
      payload['target_phone'] = targetPhone.trim();
    }
    return _requestJson('POST', '/invitations', body: payload);
  }

  // ---------------------------------------------------------------------------
  // User Account & Permissions
  // ---------------------------------------------------------------------------

  Future<UserProfile> getMe() async {
    final data = await _requestJson('GET', '/users/me');
    return UserProfile.fromJson(data);
  }

  Future<UserPermissions> getMyPermissions() async {
    final data = await _requestJson('GET', '/users/me/permissions');
    return UserPermissions.fromJson(data);
  }

  Future<AuthIdentitySummary> linkGoogle({required String idToken}) async {
    final data = await _requestJson(
      'POST',
      '/users/me/link-google',
      body: <String, dynamic>{'id_token': idToken},
    );
    return AuthIdentitySummary.fromJson(data);
  }

  Future<String> requestLinkEmail({required String email}) async {
    final data = await _requestJson(
      'POST',
      '/users/me/link-email',
      body: <String, dynamic>{'email': email.trim()},
    );
    return (data['message'] as String?) ?? 'Verification code sent.';
  }

  Future<String> confirmLinkEmail({
    required String email,
    required String code,
    String? password,
  }) async {
    final data = await _requestJson(
      'POST',
      '/users/me/link-email/confirm',
      body: <String, dynamic>{
        'email': email.trim(),
        'code': code.trim(),
        if (password != null && password.isNotEmpty) 'password': password,
      },
    );
    return (data['message'] as String?) ?? 'Email verified and linked.';
  }

  Future<String> requestLinkPhone({required String phone}) async {
    final data = await _requestJson(
      'POST',
      '/users/me/link-phone',
      body: <String, dynamic>{'phone': phone.trim()},
    );
    return (data['message'] as String?) ?? 'Verification code sent.';
  }

  Future<String> confirmLinkPhone({
    required String phone,
    required String code,
  }) async {
    final data = await _requestJson(
      'POST',
      '/users/me/link-phone/confirm',
      body: <String, dynamic>{
        'phone': phone.trim(),
        'code': code.trim(),
      },
    );
    return (data['message'] as String?) ?? 'Phone number verified and linked.';
  }

  Future<String> unlinkIdentity({required String identityId}) async {
    final data = await _requestJson(
      'DELETE',
      '/users/me/identities/$identityId',
    );
    return (data['message'] as String?) ?? 'Authentication method unlinked.';
  }

  // ---------------------------------------------------------------------------
  // Institution, Cluster, Teacher, Student & Device Endpoints
  // ---------------------------------------------------------------------------

  Future<InstitutionSummary> getInstitution(String institutionId) async {
    final data = await _requestJson('GET', '/institutions/$institutionId');
    return InstitutionSummary.fromJson(data);
  }

  Future<List<ClusterSummary>> listClusters(String institutionId) async {
    final list = await _requestJsonList('GET', '/institutions/$institutionId/clusters');
    return list
        .whereType<Map<String, dynamic>>()
        .map(ClusterSummary.fromJson)
        .toList(growable: false);
  }

  Future<ClusterSummary> createCluster({
    required String institutionId,
    required String name,
    String? description,
  }) async {
    final data = await _requestJson(
      'POST',
      '/institutions/$institutionId/clusters',
      body: <String, dynamic>{
        'name': name.trim(),
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
    return ClusterSummary.fromJson(data);
  }

  Future<ClusterSummary> updateCluster({
    required String institutionId,
    required String clusterId,
    String? name,
    String? description,
    bool? isActive,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name.trim();
    if (description != null) body['description'] = description.trim();
    if (isActive != null) body['is_active'] = isActive;
    final data = await _requestJson(
      'PATCH',
      '/institutions/$institutionId/clusters/$clusterId',
      body: body,
    );
    return ClusterSummary.fromJson(data);
  }

  Future<void> removeTeacherFromCluster({
    required String institutionId,
    required String clusterId,
    required String teacherProfileId,
  }) async {
    await _requestJson(
      'DELETE',
      '/institutions/$institutionId/clusters/$clusterId/teachers/$teacherProfileId',
    );
  }

  Future<BackendStudent> transferStudentCluster({
    required String institutionId,
    required String studentId,
    required String toClusterId,
    String? fromClusterId,
  }) async {
    final data = await _requestJson(
      'POST',
      '/institutions/$institutionId/students/$studentId/transfer-cluster',
      body: <String, dynamic>{
        'to_cluster_id': toClusterId,
        if (fromClusterId != null && fromClusterId.isNotEmpty)
          'from_cluster_id': fromClusterId,
      },
    );
    return BackendStudent.fromJson(data);
  }

  Future<List<BackendStudent>> listInstitutionStudents(
    String institutionId,
  ) async {
    final list = await _requestJsonList(
      'GET',
      '/institutions/$institutionId/students',
    );
    return list
        .whereType<Map<String, dynamic>>()
        .map(BackendStudent.fromJson)
        .toList(growable: false);
  }

  Future<List<BackendStudent>> listClusterStudents({
    required String institutionId,
    required String clusterId,
  }) async {
    final list = await _requestJsonList(
      'GET',
      '/institutions/$institutionId/clusters/$clusterId/students',
    );
    return list
        .whereType<Map<String, dynamic>>()
        .map(BackendStudent.fromJson)
        .toList(growable: false);
  }

  Future<BackendStudent> getStudent({
    required String institutionId,
    required String studentId,
  }) async {
    final data = await _requestJson(
      'GET',
      '/institutions/$institutionId/students/$studentId',
    );
    return BackendStudent.fromJson(data);
  }

  Future<BackendStudent> createStudent({
    required String institutionId,
    required String displayName,
    required String learningGrade,
    required String clusterId,
    Map<String, dynamic> accessibilityPreferences = const <String, dynamic>{},
  }) async {
    final data = await _requestJson(
      'POST',
      '/institutions/$institutionId/students',
      body: <String, dynamic>{
        'display_name': displayName.trim(),
        'learning_grade': learningGrade,
        'cluster_id': clusterId,
        'accessibility_preferences': accessibilityPreferences,
      },
    );
    return BackendStudent.fromJson(data);
  }

  Future<BackendStudent> updateStudent({
    required String institutionId,
    required String studentId,
    String? displayName,
    String? learningGrade,
    Map<String, dynamic>? accessibilityPreferences,
  }) async {
    final body = <String, dynamic>{};
    if (displayName != null) body['display_name'] = displayName.trim();
    if (learningGrade != null) body['learning_grade'] = learningGrade;
    if (accessibilityPreferences != null) {
      body['accessibility_preferences'] = accessibilityPreferences;
    }
    final data = await _requestJson(
      'PATCH',
      '/institutions/$institutionId/students/$studentId',
      body: body,
    );
    return BackendStudent.fromJson(data);
  }

  Future<List<TeacherSummary>> listTeachers(String institutionId) async {
    final list = await _requestJsonList(
      'GET',
      '/institutions/$institutionId/teachers',
    );
    return list
        .whereType<Map<String, dynamic>>()
        .map(TeacherSummary.fromJson)
        .toList(growable: false);
  }

  Future<void> assignTeacherToCluster({
    required String institutionId,
    required String teacherProfileId,
    required String clusterId,
    bool canManageStudents = false,
  }) async {
    await _requestJson(
      'POST',
      '/institutions/$institutionId/assign-teacher-cluster',
      body: <String, dynamic>{
        'teacher_profile_id': teacherProfileId,
        'cluster_id': clusterId,
        'can_manage_students': canManageStudents,
      },
    );
  }

  Future<void> assignStudentToCluster({
    required String institutionId,
    required String studentProfileId,
    required String clusterId,
  }) async {
    await _requestJson(
      'POST',
      '/institutions/$institutionId/assign-student-cluster',
      body: <String, dynamic>{
        'student_profile_id': studentProfileId,
        'cluster_id': clusterId,
      },
    );
  }

  Future<List<DeviceSummary>> listDevices(String institutionId) async {
    final list = await _requestJsonList(
      'GET',
      '/institutions/$institutionId/devices',
    );
    return list
        .whereType<Map<String, dynamic>>()
        .map(DeviceSummary.fromJson)
        .toList(growable: false);
  }

  Future<DevicePairResult> pairStudentDevice({
    required String institutionId,
    required String clusterId,
    required String studentProfileId,
    required String deviceName,
    required String devicePlatform,
  }) async {
    final data = await _requestJson(
      'POST',
      '/institutions/$institutionId/devices/pair',
      body: <String, dynamic>{
        'cluster_id': clusterId,
        'student_profile_id': studentProfileId,
        'device_name': deviceName.trim(),
        'device_platform': devicePlatform,
      },
    );
    return DevicePairResult.fromJson(data);
  }

  Future<void> revokeDevice({
    required String institutionId,
    required String deviceId,
  }) async {
    await _requestJson(
      'POST',
      '/institutions/$institutionId/devices/$deviceId/revoke',
    );
  }

  Future<List<InstitutionInvitation>> listInstitutionInvitations(
    String institutionId,
  ) async {
    final list = await _requestJsonList(
      'GET',
      '/institutions/$institutionId/invitations',
    );
    return list
        .whereType<Map<String, dynamic>>()
        .map(InstitutionInvitation.fromJson)
        .toList(growable: false);
  }

  Future<InstitutionInvitation> resendInstitutionInvitation({
    required String institutionId,
    required String invitationId,
  }) async {
    final data = await _requestJson(
      'POST',
      '/institutions/$institutionId/invitations/$invitationId/resend',
    );
    return InstitutionInvitation.fromJson(data);
  }

  Future<void> revokeInstitutionInvitation({
    required String institutionId,
    required String invitationId,
  }) async {
    await _requestJson(
      'POST',
      '/institutions/$institutionId/invitations/$invitationId/revoke',
    );
  }

  Future<void> updateTeacherStatus({
    required String institutionId,
    required String teacherProfileId,
    required bool isActive,
  }) async {
    await _requestJson(
      'PATCH',
      '/institutions/$institutionId/teachers/$teacherProfileId/status',
      body: <String, dynamic>{'is_active': isActive},
    );
  }

  Future<BackendStudent> updateStudentStatus({
    required String institutionId,
    required String studentId,
    required String status,
  }) async {
    final data = await _requestJson(
      'PATCH',
      '/institutions/$institutionId/students/$studentId/status',
      body: <String, dynamic>{'status': status},
    );
    return BackendStudent.fromJson(data);
  }

  // ---------------------------------------------------------------------------
  // Platform Admin Endpoints
  // ---------------------------------------------------------------------------

  Future<List<InstitutionSummary>> listPlatformInstitutions() async {
    final list = await _requestJsonList('GET', '/platform/institutions');
    return list
        .whereType<Map<String, dynamic>>()
        .map(InstitutionSummary.fromJson)
        .toList(growable: false);
  }

  Future<InstitutionSummary> createPlatformInstitution({
    required String name,
    required String code,
    String? contactEmail,
    String? contactPhone,
    String? address,
  }) async {
    final data = await _requestJson(
      'POST',
      '/platform/institutions',
      body: <String, dynamic>{
        'name': name.trim(),
        'code': code.trim(),
        if (contactEmail != null && contactEmail.trim().isNotEmpty)
          'contact_email': contactEmail.trim(),
        if (contactPhone != null && contactPhone.trim().isNotEmpty)
          'contact_phone': contactPhone.trim(),
        if (address != null && address.trim().isNotEmpty)
          'address': address.trim(),
      },
    );
    return InstitutionSummary.fromJson(data);
  }

  Future<InstitutionSummary> updatePlatformInstitution({
    required String institutionId,
    String? name,
    String? contactEmail,
    String? contactPhone,
    String? address,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name.trim();
    if (contactEmail != null) {
      body['contact_email'] =
          contactEmail.trim().isEmpty ? null : contactEmail.trim();
    }
    if (contactPhone != null) {
      body['contact_phone'] =
          contactPhone.trim().isEmpty ? null : contactPhone.trim();
    }
    if (address != null) {
      body['address'] = address.trim().isEmpty ? null : address.trim();
    }
    final data = await _requestJson(
      'PATCH',
      '/platform/institutions/$institutionId',
      body: body,
    );
    return InstitutionSummary.fromJson(data);
  }

  Future<InstitutionSummary> verifyPlatformInstitution(
    String institutionId,
  ) async {
    final data = await _requestJson(
      'POST',
      '/platform/institutions/$institutionId/verify',
    );
    return InstitutionSummary.fromJson(data);
  }

  Future<InstitutionSummary> updatePlatformInstitutionStatus({
    required String institutionId,
    required String status,
  }) async {
    final data = await _requestJson(
      'PATCH',
      '/platform/institutions/$institutionId/status',
      body: <String, dynamic>{'status': status},
    );
    return InstitutionSummary.fromJson(data);
  }

  Future<List<InstitutionInvitation>> listPlatformInstitutionInvitations(
    String institutionId,
  ) async {
    final list = await _requestJsonList(
      'GET',
      '/platform/institutions/$institutionId/invitations',
    );
    return list
        .whereType<Map<String, dynamic>>()
        .map(InstitutionInvitation.fromJson)
        .toList(growable: false);
  }

  Future<InstitutionInvitation> resendPlatformInstitutionInvitation({
    required String institutionId,
    required String invitationId,
  }) async {
    final data = await _requestJson(
      'POST',
      '/platform/institutions/$institutionId/invitations/$invitationId/resend',
    );
    return InstitutionInvitation.fromJson(data);
  }

  Future<void> revokePlatformInstitutionInvitation({
    required String institutionId,
    required String invitationId,
  }) async {
    await _requestJson(
      'POST',
      '/platform/institutions/$institutionId/invitations/$invitationId/revoke',
    );
  }

  Future<InstitutionRegistrationSummary> submitInstitutionRegistration({
    required String institutionName,
    required String contactEmail,
    required String adminName,
    required String adminEmail,
    String? institutionCode,
    String? address,
    String? contactPhone,
  }) async {
    final data = await _requestJson(
      'POST',
      '/institution-registrations',
      authenticated: false,
      body: <String, dynamic>{
        'institution_name': institutionName.trim(),
        'contact_email': contactEmail.trim(),
        'admin_name': adminName.trim(),
        'admin_email': adminEmail.trim(),
        if (institutionCode != null && institutionCode.trim().isNotEmpty)
          'institution_code': institutionCode.trim(),
        if (address != null && address.trim().isNotEmpty)
          'address': address.trim(),
        if (contactPhone != null && contactPhone.trim().isNotEmpty)
          'contact_phone': contactPhone.trim(),
      },
    );
    return InstitutionRegistrationSummary.fromJson(data);
  }

  Future<List<InstitutionRegistrationSummary>>
  listPlatformInstitutionRegistrations({String? status}) async {
    final path = (status != null && status.trim().isNotEmpty)
        ? '/platform/institution-registrations?status=${Uri.encodeQueryComponent(status.trim())}'
        : '/platform/institution-registrations';
    final list = await _requestJsonList('GET', path);
    return list
        .whereType<Map<String, dynamic>>()
        .map(InstitutionRegistrationSummary.fromJson)
        .toList(growable: false);
  }

  Future<InstitutionRegistrationSummary> approvePlatformInstitutionRegistration(
    String registrationId, {
    String? institutionCode,
  }) async {
    final data = await _requestJson(
      'POST',
      '/platform/institution-registrations/$registrationId/approve',
      body: <String, dynamic>{
        if (institutionCode != null && institutionCode.trim().isNotEmpty)
          'institution_code': institutionCode.trim(),
      },
    );
    return InstitutionRegistrationSummary.fromJson(data);
  }

  Future<InstitutionRegistrationSummary> rejectPlatformInstitutionRegistration({
    required String registrationId,
    required String reason,
  }) async {
    final data = await _requestJson(
      'POST',
      '/platform/institution-registrations/$registrationId/reject',
      body: <String, dynamic>{'reason': reason.trim()},
    );
    return InstitutionRegistrationSummary.fromJson(data);
  }

  // ---------------------------------------------------------------------------
  // Practice Assignment Endpoints (Institution & Cluster Scoped)
  // ---------------------------------------------------------------------------

  Future<List<PracticeAssignmentItem>> listPracticeAssignments(
    String institutionId, {
    String? studentId,
  }) async {
    final path = (studentId != null && studentId.trim().isNotEmpty)
        ? '/institutions/$institutionId/practice-assignments?student_id=${Uri.encodeQueryComponent(studentId.trim())}'
        : '/institutions/$institutionId/practice-assignments';
    final list = await _requestJsonList('GET', path);
    return list
        .whereType<Map<String, dynamic>>()
        .map(PracticeAssignmentItem.fromJson)
        .toList(growable: false);
  }

  Future<PracticeAssignmentItem> createPracticeAssignment({
    required String institutionId,
    required String studentProfileId,
    required String learningGrade,
    required String topic,
    required String activityTitle,
    String? clusterId,
    String? notes,
  }) async {
    final data = await _requestJson(
      'POST',
      '/institutions/$institutionId/practice-assignments',
      body: <String, dynamic>{
        'student_profile_id': studentProfileId,
        'learning_grade': learningGrade,
        'topic': topic,
        'activity_title': activityTitle,
        if (clusterId != null && clusterId.trim().isNotEmpty)
          'cluster_id': clusterId,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return PracticeAssignmentItem.fromJson(data);
  }

  Future<PracticeAssignmentItem> updatePracticeAssignment({
    required String institutionId,
    required String assignmentId,
    String? status,
    String? notes,
  }) async {
    final body = <String, dynamic>{};
    if (status != null) body['status'] = status;
    if (notes != null) body['notes'] = notes;
    final data = await _requestJson(
      'PATCH',
      '/institutions/$institutionId/practice-assignments/$assignmentId',
      body: body,
    );
    return PracticeAssignmentItem.fromJson(data);
  }

  // ---------------------------------------------------------------------------
  // Paired Student Device Endpoints (X-Device-Token; no student passwords)
  // ---------------------------------------------------------------------------

  Future<BackendStudent> getPairedStudentMe({
    required String deviceToken,
  }) async {
    final response = await _transport.send(
      method: 'GET',
      uri: config.buildUri('/students/me'),
      headers: <String, String>{
        'Accept': 'application/json',
        'X-Device-Token': deviceToken.trim(),
      },
      timeout: config.requestTimeout,
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return BackendStudent.fromJson(decoded);
      }
      throw const ApiException(
        message: 'Unexpected student profile response from Coiny server.',
        code: 'invalid_response',
      );
    }
    throw _parseApiError(response);
  }

  Future<BackendStudent> updatePairedStudent({
    required String deviceToken,
    required String studentId,
    Map<String, dynamic>? accessibilityPreferences,
    Map<String, dynamic>? progressSummary,
  }) async {
    final body = <String, dynamic>{};
    if (accessibilityPreferences != null) {
      body['accessibility_preferences'] = accessibilityPreferences;
    }
    if (progressSummary != null) {
      body['progress_summary'] = progressSummary;
    }
    final response = await _transport.send(
      method: 'PATCH',
      uri: config.buildUri('/students/$studentId'),
      headers: <String, String>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'X-Device-Token': deviceToken.trim(),
      },
      body: jsonEncode(body),
      timeout: config.requestTimeout,
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return BackendStudent.fromJson(decoded);
      }
      throw const ApiException(
        message: 'Unexpected student sync response from Coiny server.',
        code: 'invalid_response',
      );
    }
    throw _parseApiError(response);
  }

  // ---------------------------------------------------------------------------
  // Core Request & Token Rotation Logic
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> _requestJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    bool retryOnUnauthorized = true,
  }) async {
    final decoded = await _sendAndDecode(
      method,
      path,
      body: body,
      authenticated: authenticated,
      retryOnUnauthorized: retryOnUnauthorized,
    );
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw const ApiException(
      message: 'Unexpected response format from Coiny server.',
      code: 'invalid_response',
    );
  }

  Future<List<dynamic>> _requestJsonList(
    String method,
    String path, {
    bool authenticated = true,
    bool retryOnUnauthorized = true,
  }) async {
    final decoded = await _sendAndDecode(
      method,
      path,
      authenticated: authenticated,
      retryOnUnauthorized: retryOnUnauthorized,
    );
    if (decoded is List<dynamic>) {
      return decoded;
    }
    throw const ApiException(
      message: 'Unexpected list response format from Coiny server.',
      code: 'invalid_response',
    );
  }

  Future<dynamic> _sendAndDecode(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    bool retryOnUnauthorized = true,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
    };

    if (authenticated) {
      final tokens = await loadStoredTokens();
      if (tokens != null) {
        headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      } else if (!kIsWeb) {
        throw const ApiException(
          statusCode: 401,
          code: 'missing_token',
          message: 'Please sign in to continue.',
        );
      }
    }

    final response = await _transport.send(
      method: method,
      uri: config.buildUri(path),
      headers: headers,
      body: body != null ? jsonEncode(body) : null,
      timeout: config.requestTimeout,
    );

    if (response.statusCode == 401 && authenticated && retryOnUnauthorized) {
      final refreshed = await _attemptRefresh();
      if (refreshed) {
        return _sendAndDecode(
          method,
          path,
          body: body,
          authenticated: true,
          retryOnUnauthorized: false,
        );
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.trim().isEmpty) {
        return <String, dynamic>{};
      }
      return jsonDecode(response.body);
    }

    throw _parseApiError(response);
  }

  Future<bool> _attemptRefresh() async {
    if (_refreshInFlight != null) {
      return _refreshInFlight!;
    }
    final completer = Completer<bool>();
    _refreshInFlight = completer.future;

    try {
      final current = await loadStoredTokens();
      if (current == null && !kIsWeb) {
        completer.complete(false);
        return false;
      }

      final response = await _transport.send(
        method: 'POST',
        uri: config.buildUri('/auth/refresh'),
        headers: const <String, String>{
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(<String, dynamic>{
          if (current != null) 'refresh_token': current.refreshToken,
        }),
        timeout: config.requestTimeout,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final rotated = _parseTokenResponse(decoded);
          await saveTokens(rotated);
          completer.complete(true);
          return true;
        }
      }

      final err = _parseApiError(response);
      await clearTokens();
      onSessionInvalidated?.call(err.message);
      completer.complete(false);
      return false;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _refreshInFlight = null;
    }
  }

  StoredSessionTokens _parseTokenResponse(Map<String, dynamic> data) {
    final tokens = StoredSessionTokens.fromJson(data);
    if (tokens == null) {
      throw const ApiException(
        message: 'Server returned an incomplete authentication session.',
        code: 'invalid_token_response',
      );
    }
    return tokens;
  }

  ApiException _parseApiError(HttpTransportResponse response) {
    var code = 'api_error';
    String? rawMessage;
    final retryAfter = int.tryParse(response.headers['retry-after'] ?? '');

    if (response.body.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final errorObj = decoded['error'];
          if (errorObj is Map<String, dynamic>) {
            code = (errorObj['code'] as String?) ?? code;
            rawMessage = errorObj['message'] as String?;
          } else if (decoded['detail'] is String) {
            rawMessage = decoded['detail'] as String;
          } else if (decoded['detail'] is List &&
              (decoded['detail'] as List).isNotEmpty) {
            final first = (decoded['detail'] as List).first;
            if (first is Map<String, dynamic> && first['msg'] is String) {
              code = 'validation_error';
              rawMessage = first['msg'] as String;
            }
          }
        }
      } catch (_) {
        // Keep fallback error message if response body is not JSON.
      }
    }

    final friendlyMessage = _friendlyErrorMessage(
      statusCode: response.statusCode,
      code: code,
      serverMessage: rawMessage,
    );

    return ApiException(
      statusCode: response.statusCode,
      code: code,
      message: friendlyMessage,
      retryAfterSeconds: retryAfter,
    );
  }

  String _friendlyErrorMessage({
    required int statusCode,
    required String code,
    String? serverMessage,
  }) {
    if (code == 'csrf_validation_failed') {
      return 'Your browser security check expired. Please refresh the page and try again.';
    }
    if (code == 'rate_limit_exceeded' || statusCode == 429) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    if (statusCode >= 500) {
      return 'Something went wrong on the Coiny server. Please try again in a moment.';
    }
    final cleaned = serverMessage?.trim();
    if (cleaned != null && cleaned.isNotEmpty) {
      return cleaned;
    }
    return switch (statusCode) {
      401 => 'Your session has expired. Please sign in again.',
      403 => 'You do not have permission to perform this action.',
      404 => 'The requested record could not be found.',
      409 => 'This record already exists.',
      422 => 'Please check the entered details and try again.',
      _ => 'Unable to complete your request right now. Please try again.',
    };
  }
}
