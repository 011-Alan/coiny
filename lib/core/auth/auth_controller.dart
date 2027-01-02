import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../network/api_client.dart';
import 'auth_models.dart';
import 'google_id_token_provider.dart';

/// Result of an authentication attempt against the Coiny backend.
class AuthActionResult {
  const AuthActionResult({
    required this.success,
    this.message,
    this.destinationRole,
  });

  final bool success;
  final String? message;
  final PortalRole? destinationRole;
}

/// Centralized authentication, session, and role-verification controller.
///
/// Uses [CoinyApiClient] for all backend calls and [SecureTokenStorage] via the
/// client so tokens are never persisted in ordinary preferences.
class AuthController extends ChangeNotifier {
  AuthController({
    CoinyApiClient? apiClient,
    GoogleIdTokenProvider? googleProvider,
  }) : apiClient = apiClient ?? CoinyApiClient(),
       googleProvider =
           googleProvider ??
           ConfiguredGoogleIdTokenProvider(
             config: (apiClient ?? CoinyApiClient()).config,
           ) {
    this.apiClient.onSessionInvalidated = _handleSessionInvalidated;
  }

  final CoinyApiClient apiClient;
  final GoogleIdTokenProvider googleProvider;

  UserProfile? _user;
  UserPermissions? _permissions;
  bool _isRestoringSession = false;
  bool _isBusy = false;
  String? _sessionNotice;

  UserProfile? get user => _user;
  UserPermissions? get permissions => _permissions;
  bool get isAuthenticated => _user != null && _permissions != null;
  bool get isRestoringSession => _isRestoringSession;
  bool get isBusy => _isBusy;
  String? get sessionNotice => _sessionNotice;

  bool get canAccessTeacherPortal =>
      isAuthenticated &&
      !_user!.isSuspended &&
      (_permissions!.isTeacher || _permissions!.isInstitutionAdmin);

  bool get canAccessInstitutionAdminPortal =>
      isAuthenticated &&
      !_user!.isSuspended &&
      _permissions!.isInstitutionAdmin;

  bool get canAccessPlatformAdminPortal =>
      isAuthenticated &&
      !_user!.isSuspended &&
      _permissions!.isPlatformAdmin;

  void clearSessionNotice() {
    if (_sessionNotice == null) return;
    _sessionNotice = null;
    notifyListeners();
  }

  void _handleSessionInvalidated(String reason) {
    _user = null;
    _permissions = null;
    _sessionNotice = reason;
    notifyListeners();
  }

  /// Attempt to restore an existing secure session on app startup.
  ///
  /// On Android and Windows, restores from platform-secure storage. On Web,
  /// probes the backend using browser `HttpOnly` session cookies without
  /// showing an error banner when unauthenticated.
  Future<void> restoreSession() async {
    final stored = await apiClient.loadStoredTokens();
    if (stored == null && !kIsWeb) return;

    _isRestoringSession = true;
    notifyListeners();
    try {
      await _hydrateProfileAndPermissions();
    } on ApiException catch (e) {
      if (e.isUnauthorized || e.isSessionExpired || e.isAccountSuspended) {
        await apiClient.clearTokens();
        _user = null;
        _permissions = null;
        if (stored != null) {
          _sessionNotice = e.message;
        }
      }
    } finally {
      _isRestoringSession = false;
      notifyListeners();
    }
  }

  /// Authenticate using email and password and enforce target portal permissions.
  Future<AuthActionResult> loginWithPassword({
    required String email,
    required String password,
    required bool adminPortal,
    PortalLoginScope? scope,
  }) {
    return _runAuthFlow(
      scope: scope ?? (adminPortal ? PortalLoginScope.admin : PortalLoginScope.teacher),
      authenticate: () => apiClient.loginWithPassword(
        email: email,
        password: password,
      ),
    );
  }

