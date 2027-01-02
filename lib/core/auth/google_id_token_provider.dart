import '../config/api_config.dart';
import 'google_id_token_provider_io.dart'
    if (dart.library.js_interop) 'google_id_token_provider_web.dart';

/// Abstraction for acquiring a Google OpenID Connect ID token on the client.
///
/// The frontend NEVER trusts the token's email or user ID directly — it only
/// passes the raw ID token to `POST /api/v1/auth/google` so the Coiny backend
/// verifies signature, issuer, audience, expiration, and account authorization.
abstract class GoogleIdTokenProvider {
  bool get isConfigured;
  Future<String?> acquireIdToken();
}

/// Platform-aware Google ID token provider preserving the shared interface:
/// - Android: Native Android Credential Manager (`GetGoogleIdOption`)
/// - Windows Desktop: System browser OAuth 2.0 Authorization Code + PKCE loopback
/// - Web: Google Identity Services (GIS)
class ConfiguredGoogleIdTokenProvider implements GoogleIdTokenProvider {
  ConfiguredGoogleIdTokenProvider({
    this.config = const ApiConfig(),
  }) : _delegate = createPlatformGoogleIdTokenProvider(config);

  final ApiConfig config;
  final GoogleIdTokenProvider _delegate;

  @override
  bool get isConfigured => _delegate.isConfigured;

  @override
  Future<String?> acquireIdToken() => _delegate.acquireIdToken();
}

class GoogleSignInConfigException implements Exception {
  const GoogleSignInConfigException(this.message);
  final String message;

  @override
  String toString() => message;
}
