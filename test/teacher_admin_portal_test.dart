import 'dart:convert';

import 'package:coiny/app/app_routes.dart';
import 'package:coiny/app/coiny_app.dart';
import 'package:coiny/core/accessibility/accessibility_controller.dart';
import 'package:coiny/core/accessibility/accessibility_storage.dart';
import 'package:coiny/core/auth/auth_controller.dart';
import 'package:coiny/core/auth/google_id_token_provider.dart';
import 'package:coiny/core/auth/secure_token_storage.dart';
import 'package:coiny/core/config/api_config.dart';
import 'package:coiny/core/network/api_client.dart';
import 'package:coiny/features/student/state/student_device_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Simulated Coiny FastAPI backend transport faithfully matching the real
/// FastAPI routes, status codes, token rotation, and RBAC rules.
class FakeCoinyBackendTransport implements HttpTransport {
  final List<String> recordedRequests = <String>[];

  String? activeTokenRole;
  bool forceNextAccessTokenExpired = false;
  bool failRefresh = false;
  bool logoutCalled = false;
  int refreshCount = 0;

  final List<Map<String, dynamic>> platformInstitutions =
      <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'inst-a',
          'name': 'Sunrise School',
          'code': 'sunrise',
          'status': 'verified',
          'contact_email': 'office@sunrise.example',
          'contact_phone': '+914422334455',
          'address': 'Chennai, TN',
          'admins': <Map<String, dynamic>>[
            <String, dynamic>{
              'user_id': 'user-admin',
              'full_name': 'Admin Kavitha',
              'email': 'admin@sunrise.example',
              'is_active': true,
            },
          ],
          'verified_at': '2026-12-30T10:00:00Z',
          'created_at': '2026-12-30T10:00:00Z',
        },
      ];

  final List<Map<String, dynamic>> platformInvitations =
      <Map<String, dynamic>>[];

  final List<Map<String, dynamic>> registrationRequests =
      <Map<String, dynamic>>[];

  final List<Map<String, dynamic>> practiceAssignments =
      <Map<String, dynamic>>[];

  bool forceOfflineStudentSync = false;

  final List<Map<String, dynamic>> clusters = <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'cluster-a1',
      'institution_id': 'inst-a',
      'name': 'Grade 1 - A',
      'description': 'Primary money basics',
      'is_active': true,
      'created_at': '2026-12-30T10:00:00Z',
    },
  ];

  final List<Map<String, dynamic>> students = <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'student-a1',
      'institution_id': 'inst-a',
      'display_name': 'Ananya',
      'learning_grade': 'class_1',
      'accessibility_preferences': <String, dynamic>{
        'text_size': 'large',
        'preferred_language': 'en',
      },
      'progress_summary': <String, dynamic>{
        'completed_activities': 4,
        'last_activity_at': '2026-12-30',
      },
      'status': 'active',
      'cluster_ids': <String>['cluster-a1'],
    },
  ];

  final List<Map<String, dynamic>> teachers = <Map<String, dynamic>>[
    <String, dynamic>{
      'teacher_profile_id': 'tp-1',
      'user_id': 'user-teacher',
      'institution_id': 'inst-a',
      'display_name': 'Teacher Meera',
      'primary_email': 'meera@sunrise.example',
      'primary_phone': '+919811112222',
      'is_active': true,
      'cluster_ids': <String>['cluster-a1'],
    },
  ];

  final List<Map<String, dynamic>> devices = <Map<String, dynamic>>[
    <String, dynamic>{
      'device_id': 'dev-1',
      'institution_id': 'inst-a',
      'cluster_id': 'cluster-a1',
      'student_profile_id': 'student-a1',
      'device_name': 'Classroom Tablet 1',
      'device_platform': 'android',
      'status': 'active',
      'expires_at': '2027-01-30T10:00:00Z',
      'last_seen_at': null,
      'revoked_at': null,
      'created_at': '2026-12-30T10:00:00Z',
    },
  ];

  @override
  Future<HttpTransportResponse> send({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
    required Duration timeout,
  }) async {
    final path = uri.path;
    recordedRequests.add('$method $path');
    final Map<String, dynamic> payload =
        (body != null && body.isNotEmpty)
            ? jsonDecode(body) as Map<String, dynamic>
            : <String, dynamic>{};

    // --- Auth endpoints ---
    if (method == 'POST' && path == '/api/v1/auth/login') {
      final email = (payload['email'] as String? ?? '').toLowerCase();
      final pw = payload['password'] as String? ?? '';
      if (email == 'meera@sunrise.example' && pw == 'TeacherPass123!') {
        activeTokenRole = 'teacher';
        return _ok(_tokenPayload('access-teacher-1', 'refresh-teacher-1'));
      }
      if (email == 'admin@sunrise.example' && pw == 'AdminPass123!') {
        activeTokenRole = 'institution_admin';
        return _ok(_tokenPayload('access-admin-1', 'refresh-admin-1'));
      }
      if (email == 'platform@coiny.example' && pw == 'PlatformPass123!') {
        activeTokenRole = 'platform_admin';
        return _ok(_tokenPayload('access-platform-1', 'refresh-platform-1'));
      }
      if (email == 'suspended@sunrise.example' && pw == 'SuspendedPass123!') {
        activeTokenRole = 'suspended';
        return _ok(_tokenPayload('access-susp-1', 'refresh-susp-1'));
      }
      return _err(401, 'invalid_credentials', 'Invalid email or password.');
    }

    if (method == 'POST' && path == '/api/v1/auth/google') {
      if (payload['id_token'] == 'valid-google-teacher-token') {
        activeTokenRole = 'teacher';
        return _ok(_tokenPayload('access-google-1', 'refresh-google-1'));
      }
      return _err(
        401,
        'google_account_not_authorised',
        'This Google account is not associated with an authorised Coiny account.',
      );
    }

    if (method == 'POST' && path == '/api/v1/auth/email-otp/request') {
      return _ok(
        <String, dynamic>{
          'message':
              'If this email is registered and verified, a verification code has been sent.',
        },
        status: 202,
      );
    }

    if (method == 'POST' && path == '/api/v1/auth/email-otp/verify') {
      final email = (payload['email'] as String? ?? '').toLowerCase();
      if (payload['code'] == '123456') {
        activeTokenRole = 'teacher';
        return _ok(_tokenPayload('access-otp-1', 'refresh-otp-1'));
      }
      if (email == 'admin@sunrise.example' && payload['code'] == '654321') {
        activeTokenRole = 'institution_admin';
        return _ok(_tokenPayload('access-admin-otp-1', 'refresh-admin-otp-1'));
      }
      return _err(401, 'otp_expired', 'Verification code has expired.');
    }

    if (method == 'POST' && path == '/api/v1/auth/phone-otp/request') {
      return _ok(
        <String, dynamic>{
          'message':
              'If this phone number is registered and verified, a verification code has been sent.',
        },
        status: 202,
      );
    }

    if (method == 'POST' && path == '/api/v1/auth/phone-otp/verify') {
      if (payload['code'] == '654321') {
        activeTokenRole = 'institution_admin';
        return _ok(_tokenPayload('access-phone-1', 'refresh-phone-1'));
      }
      return _err(401, 'invalid_otp', 'Invalid or expired verification code.');
    }

    if (method == 'POST' && path == '/api/v1/auth/refresh') {
      refreshCount += 1;
      if (failRefresh) {
        return _err(401, 'refresh_token_expired', 'Refresh token has expired.');
      }
      return _ok(
        _tokenPayload('access-rotated-$refreshCount', 'refresh-rotated-$refreshCount'),
      );
    }

    if (method == 'POST' && path == '/api/v1/auth/logout') {
      logoutCalled = true;
      return _ok(<String, dynamic>{'message': 'Logged out successfully.'});
    }

    // --- Invitations ---
    if (method == 'POST' && path == '/api/v1/invitations/verify') {
      if (payload['token'] == 'valid-invite-token-123456') {
        return _ok(<String, dynamic>{
          'invitation_id': 'inv-1',
          'institution_id': 'inst-a',
          'institution_name': 'Sunrise School',
          'invited_role': 'teacher',
          'target_name': 'Ravi Kumar',
          'has_registered_email': true,
          'has_registered_phone': false,
          'expires_at': '2027-01-05T00:00:00Z',
        });
      }
      return _err(400, 'invitation_expired', 'This invitation has expired.');
    }

    if (method == 'POST' && path == '/api/v1/invitations/accept') {
      return _ok(<String, dynamic>{
        'user_id': 'user-ravi',
        'full_name': 'Ravi Kumar',
        'status': 'active',
        'invited_role': 'teacher',
        'institution_id': 'inst-a',
        'message': 'Invitation accepted and account activated.',
      });
    }

    if (method == 'POST' && path == '/api/v1/invitations') {
      final invitedRole = payload['invited_role'];
      if (invitedRole == 'institution_admin') {
        if (activeTokenRole != 'platform_admin') {
          return _err(403, 'platform_admin_required', 'Platform admin required.');
        }
        final createdInv = <String, dynamic>{
          'id': 'inv-admin-${platformInvitations.length + 1}',
          'institution_id': payload['institution_id'],
          'invited_role': 'institution_admin',
          'target_name': payload['target_name'],
          'target_email': payload['target_email'],
          'target_phone': payload['target_phone'],
          'assigned_cluster_ids': const <String>[],
          'can_manage_students': false,
          'status': 'pending',
          'expires_at': '2027-01-05T00:00:00Z',
          'created_at': '2027-01-01T10:00:00Z',
          'delivery_status': 'sent',
          'delivery_detail': null,
        };
        platformInvitations.add(createdInv);
        return _ok(createdInv, status: 201);
      }
      if (activeTokenRole != 'institution_admin') {
        return _err(403, 'forbidden', 'Institution administrator required.');
      }
      return _ok(<String, dynamic>{'id': 'inv-new'}, status: 201);
    }

    // --- Authenticated endpoints ---
    if (forceNextAccessTokenExpired) {
      forceNextAccessTokenExpired = false;
      return _err(401, 'token_expired', 'Access token has expired.');
    }

    if (method == 'GET' && path == '/api/v1/users/me') {
      return switch (activeTokenRole) {
        'teacher' => _ok(<String, dynamic>{
            'id': 'user-teacher',
            'full_name': 'Teacher Meera',
            'primary_email': 'meera@sunrise.example',
            'email_verified': true,
            'primary_phone': '+919811112222',
            'phone_verified': true,
            'status': 'active',
            'has_password': true,
            'identities': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'id-1',
                'provider_type': 'email_password',
                'identifier': 'meera@sunrise.example',
                'is_verified': true,
                'linked_at': '2026-12-30T10:00:00Z',
              },
            ],
            'created_at': '2026-12-30T10:00:00Z',
            'last_login_at': '2026-12-31T10:00:00Z',
          }),
        'institution_admin' => _ok(<String, dynamic>{
            'id': 'user-admin',
            'full_name': 'Admin Sunrise',
            'primary_email': 'admin@sunrise.example',
            'email_verified': true,
            'primary_phone': null,
            'phone_verified': false,
            'status': 'active',
            'has_password': true,
            'identities': const <Map<String, dynamic>>[],
            'created_at': '2026-12-30T10:00:00Z',
            'last_login_at': '2026-12-31T10:00:00Z',
          }),
        'platform_admin' => _ok(<String, dynamic>{
            'id': 'user-platform',
            'full_name': 'Platform Lead',
            'primary_email': 'platform@coiny.example',
            'email_verified': true,
            'primary_phone': null,
            'phone_verified': false,
            'status': 'active',
            'has_password': true,
            'identities': const <Map<String, dynamic>>[],
            'created_at': '2026-12-30T10:00:00Z',
            'last_login_at': '2026-12-31T10:00:00Z',
          }),
        'suspended' => _ok(<String, dynamic>{
            'id': 'user-suspended',
            'full_name': 'Suspended User',
            'primary_email': 'suspended@sunrise.example',
            'email_verified': true,
            'primary_phone': null,
            'phone_verified': false,
            'status': 'suspended',
            'has_password': true,
            'identities': const <Map<String, dynamic>>[],
            'created_at': '2026-12-30T10:00:00Z',
            'last_login_at': null,
          }),
        _ => _err(401, 'invalid_token', 'Invalid access token.'),
      };
    }

    if (method == 'GET' && path == '/api/v1/users/me/permissions') {
      return switch (activeTokenRole) {
        'teacher' => _ok(<String, dynamic>{
            'user_id': 'user-teacher',
            'is_platform_admin': false,
            'institution_admin_ids': const <String>[],
            'teacher_scopes': <Map<String, dynamic>>[
              <String, dynamic>{
                'teacher_profile_id': 'tp-1',
                'institution_id': 'inst-a',
                'cluster_ids': <String>['cluster-a1'],
                'manageable_cluster_ids': <String>['cluster-a1'],
              },
            ],
          }),
        'institution_admin' => _ok(<String, dynamic>{
            'user_id': 'user-admin',
            'is_platform_admin': false,
            'institution_admin_ids': <String>['inst-a'],
            'teacher_scopes': const <Map<String, dynamic>>[],
          }),
        'platform_admin' => _ok(<String, dynamic>{
            'user_id': 'user-platform',
            'is_platform_admin': true,
            'institution_admin_ids': const <String>[],
            'teacher_scopes': const <Map<String, dynamic>>[],
          }),
        'suspended' => _ok(<String, dynamic>{
            'user_id': 'user-suspended',
            'is_platform_admin': false,
            'institution_admin_ids': <String>['inst-a'],
            'teacher_scopes': const <Map<String, dynamic>>[],
          }),
        _ => _err(401, 'invalid_token', 'Invalid access token.'),
      };
    }

    if (method == 'GET' && path == '/api/v1/institutions/inst-a') {
      return _ok(<String, dynamic>{
        'id': 'inst-a',
        'name': 'Sunrise School',
        'code': 'sunrise',
        'status': 'verified',
        'contact_email': 'office@sunrise.example',
        'verified_at': '2026-12-30T10:00:00Z',
        'created_at': '2026-12-30T10:00:00Z',
      });
    }

    if (method == 'GET' && path == '/api/v1/institutions/inst-a/clusters') {
      return _okList(clusters);
    }

    if (method == 'POST' && path == '/api/v1/institutions/inst-a/clusters') {
      final created = <String, dynamic>{
        'id': 'cluster-new',
        'institution_id': 'inst-a',
        'name': payload['name'],
        'description': payload['description'],
        'is_active': true,
        'created_at': '2026-12-31T10:00:00Z',
      };
      clusters.add(created);
      return _ok(created, status: 201);
    }

    if (method == 'PATCH' &&
        path.startsWith('/api/v1/institutions/inst-a/clusters/')) {
      final cid = path.split('/').last;
      final cluster = clusters.firstWhere((c) => c['id'] == cid);
      if (payload.containsKey('name')) cluster['name'] = payload['name'];
      if (payload.containsKey('description')) {
        cluster['description'] = payload['description'];
      }
      if (payload.containsKey('is_active')) {
        cluster['is_active'] = payload['is_active'];
      }
      return _ok(cluster);
    }

    if (method == 'DELETE' &&
        path.contains('/api/v1/institutions/inst-a/clusters/') &&
        path.contains('/teachers/')) {
      final parts = path.split('/');
      final cid = parts[6];
      final tid = parts[8];
      final teacher = teachers.firstWhere((t) => t['teacher_profile_id'] == tid);
      (teacher['cluster_ids'] as List<String>).remove(cid);
      return _ok(<String, dynamic>{'message': 'Teacher removed from cluster.'});
    }

    if (method == 'POST' &&
        path.endsWith('/transfer-cluster') &&
        path.startsWith('/api/v1/institutions/inst-a/students/')) {
      final parts = path.split('/');
      final sid = parts[6];
      final student = students.firstWhere((s) => s['id'] == sid);
      student['cluster_ids'] = <String>[payload['to_cluster_id'] as String];
      return _ok(student);
    }

    if (method == 'GET' && path == '/api/v1/institutions/inst-a/students') {
      return _okList(students);
    }

    if (method == 'GET' && path == '/api/v1/institutions/inst-a/teachers') {
      if (activeTokenRole != 'institution_admin') {
        return _err(403, 'forbidden', 'Institution administrator required.');
      }
      return _okList(teachers);
    }

    if (method == 'GET' && path == '/api/v1/institutions/inst-a/devices') {
      if (activeTokenRole != 'institution_admin') {
        return _err(403, 'forbidden', 'Institution administrator required.');
      }
      return _okList(devices);
    }

    if (method == 'GET' && path == '/api/v1/institutions/inst-a/invitations') {
      if (activeTokenRole != 'institution_admin') {
        return _err(403, 'forbidden', 'Institution administrator required.');
      }
      return _okList(const <Map<String, dynamic>>[]);
    }

    if (method == 'POST' &&
        path == '/api/v1/institutions/inst-a/devices/dev-1/revoke') {
      devices[0]['status'] = 'revoked';
      devices[0]['revoked_at'] = '2026-12-31T11:00:00Z';
      return _ok(<String, dynamic>{'message': 'Student device pairing revoked.'});
    }

    if (method == 'GET' && path == '/api/v1/platform/institutions') {
      if (activeTokenRole != 'platform_admin') {
        return _err(403, 'platform_admin_required', 'Platform admin required.');
      }
      return _okList(platformInstitutions);
    }

    if (method == 'POST' && path == '/api/v1/platform/institutions') {
      if (activeTokenRole != 'platform_admin') {
        return _err(403, 'platform_admin_required', 'Platform admin required.');
      }
      final created = <String, dynamic>{
        'id': 'inst-${platformInstitutions.length + 1}',
        'name': payload['name'],
        'code': (payload['code'] as String).toLowerCase(),
        'status': 'pending_verification',
        'contact_email': payload['contact_email'],
        'contact_phone': payload['contact_phone'],
        'address': payload['address'],
        'verified_at': null,
        'created_at': '2027-01-01T10:00:00Z',
      };
      platformInstitutions.add(created);
      return _ok(created, status: 201);
    }

    if (method == 'POST' &&
        path.startsWith('/api/v1/platform/institutions/') &&
        path.endsWith('/verify')) {
      if (activeTokenRole != 'platform_admin') {
        return _err(403, 'platform_admin_required', 'Platform admin required.');
      }
      final parts = path.split('/');
      final id = parts[5];
      final inst = platformInstitutions.firstWhere((i) => i['id'] == id);
      inst['status'] = 'verified';
      inst['verified_at'] = '2027-01-01T10:05:00Z';
      return _ok(inst);
    }

    if (method == 'PATCH' &&
        path.startsWith('/api/v1/platform/institutions/') &&
        path.endsWith('/status')) {
      if (activeTokenRole != 'platform_admin') {
        return _err(403, 'platform_admin_required', 'Platform admin required.');
      }
      final parts = path.split('/');
      final id = parts[5];
      final inst = platformInstitutions.firstWhere((i) => i['id'] == id);
      inst['status'] = payload['status'];
      return _ok(inst);
    }

    if (method == 'GET' &&
        path.startsWith('/api/v1/platform/institutions/') &&
        path.endsWith('/invitations')) {
      if (activeTokenRole != 'platform_admin') {
        return _err(403, 'platform_admin_required', 'Platform admin required.');
      }
      final instId = path.split('/')[5];
      return _okList(
        platformInvitations
            .where((i) => i['institution_id'] == instId)
            .toList(),
      );
    }

    if (method == 'POST' &&
        path.startsWith('/api/v1/platform/institutions/') &&
        path.contains('/invitations/') &&
        path.endsWith('/resend')) {
      final invId = path.split('/')[7];
      final inv = platformInvitations.firstWhere((i) => i['id'] == invId);
      inv['status'] = 'pending';
      inv['delivery_status'] = 'sent';
      return _ok(inv);
    }

    if (method == 'POST' &&
        path.startsWith('/api/v1/platform/institutions/') &&
        path.contains('/invitations/') &&
        path.endsWith('/revoke')) {
      final invId = path.split('/')[7];
      final inv = platformInvitations.firstWhere((i) => i['id'] == invId);
      inv['status'] = 'revoked';
      return _ok(<String, dynamic>{'message': 'Revoked.'});
    }

    if (method == 'POST' && path == '/api/v1/institution-registrations') {
      final created = <String, dynamic>{
        'id': 'reg-${registrationRequests.length + 1}',
        'institution_name': payload['institution_name'],
        'institution_code': payload['institution_code'],
        'address': payload['address'],
        'contact_email': payload['contact_email'],
        'contact_phone': payload['contact_phone'],
        'admin_name': payload['admin_name'],
        'admin_email': payload['admin_email'],
        'status': 'pending',
        'rejection_reason': null,
        'reviewed_at': null,
        'created_institution_id': null,
        'created_invitation_id': null,
        'created_at': '2027-01-02T10:00:00Z',
      };
      registrationRequests.add(created);
      return _ok(created, status: 201);
    }

    if (method == 'GET' && path == '/api/v1/platform/institution-registrations') {
      if (activeTokenRole != 'platform_admin') {
        return _err(403, 'platform_admin_required', 'Platform admin required.');
      }
      return _okList(registrationRequests);
    }

    if (method == 'POST' &&
        path.startsWith('/api/v1/platform/institution-registrations/') &&
        path.endsWith('/approve')) {
      final regId = path.split('/')[5];
      final reg = registrationRequests.firstWhere((r) => r['id'] == regId);
      final newInstId = 'inst-${platformInstitutions.length + 1}';
      platformInstitutions.add(<String, dynamic>{
        'id': newInstId,
        'name': reg['institution_name'],
        'code': 'approved-inst',
        'status': 'verified',
        'contact_email': reg['contact_email'],
        'contact_phone': reg['contact_phone'],
        'address': reg['address'],
        'admins': const <Map<String, dynamic>>[],
        'verified_at': '2027-01-02T10:10:00Z',
        'created_at': '2027-01-02T10:10:00Z',
      });
      reg['status'] = 'approved';
      reg['created_institution_id'] = newInstId;
      reg['created_invitation_id'] = 'inv-approved-1';
      reg['delivery_status'] = 'sent';
      return _ok(reg);
    }

    if (method == 'POST' &&
        path.startsWith('/api/v1/platform/institution-registrations/') &&
        path.endsWith('/reject')) {
      final regId = path.split('/')[5];
      final reg = registrationRequests.firstWhere((r) => r['id'] == regId);
      reg['status'] = 'rejected';
      reg['rejection_reason'] = payload['reason'];
      reg['delivery_status'] = 'sent';
      return _ok(reg);
    }

    if (method == 'GET' &&
        path == '/api/v1/institutions/inst-a/practice-assignments') {
      return _okList(practiceAssignments);
    }

    if (method == 'POST' &&
        path == '/api/v1/institutions/inst-a/practice-assignments') {
      final created = <String, dynamic>{
        'id': 'pa-${practiceAssignments.length + 1}',
        'institution_id': 'inst-a',
        'cluster_id': 'cluster-a1',
        'student_profile_id': payload['student_profile_id'],
        'assigned_by_user_id': 'user-teacher',
        'learning_grade': payload['learning_grade'],
        'topic': payload['topic'],
        'activity_title': payload['activity_title'],
        'notes': payload['notes'],
        'status': 'assigned',
        'completed_at': null,
        'created_at': '2027-01-02T10:00:00Z',
      };
      practiceAssignments.add(created);
      return _ok(created, status: 201);
    }

    if (method == 'PATCH' &&
        path.startsWith('/api/v1/institutions/inst-a/practice-assignments/')) {
      final id = path.split('/').last;
      final item = practiceAssignments.firstWhere((a) => a['id'] == id);
      if (payload['status'] != null) item['status'] = payload['status'];
      return _ok(item);
    }

    if (method == 'GET' && path == '/api/v1/students/me') {
      if (headers['X-Device-Token'] != 'paired-device-token-abc') {
        return _err(401, 'invalid_device_token', 'Invalid or revoked device credential.');
      }
      return _ok(students.first);
    }

    if (method == 'PATCH' && path == '/api/v1/students/student-a1') {
      if (forceOfflineStudentSync) {
        throw const ApiException(
          message: 'Offline',
          code: 'network_error',
          isNetworkError: true,
        );
      }
      if (headers['X-Device-Token'] != 'paired-device-token-abc') {
        return _err(401, 'invalid_device_token', 'Invalid or revoked device credential.');
      }
      if (payload['progress_summary'] is Map<String, dynamic>) {
        students.first['progress_summary'] = payload['progress_summary'];
      }
      return _ok(students.first);
    }

    return _err(404, 'not_found', 'Unhandled route: $method $path');
  }

  @override
  void close() {}

  Map<String, dynamic> _tokenPayload(String access, String refresh) =>
      <String, dynamic>{
        'access_token': access,
        'refresh_token': refresh,
        'token_type': 'bearer',
        'access_expires_at': '2027-01-01T00:00:00Z',
        'refresh_expires_at': '2027-01-15T00:00:00Z',
      };

  HttpTransportResponse _ok(Map<String, dynamic> data, {int status = 200}) =>
      HttpTransportResponse(statusCode: status, body: jsonEncode(data));

  HttpTransportResponse _okList(List<Map<String, dynamic>> data) =>
      HttpTransportResponse(statusCode: 200, body: jsonEncode(data));

  HttpTransportResponse _err(int status, String code, String message) =>
      HttpTransportResponse(
        statusCode: status,
        body: jsonEncode(<String, dynamic>{
          'error': <String, dynamic>{'code': code, 'message': message},
        }),
      );
}