  /// Authenticate using backend-verified Google OIDC ID token.
  Future<AuthActionResult> loginWithGoogle({
    required bool adminPortal,
    PortalLoginScope? scope,
  }) async {
    if (_isBusy) {
      return const AuthActionResult(success: false);
    }
    _isBusy = true;
    _sessionNotice = null;
    notifyListeners();
    try {
      final idToken = await googleProvider.acquireIdToken();
      if (idToken == null || idToken.trim().isEmpty) {
        return const AuthActionResult(
          success: false,
          message: 'Google Sign-In was cancelled.',
        );
      }
      await apiClient.loginWithGoogle(idToken: idToken);
      return await _verifyRoleAfterLogin(
        scope: scope ?? (adminPortal ? PortalLoginScope.admin : PortalLoginScope.teacher),
      );
    } on GoogleSignInConfigException catch (e) {
      return AuthActionResult(success: false, message: e.message);
    } on ApiException catch (e) {
      return AuthActionResult(success: false, message: e.message);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<AuthActionResult> requestEmailOtp({required String email}) async {
    if (_isBusy) return const AuthActionResult(success: false);
    _isBusy = true;
    notifyListeners();
    try {
      final msg = await apiClient.requestEmailOtp(email: email);
      return AuthActionResult(success: true, message: msg);
    } on ApiException catch (e) {
      return AuthActionResult(success: false, message: e.message);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<AuthActionResult> verifyEmailOtp({
    required String email,
    required String code,
    required bool adminPortal,
    PortalLoginScope? scope,
  }) {
    return _runAuthFlow(
      scope: scope ?? (adminPortal ? PortalLoginScope.admin : PortalLoginScope.teacher),
      authenticate: () => apiClient.verifyEmailOtp(email: email, code: code),
    );
  }

  Future<AuthActionResult> requestPhoneOtp({required String phone}) async {
    if (_isBusy) return const AuthActionResult(success: false);
    _isBusy = true;
    notifyListeners();
    try {
      final msg = await apiClient.requestPhoneOtp(phone: phone);
      return AuthActionResult(success: true, message: msg);
    } on ApiException catch (e) {
      return AuthActionResult(success: false, message: e.message);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<AuthActionResult> verifyPhoneOtp({
    required String phone,
    required String code,
    required bool adminPortal,
    PortalLoginScope? scope,
  }) {
    return _runAuthFlow(
      scope: scope ?? (adminPortal ? PortalLoginScope.admin : PortalLoginScope.teacher),
      authenticate: () => apiClient.verifyPhoneOtp(phone: phone, code: code),
    );
  }

  Future<AuthActionResult> requestPasswordReset({required String email}) async {
    if (_isBusy) return const AuthActionResult(success: false);
    _isBusy = true;
    notifyListeners();
    try {
      final msg = await apiClient.requestPasswordReset(email: email);
      return AuthActionResult(success: true, message: msg);
    } on ApiException catch (e) {
      return AuthActionResult(success: false, message: e.message);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<AuthActionResult> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    if (_isBusy) return const AuthActionResult(success: false);
    _isBusy = true;
    notifyListeners();
    try {
      final msg = await apiClient.confirmPasswordReset(
        email: email,
        code: code,
        newPassword: newPassword,
      );
      return AuthActionResult(success: true, message: msg);
    } on ApiException catch (e) {
      return AuthActionResult(success: false, message: e.message);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<InvitationVerification> verifyInvitation({required String token}) {
    return apiClient.verifyInvitation(token: token);
  }

  Future<InvitationAcceptResult> acceptInvitation({
    required String token,
    String? contactEmail,
    String? contactPhone,
    String? fullName,
    String? password,
  }) {
    return apiClient.acceptInvitation(
      token: token,
      contactEmail: contactEmail,
      contactPhone: contactPhone,
      fullName: fullName,
      password: password,
    );
  }

  Future<void> logout({bool allSessions = false}) async {
    _isBusy = true;
    notifyListeners();
    try {
      await apiClient.logout(allSessions: allSessions);
    } finally {
      _user = null;
      _permissions = null;
      _sessionNotice = null;
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Refresh the authenticated user's profile and linked identities from backend.
  Future<void> refreshProfile() async {
    await _hydrateProfileAndPermissions();
    notifyListeners();
  }

  /// Link a verified Google identity to the currently authenticated Coiny account.
  Future<AuthActionResult> linkGoogleAccount() async {
    if (_isBusy) return const AuthActionResult(success: false);
    _isBusy = true;
    notifyListeners();
    try {
      final idToken = await googleProvider.acquireIdToken();
      if (idToken == null || idToken.trim().isEmpty) {
        return const AuthActionResult(
          success: false,
          message: 'Google Sign-In was cancelled.',
        );
      }
      await apiClient.linkGoogle(idToken: idToken);
      await _hydrateProfileAndPermissions();
      return const AuthActionResult(
        success: true,
        message: 'Google account linked successfully.',
      );
    } on GoogleSignInConfigException catch (e) {
      return AuthActionResult(success: false, message: e.message);
    } on ApiException catch (e) {
      return AuthActionResult(success: false, message: e.message);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<AuthActionResult> _runAuthFlow({
    required PortalLoginScope scope,
    required Future<void> Function() authenticate,
  }) async {
    if (_isBusy) {
      return const AuthActionResult(success: false);
    }
    _isBusy = true;
    _sessionNotice = null;
    notifyListeners();
    try {
      await authenticate();
      return await _verifyRoleAfterLogin(scope: scope);
    } on ApiException catch (e) {
      return AuthActionResult(success: false, message: e.message);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<AuthActionResult> _verifyRoleAfterLogin({
    required PortalLoginScope scope,
  }) async {
    await _hydrateProfileAndPermissions();
    final currentUser = _user!;
    final perms = _permissions!;

    if (currentUser.isSuspended || currentUser.status != 'active') {
      await apiClient.logout();
      _user = null;
      _permissions = null;
      return const AuthActionResult(
        success: false,
        message: 'Your account is suspended or inactive. Contact your administrator.',
      );
    }

    switch (scope) {
      case PortalLoginScope.platformAdmin:
        if (perms.isPlatformAdmin) {
          return const AuthActionResult(
            success: true,
            destinationRole: PortalRole.platformAdmin,
          );
        }
        await apiClient.logout();
        _user = null;
        _permissions = null;
        return const AuthActionResult(
          success: false,
          message:
              'Access restricted. This account does not have Platform Administrator permissions.',
        );
      case PortalLoginScope.institutionAdmin:
        if (perms.isInstitutionAdmin) {
          return const AuthActionResult(
            success: true,
            destinationRole: PortalRole.institutionAdmin,
          );
        }
        await apiClient.logout();
        _user = null;
        _permissions = null;
        return const AuthActionResult(
          success: false,
          message: 'This account does not have Institution Administrator permissions.',
        );
      case PortalLoginScope.admin:
        if (perms.isInstitutionAdmin) {
          return const AuthActionResult(
            success: true,
            destinationRole: PortalRole.institutionAdmin,
          );
        }
        if (perms.isPlatformAdmin) {
          return const AuthActionResult(
            success: true,
            destinationRole: PortalRole.platformAdmin,
          );
        }
        // Signed-in user does NOT have administrator permissions: revoke session
        // and deny access cleanly.
        await apiClient.logout();
        _user = null;
        _permissions = null;
        return const AuthActionResult(
          success: false,
          message: 'This account does not have administrator permissions.',
        );
      case PortalLoginScope.teacher:
        if (perms.isTeacher || perms.isInstitutionAdmin) {
          return const AuthActionResult(
            success: true,
            destinationRole: PortalRole.teacher,
          );
        }
        await apiClient.logout();
        _user = null;
        _permissions = null;
        return const AuthActionResult(
          success: false,
          message: 'This account does not have teacher access assigned.',
        );
    }
  }

  Future<void> _hydrateProfileAndPermissions() async {
    final results = await Future.wait<dynamic>(<Future<dynamic>>[
      apiClient.getMe(),
      apiClient.getMyPermissions(),
    ]);
    _user = results[0] as UserProfile;
    _permissions = results[1] as UserPermissions;
  }

  @override
  void dispose() {
    apiClient.onSessionInvalidated = null;
    super.dispose();
  }
}

/// Provides [AuthController] down the widget tree without external state packages.
class AuthScope extends InheritedNotifier<AuthController> {
  const AuthScope({
    super.key,
    required AuthController controller,
    required super.child,
  }) : super(notifier: controller);

  static AuthController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'AuthScope.of() called without an AuthScope ancestor.');
    return scope!.notifier!;
  }

  static AuthController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AuthScope>()?.notifier;
  }
}
