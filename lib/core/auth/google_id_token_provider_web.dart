import 'dart:js_interop';

import '../config/api_config.dart';
import 'google_id_token_provider.dart';

@JS('coinyRequestGoogleIdToken')
external JSPromise<JSString?> _coinyRequestGoogleIdToken(JSString clientId);

@JS('window.location.protocol')
external JSString get _windowProtocol;

@JS('window.location.hostname')
external JSString get _windowHostname;

/// Browser Google Identity Services (GIS) ID token provider for Flutter Web.
GoogleIdTokenProvider createPlatformGoogleIdTokenProvider(ApiConfig config) {
  return _WebGoogleIdTokenProvider(config: config);
}

class _WebGoogleIdTokenProvider implements GoogleIdTokenProvider {
  const _WebGoogleIdTokenProvider({required this.config});

  final ApiConfig config;

  @override
  bool get isConfigured => config.effectiveGoogleWebClientId.isNotEmpty;

  @override
  Future<String?> acquireIdToken() async {
    final webClientId = config.effectiveGoogleWebClientId;
    if (webClientId.isEmpty) {
      throw const GoogleSignInConfigException(
        'Web Google Sign-In requires COINY_GOOGLE_WEB_CLIENT_ID via --dart-define.',
      );
    }

    final protocol = _windowProtocol.toDart;
    final host = _windowHostname.toDart;
    final isLocalhost = host == 'localhost' || host == '127.0.0.1';
    if (protocol != 'https:' && !isLocalhost) {
      throw const GoogleSignInConfigException(
        'Google Sign-In on Web requires HTTPS in production.',
      );
    }

    try {
      final jsToken = await _coinyRequestGoogleIdToken(webClientId.toJS).toDart;
      final token = jsToken?.toDart.trim();
      if (token == null || token.isEmpty) {
        return null;
      }
      return token;
    } catch (e) {
      throw GoogleSignInConfigException(
        'Web Google Sign-In failed: $e',
      );
    }
  }
}
