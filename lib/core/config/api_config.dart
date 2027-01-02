import 'package:flutter/foundation.dart' show kReleaseMode;

/// Environment-specific backend API configuration for Coiny.
///
/// Pass custom values at build/run time without modifying source code:
/// ```bash
/// flutter run --dart-define=COINY_API_BASE_URL=https://api.example.org \
///             --dart-define=COINY_GOOGLE_WEB_CLIENT_ID=web-id.apps.googleusercontent.com \
///             --dart-define=COINY_GOOGLE_WINDOWS_CLIENT_ID=win-id.apps.googleusercontent.com
/// ```
class ApiConfig {
  const ApiConfig({
    this.baseUrl = _defaultBaseUrl,
    this.apiV1Prefix = '/api/v1',
    this.googleClientId = _defaultGoogleClientId,
    this.googleWebClientId = _defaultGoogleWebClientId,
    this.googleWindowsClientId = _defaultGoogleWindowsClientId,
    this.requestTimeout = const Duration(seconds: _defaultTimeoutSeconds),
  });

  static const int _defaultTimeoutSeconds = int.fromEnvironment(
    'COINY_API_TIMEOUT_SECONDS',
    defaultValue: 35,
  );

  static const String _defaultBaseUrl = String.fromEnvironment(
    'COINY_API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  static const String _defaultGoogleClientId = String.fromEnvironment(
    'COINY_GOOGLE_CLIENT_ID',
    defaultValue: '',
  );

  static const String _defaultGoogleWebClientId = String.fromEnvironment(
    'COINY_GOOGLE_WEB_CLIENT_ID',
    defaultValue: '',
  );

  static const String _defaultGoogleWindowsClientId = String.fromEnvironment(
    'COINY_GOOGLE_WINDOWS_CLIENT_ID',
    defaultValue: '',
  );

  final String baseUrl;
  final String apiV1Prefix;
  final String googleClientId;
  final String googleWebClientId;
  final String googleWindowsClientId;
  final Duration requestTimeout;

  /// Web Application OAuth Client ID (used by Web GIS and Android Credential Manager `serverClientId`).
  String get effectiveGoogleWebClientId =>
      googleWebClientId.trim().isNotEmpty ? googleWebClientId.trim() : googleClientId.trim();

  /// Windows Desktop OAuth Client ID (used by Windows loopback PKCE flow).
  String get effectiveGoogleWindowsClientId =>
      googleWindowsClientId.trim().isNotEmpty ? googleWindowsClientId.trim() : googleClientId.trim();

  String get normalizedBaseUrl {
    var trimmed = baseUrl.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Uri buildUri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final fullPath = normalizedPath.startsWith(apiV1Prefix) || normalizedPath == '/health'
        ? normalizedPath
        : '$apiV1Prefix$normalizedPath';
    final uri = Uri.parse('$normalizedBaseUrl$fullPath').replace(
      queryParameters: queryParameters,
    );
    if (kReleaseMode) {
      if (uri.host == 'localhost' || uri.host == '127.0.0.1' || uri.host == '::1') {
        throw StateError(
          'Release builds cannot point to localhost (${uri.host}). '
          'Build with --dart-define=COINY_API_BASE_URL=https://<your-backend-host>.',
        );
      }
      if (uri.scheme != 'https') {
        throw StateError(
          'Coiny requires HTTPS for production API communication (got ${uri.scheme}://${uri.host}).',
        );
      }
    }
    return uri;
  }
}