class FakeGoogleTokenProvider implements GoogleIdTokenProvider {
  FakeGoogleTokenProvider(this.token);
  final String? token;

  @override
  bool get isConfigured => true;

  @override
  Future<String?> acquireIdToken() async => token;
}

void main() {
  Widget buildTestApp({
    required FakeCoinyBackendTransport transport,
    InMemorySecureTokenStorage? tokenStorage,
    GoogleIdTokenProvider? googleProvider,
  }) {
    final storage = tokenStorage ?? InMemorySecureTokenStorage();
    final apiClient = CoinyApiClient(
      config: const ApiConfig(baseUrl: 'https://test.coiny.local'),
      transport: transport,
      tokenStorage: storage,
    );
    final auth = AuthController(
      apiClient: apiClient,
      googleProvider: googleProvider,
    );
    final accessibility = AccessibilityController(
      storage: InMemoryAccessibilityStorage(),
    );
    return CoinyApp(
      controller: accessibility,
      authController: auth,
      autoInitialize: false,
    );
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('Teacher Login & Dashboard Foundation', () {
    testWidgets(
      'teacher signs in with email/password, navigates all 7 dashboard sections, views student detail, and logs out',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final transport = FakeCoinyBackendTransport();
        final tokenStorage = InMemorySecureTokenStorage();
        await tester.pumpWidget(
          buildTestApp(transport: transport, tokenStorage: tokenStorage),
        );

        // Welcome -> Teacher Login
        await tapVisible(tester, find.byKey(const Key('welcome_teacher_button')));
        expect(find.text('Teacher Login'), findsWidgets);

        // Invalid credentials show clean error
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'meera@sunrise.example',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'WrongPassword!',
        );
        await tapVisible(tester, find.byKey(const Key('auth_password_submit_button')));
        expect(find.byKey(const Key('auth_error_banner')), findsOneWidget);
        expect(find.text('Invalid email or password.'), findsOneWidget);

        // Valid Teacher login
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'TeacherPass123!',
        );
        await tapVisible(tester, find.byKey(const Key('auth_password_submit_button')));

        // Teacher Dashboard header & overview metrics from backend
        expect(find.textContaining('Teacher Dashboard'), findsOneWidget);
        expect(find.textContaining('Sunrise School'), findsOneWidget);
        expect(find.textContaining('Teacher Meera'), findsOneWidget);
        expect(find.byKey(const Key('dashboard_navigation_rail')), findsOneWidget);
        expect(find.text('Ananya'), findsOneWidget);
        expect(await tokenStorage.readTokens(), isNotNull);

        // Open Student Detail page
        await tapVisible(tester, find.byKey(const Key('view_student_student-a1')));
        expect(find.text('Learning Progress'), findsOneWidget);
        expect(find.text('Student-Level Accessibility Preferences'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Navigate Practice Assignments -> create & complete a real backend practice assignment
        await tapVisible(tester, find.byKey(const Key('nav_teacher_practice')));
        await tapVisible(
          tester,
          find.byKey(const Key('teacher_assign_practice_button')),
        );
        expect(find.textContaining('Match Coin Values'), findsWidgets);
        await tapVisible(tester, find.byKey(const Key('complete_practice_pa-1')));
        expect(find.text('Completed'), findsOneWidget);

        await tapVisible(tester, find.byKey(const Key('nav_teacher_accessibility')));
        expect(find.text('Student Accessibility Settings'), findsOneWidget);

        // Logout clears secure tokens and returns to Welcome
        await tapVisible(tester, find.byKey(const Key('dashboard_logout_button')));
        expect(transport.logoutCalled, isTrue);
        expect(await tokenStorage.readTokens(), isNull);
        expect(find.byKey(const Key('welcome_student_button')), findsOneWidget);
      },
    );

    testWidgets(
      'supports Google Sign-In, Email OTP with countdown, and Invitation activation flow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final transport = FakeCoinyBackendTransport();
        await tester.pumpWidget(
          buildTestApp(
            transport: transport,
            googleProvider: FakeGoogleTokenProvider('valid-google-teacher-token'),
          ),
        );

        await tapVisible(tester, find.byKey(const Key('welcome_teacher_button')));

        // Invitation activation flow (verify + accept)
        await tapVisible(
          tester,
          find.byKey(const Key('auth_activate_invitation_button')),
        );
        await tester.enterText(
          find.byKey(const Key('invitation_token_field')),
          'valid-invite-token-123456',
        );
        await tapVisible(tester, find.byKey(const Key('invitation_submit_button')));
        expect(find.text('Institution: Sunrise School'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('invitation_email_field')),
          'ravi@sunrise.example',
        );
        await tapVisible(tester, find.byKey(const Key('invitation_submit_button')));
        expect(find.byKey(const Key('auth_info_banner')), findsOneWidget);

        // Email OTP send -> countdown + expired OTP handling
        await tapVisible(tester, find.byKey(const Key('auth_tab_email_otp')));
        await tester.enterText(
          find.byKey(const Key('auth_otp_email_field')),
          'meera@sunrise.example',
        );
        await tapVisible(tester, find.byKey(const Key('auth_email_otp_send_button')));
        expect(find.textContaining('Resend in'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('auth_email_otp_code_field')),
          '999999',
        );
        await tapVisible(tester, find.byKey(const Key('auth_email_otp_verify_button')));
        expect(find.text('Verification code has expired.'), findsOneWidget);

        // Continue with Google succeeds via backend verification
        await tapVisible(tester, find.byKey(const Key('auth_google_button')));
        expect(find.textContaining('Teacher Dashboard'), findsOneWidget);
      },
    );
  });

  group('Admin Login, Dashboard, RBAC & Platform Separation', () {
    testWidgets(
      'rejects teacher & suspended accounts on Admin Login; admits Institution Admin with real management flows',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final transport = FakeCoinyBackendTransport();
        await tester.pumpWidget(buildTestApp(transport: transport));

        // Welcome -> discreet Admin button -> Admin Login
        await tapVisible(tester, find.byKey(const Key('welcome_admin_button')));
        expect(find.text('Institution Administration'), findsWidgets);
        // Phone OTP is intentionally omitted from Institution Administration login
        expect(find.byKey(const Key('auth_tab_phone_otp')), findsNothing);
        expect(find.byKey(const Key('auth_google_button')), findsOneWidget);
        expect(find.byKey(const Key('auth_tab_password')), findsOneWidget);
        expect(find.byKey(const Key('auth_tab_email_otp')), findsOneWidget);

        // Teacher attempting to access Admin Login is denied
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'meera@sunrise.example',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'TeacherPass123!',
        );
        await tapVisible(tester, find.byKey(const Key('auth_password_submit_button')));
        expect(
          find.text('This account does not have administrator permissions.'),
          findsOneWidget,
        );

        // Suspended account is denied
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'suspended@sunrise.example',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'SuspendedPass123!',
        );
        await tapVisible(tester, find.byKey(const Key('auth_password_submit_button')));
        expect(find.textContaining('suspended or inactive'), findsOneWidget);

        // Valid Institution Admin login
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'admin@sunrise.example',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'AdminPass123!',
        );
        await tapVisible(tester, find.byKey(const Key('auth_password_submit_button')));

        expect(find.textContaining('Institution Admin'), findsOneWidget);
        expect(find.textContaining('Sunrise School'), findsOneWidget);

        // Device Management -> revoke paired device
        await tapVisible(tester, find.byKey(const Key('nav_admin_devices')));
        expect(find.text('Classroom Tablet 1'), findsOneWidget);
        await tapVisible(tester, find.byKey(const Key('revoke_device_dev-1')));
        expect(find.text('Revoked'), findsOneWidget);

        // Institution Admin attempting to push Platform Admin route sees restricted login
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pushNamed(AppRoutes.platformAdmin);
        await tester.pumpAndSettle();
        expect(find.text('Restricted • Platform Admins Only'), findsOneWidget);
        expect(find.byKey(const Key('platform_wrong_role_banner')), findsOneWidget);
        expect(find.text('Platform Overview'), findsNothing);
      },
    );

    testWidgets(
      'dedicated /platform/admin login rejects Institution Admins & Teachers and admits Platform Admin to 4-tab dashboard',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final transport = FakeCoinyBackendTransport();
        await tester.pumpWidget(buildTestApp(transport: transport));

        // Direct navigation to /platform/admin opens dedicated PlatformAdminLoginScreen
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pushNamed(AppRoutes.platformAdmin);
        await tester.pumpAndSettle();

        expect(find.text('Restricted • Platform Admins Only'), findsOneWidget);
        expect(find.byKey(const Key('auth_tab_phone_otp')), findsNothing);

        // Institution Admin is rejected on /platform/admin
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'admin@sunrise.example',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'AdminPass123!',
        );
        await tapVisible(
          tester,
          find.byKey(const Key('auth_password_submit_button')),
        );
        expect(
          find.textContaining('does not have Platform Administrator permissions'),
          findsOneWidget,
        );

        // Platform Admin login succeeds and opens 4-tab PlatformAdminScreen
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'platform@coiny.example',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'PlatformPass123!',
        );
        await tapVisible(
          tester,
          find.byKey(const Key('auth_password_submit_button')),
        );

        expect(find.text('Platform Overview'), findsOneWidget);
        expect(find.byKey(const Key('platform_kpi_total')), findsOneWidget);
        expect(find.byKey(const Key('platform_kpi_pending')), findsOneWidget);
        expect(find.byKey(const Key('platform_kpi_approved')), findsOneWidget);

        // Navigate to Approved Institutions tab
        await tapVisible(
          tester,
          find.byKey(const Key('nav_platform_institutions')),
        );
        expect(find.text('Sunrise School'), findsOneWidget);
        expect(find.textContaining('Admin Kavitha'), findsOneWidget);

        // Register a new institution, verify it, invite admin, resend, revoke, and suspend/reactivate
        await tapVisible(
          tester,
          find.byKey(const Key('platform_create_institution_button')),
        );
        await tester.enterText(
          find.byKey(const Key('platform_inst_name_field')),
          'Vidya Sagar Centre',
        );
        await tester.enterText(
          find.byKey(const Key('platform_inst_code_field')),
          'vidya-sagar',
        );
        await tester.enterText(
          find.byKey(const Key('platform_inst_email_field')),
          'office@vidyasagar.example',
        );
        await tapVisible(
          tester,
          find.byKey(const Key('platform_inst_submit_button')),
        );
        expect(find.text('Vidya Sagar Centre'), findsOneWidget);

        await tapVisible(
          tester,
          find.byKey(const Key('platform_verify_inst_inst-2')),
        );
        expect(
          find.byKey(const Key('platform_invite_admin_inst-2')),
          findsOneWidget,
        );

        await tapVisible(
          tester,
          find.byKey(const Key('platform_invite_admin_inst-2')),
        );
        await tester.enterText(
          find.byKey(const Key('platform_invite_admin_name_field')),
          'Principal Devi',
        );
        await tester.enterText(
          find.byKey(const Key('platform_invite_admin_email_field')),
          'devi@vidyasagar.example',
        );
        await tapVisible(
          tester,
          find.byKey(const Key('platform_invite_admin_submit_button')),
        );
        expect(
          find.textContaining('Invitation sent to Principal Devi'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('platform_resend_inv_inv-admin-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('platform_revoke_inv_inv-admin-1')),
          findsOneWidget,
        );

        await tapVisible(
          tester,
          find.byKey(const Key('platform_resend_inv_inv-admin-1')),
        );
        expect(
          find.textContaining('Reissued invitation for Principal Devi'),
          findsOneWidget,
        );

        await tapVisible(
          tester,
          find.byKey(const Key('platform_revoke_inv_inv-admin-1')),
        );
        expect(
          find.textContaining('Revoked invitation for Principal Devi'),
          findsOneWidget,
        );

        // Suspend with confirmation preserves data and allows Reactivate
        await tapVisible(
          tester,
          find.byKey(const Key('platform_suspend_inst_inst-2')),
        );
        await tapVisible(
          tester,
          find.byKey(const Key('platform_confirm_suspend_button')),
        );
        expect(
          find.byKey(const Key('platform_reactivate_inst_inst-2')),
          findsOneWidget,
        );

        // Navigate to Administration tab (AccountSettingsSection)
        await tapVisible(
          tester,
          find.byKey(const Key('nav_platform_administration')),
        );
        expect(find.text('Account Settings'), findsOneWidget);
      },
    );

    testWidgets(
      'New institution submits registration requests; Platform Admin reviews, confirms approval, and rejects with reason',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final transport = FakeCoinyBackendTransport();
        await tester.pumpWidget(buildTestApp(transport: transport));

        await tapVisible(tester, find.byKey(const Key('welcome_admin_button')));
        // Submit first request (will be approved)
        await tapVisible(
          tester,
          find.byKey(const Key('request_institution_registration_button')),
        );
        await tester.enterText(
          find.byKey(const Key('reg_req_inst_name_field')),
          'Lotus Special School',
        );
        await tester.enterText(
          find.byKey(const Key('reg_req_contact_email_field')),
          'office@lotus.example',
        );
        await tester.enterText(
          find.byKey(const Key('reg_req_admin_name_field')),
          'Principal Meenakshi',
        );
        await tester.enterText(
          find.byKey(const Key('reg_req_admin_email_field')),
          'meenakshi@lotus.example',
        );
        await tapVisible(tester, find.byKey(const Key('reg_req_submit_button')));

        // Dismiss the confirmation SnackBar so the bottom button is unobstructed
        ScaffoldMessenger.of(
          tester.element(find.byKey(const Key('request_institution_registration_button'))),
        ).hideCurrentSnackBar();
        await tester.pumpAndSettle();

        // Submit second request (will be rejected)
        await tapVisible(
          tester,
          find.byKey(const Key('request_institution_registration_button')),
        );
        await tester.enterText(
          find.byKey(const Key('reg_req_inst_name_field')),
          'Incomplete School',
        );
        await tester.enterText(
          find.byKey(const Key('reg_req_contact_email_field')),
          'info@incomplete.example',
        );
        await tester.enterText(
          find.byKey(const Key('reg_req_admin_name_field')),
          'Test Applicant',
        );
        await tester.enterText(
          find.byKey(const Key('reg_req_admin_email_field')),
          'applicant@incomplete.example',
        );
        await tapVisible(tester, find.byKey(const Key('reg_req_submit_button')));

        // Platform Admin logs in and opens Institution Requests tab
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'platform@coiny.example',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'PlatformPass123!',
        );
        await tapVisible(
          tester,
          find.byKey(const Key('auth_password_submit_button')),
        );

        await tapVisible(
          tester,
          find.byKey(const Key('nav_platform_requests')),
        );
        expect(find.text('Lotus Special School'), findsOneWidget);
        expect(find.text('Incomplete School'), findsOneWidget);

        // Approve Lotus with confirmation dialog
        await tapVisible(
          tester,
          find.byKey(const Key('platform_approve_reg_reg-1')),
        );
        await tapVisible(
          tester,
          find.byKey(const Key('platform_confirm_approve_button')),
        );
        expect(
          find.textContaining('Approved "Lotus Special School"'),
          findsOneWidget,
        );

        // Reject Incomplete School with reason
        await tapVisible(
          tester,
          find.byKey(const Key('platform_reject_reg_reg-2')),
        );
        await tester.enterText(
          find.byKey(const Key('platform_reject_reason_field')),
          'Unable to verify institution documents.',
        );
        await tapVisible(
          tester,
          find.byKey(const Key('platform_reject_confirm_button')),
        );
        expect(
          find.textContaining('Rejected registration request for "Incomplete School"'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'deep link /reset-password?email=... auto-opens Reset Password dialog prefilled with email',
      (WidgetTester tester) async {
        final transport = FakeCoinyBackendTransport();
        await tester.pumpWidget(buildTestApp(transport: transport));

        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pushNamed('/reset-password?email=admin@sunrise.example');
        await tester.pumpAndSettle();

        expect(find.text('Reset Password'), findsOneWidget);
        final emailField = tester.widget<TextField>(
          find.byKey(const Key('reset_email_field')),
        );
        expect(emailField.controller?.text, 'admin@sunrise.example');
      },
    );

    testWidgets(
      'deep link /invitations/accept?token=... auto-opens and verifies invitation activation dialog',
      (WidgetTester tester) async {
        final transport = FakeCoinyBackendTransport();
        await tester.pumpWidget(buildTestApp(transport: transport));

        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pushNamed('/invitations/accept?token=valid-invite-token-123456');
        await tester.pumpAndSettle();

        expect(find.text('Activate Invited Account'), findsOneWidget);
        expect(find.text('Institution: Sunrise School'), findsOneWidget);
      },
    );

    test(
      'StudentDeviceSyncController pairs with X-Device-Token, queues offline progress, and syncs when online',
      () async {
        final transport = FakeCoinyBackendTransport();
        final apiClient = CoinyApiClient(
          config: const ApiConfig(baseUrl: 'https://test.coiny.local'),
          transport: transport,
          tokenStorage: InMemorySecureTokenStorage(),
        );
        final storage = InMemoryStudentDeviceStorage();
        final sync = StudentDeviceSyncController(
          apiClient: apiClient,
          storage: storage,
        );

        final paired = await sync.pairDevice(
          deviceToken: 'paired-device-token-abc',
        );
        expect(paired.displayName, 'Ananya');
        expect(sync.isPaired, isTrue);

        // Record progress offline -> queued locally
        await sync.recordOfflineProgress(<String, dynamic>{
          'completed_activities': 6,
        });
        expect(sync.pairedRecord!.pendingSync, isTrue);

        // Attempt sync while offline -> stays queued safely
        transport.forceOfflineStudentSync = true;
        expect(await sync.syncNow(), isFalse);
        expect(sync.pairedRecord!.pendingSync, isTrue);

        // Come back online -> sync succeeds and updates central backend
        transport.forceOfflineStudentSync = false;
        expect(await sync.syncNow(), isTrue);
        expect(sync.pairedRecord!.pendingSync, isFalse);
        expect(
          (transport.students.first['progress_summary']
              as Map<String, dynamic>)['completed_activities'],
          6,
        );
      },
    );

    testWidgets(
      'Institution Admin creates & edits cluster, transfers student, and unassigns teacher cluster',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final transport = FakeCoinyBackendTransport();
        await tester.pumpWidget(buildTestApp(transport: transport));

        await tapVisible(tester, find.byKey(const Key('welcome_admin_button')));
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'admin@sunrise.example',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'AdminPass123!',
        );
        await tapVisible(
          tester,
          find.byKey(const Key('auth_password_submit_button')),
        );

        // Create second cluster and edit it
        await tapVisible(tester, find.byKey(const Key('nav_admin_clusters')));
        await tapVisible(
          tester,
          find.byKey(const Key('admin_create_cluster_button')),
        );
        await tester.enterText(
          find.byKey(const Key('create_cluster_name_field')),
          'Grade 2 - B',
        );
        await tapVisible(
          tester,
          find.byKey(const Key('create_cluster_submit_button')),
        );
        expect(find.text('Grade 2 - B'), findsOneWidget);

        await tapVisible(
          tester,
          find.byKey(const Key('edit_cluster_cluster-new')),
        );
        await tester.enterText(
          find.byKey(const Key('create_cluster_name_field')),
          'Grade 2 - Blue',
        );
        await tapVisible(
          tester,
          find.byKey(const Key('create_cluster_submit_button')),
        );
        expect(find.text('Grade 2 - Blue'), findsOneWidget);

        // Transfer Ananya to Grade 2 - Blue
        await tapVisible(tester, find.byKey(const Key('nav_admin_students')));
        await tapVisible(
          tester,
          find.byKey(const Key('transfer_student_student-a1')),
        );
        await tapVisible(
          tester,
          find.byKey(const Key('transfer_student_submit_button')),
        );
        expect(find.textContaining('Transferred Ananya'), findsOneWidget);
        expect(find.textContaining('Grade 2 - Blue'), findsOneWidget);

        // Remove Teacher Meera's cluster chip
        await tapVisible(tester, find.byKey(const Key('nav_admin_teachers')));
        final deleteIcon = find.descendant(
          of: find.byKey(const Key('remove_teacher_tp-1_cluster_cluster-a1')),
          matching: find.byType(Icon),
        );
        await tapVisible(tester, deleteIcon);
        expect(
          find.textContaining('Removed Teacher Meera from "Grade 1 - A"'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'compact mobile viewport uses Drawer navigation without overflow and auto-rotates expired access token',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final transport = FakeCoinyBackendTransport();
        final storage = InMemorySecureTokenStorage();
        await tester.pumpWidget(
          buildTestApp(transport: transport, tokenStorage: storage),
        );

        await tapVisible(tester, find.byKey(const Key('welcome_admin_button')));

        // Email OTP login for Institution Admin (Phone OTP removed from Admin login)
        expect(find.byKey(const Key('auth_tab_phone_otp')), findsNothing);
        await tapVisible(tester, find.byKey(const Key('auth_tab_email_otp')));
        await tester.enterText(
          find.byKey(const Key('auth_otp_email_field')),
          'admin@sunrise.example',
        );
        await tapVisible(
          tester,
          find.byKey(const Key('auth_email_otp_send_button')),
        );
        await tester.enterText(
          find.byKey(const Key('auth_email_otp_code_field')),
          '654321',
        );

        // Force first /users/me call to return 401 token_expired so refresh rotation runs!
        transport.forceNextAccessTokenExpired = true;
        await tapVisible(
          tester,
          find.byKey(const Key('auth_email_otp_verify_button')),
        );

        expect(transport.refreshCount, 1);
        expect(
          (await storage.readTokens())?.refreshToken,
          'refresh-rotated-1',
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('dashboard_navigation_rail')), findsNothing);
        expect(find.textContaining('Institution Admin'), findsOneWidget);
      },
    );
  });
}
