import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../config/api_config.dart';
import 'google_id_token_provider.dart';
import 'pkce.dart';

/// Native Android & Windows Desktop Google ID token acquisition.
///
/// - **Android**: Calls native Android Credential Manager (`coiny/google_auth`)
///   passing the Web OAuth Client ID as `serverClientId`.
/// - **Windows**: Runs RFC 8252 / RFC 7636 OAuth 2.0 Authorization Code + PKCE
///   using the system browser and an ephemeral `127.0.0.1` loopback listener,
///   then exchanges the code through Coiny's backend `/auth/google/desktop-exchange`
///   so no Google client secret is ever embedded in Flutter.
GoogleIdTokenProvider createPlatformGoogleIdTokenProvider(ApiConfig config) {
  return _IoGoogleIdTokenProvider(config: config);
}

class _IoGoogleIdTokenProvider implements GoogleIdTokenProvider {
  _IoGoogleIdTokenProvider({
    required this.config,
  }) : _androidChannel = const MethodChannel('coiny/google_auth');

  static const Duration _desktopTimeout = Duration(minutes: 3);

  final ApiConfig config;
  final MethodChannel _androidChannel;

  @override
  bool get isConfigured {
    if (Platform.isAndroid) {
      return config.effectiveGoogleWebClientId.isNotEmpty;
    }
    if (Platform.isWindows) {
      return config.effectiveGoogleWindowsClientId.isNotEmpty;
    }
    return false;
  }

  @override
  Future<String?> acquireIdToken() async {
    if (Platform.isAndroid) {
      return _acquireOnAndroid();
    }
    if (Platform.isWindows) {
      return _acquireOnWindows();
    }
    throw const GoogleSignInConfigException(
      'Google Sign-In is currently supported on Android, Windows Desktop, and Web.',
    );
  }

  Future<String?> _acquireOnAndroid() async {
    final serverClientId = config.effectiveGoogleWebClientId;
    if (serverClientId.isEmpty) {
      throw const GoogleSignInConfigException(
        'Android Google Sign-In requires COINY_GOOGLE_WEB_CLIENT_ID '
        '(Web OAuth Client ID as serverClientId) via --dart-define.',
      );
    }
    try {
      final token = await _androidChannel.invokeMethod<String>(
        'signIn',
        <String, dynamic>{'serverClientId': serverClientId},
      );
      if (token == null || token.trim().isEmpty) {
        return null;
      }
      return token.trim();
    } on PlatformException catch (e) {
      throw GoogleSignInConfigException(
        e.message ?? 'Android Google Sign-In failed (${e.code}).',
      );
    } on MissingPluginException {
      throw const GoogleSignInConfigException(
        'Android Credential Manager channel is unavailable in this runtime.',
      );
    }
  }

  Future<String?> _acquireOnWindows() async {
    final windowsClientId = config.effectiveGoogleWindowsClientId;
    if (windowsClientId.isEmpty) {
      throw const GoogleSignInConfigException(
        'Windows Google Sign-In requires COINY_GOOGLE_WINDOWS_CLIENT_ID '
        'via --dart-define and matching GOOGLE_WINDOWS_CLIENT_ID on the backend.',
      );
    }

    HttpServer? server;
    try {
      // Port 0 lets the OS assign an available ephemeral loopback port (avoids port conflicts).
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final redirectUri = 'http://127.0.0.1:${server.port}/callback';
      final pkce = PkcePair.generate();

      final authUri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', <String, String>{
        'client_id': windowsClientId,
        'redirect_uri': redirectUri,
        'response_type': 'code',
        'scope': 'openid email profile',
        'code_challenge': pkce.codeChallenge,
        'code_challenge_method': 'S256',
        'state': pkce.state,
        'prompt': 'select_account',
      });

      final launched = await _launchSystemBrowser(authUri);
      if (!launched) {
        throw const GoogleSignInConfigException(
          'Could not open the system browser for Google Sign-In.',
        );
      }

      final authCode = await _awaitLoopbackCallback(
        server: server,
        expectedState: pkce.state,
      );
      if (authCode == null) {
        return null;
      }

      return await _exchangeDesktopCodeWithBackend(
        code: authCode,
        codeVerifier: pkce.codeVerifier,
        redirectUri: redirectUri,
      );
    } on SocketException {
      throw const GoogleSignInConfigException(
        'Could not bind a local loopback listener for Windows Google Sign-In.',
      );
    } on TimeoutException {
      throw const GoogleSignInConfigException(
        'Google Sign-In timed out waiting for browser completion. Please try again.',
      );
    } finally {
      await server?.close(force: true);
    }
  }

  Future<bool> _launchSystemBrowser(Uri uri) async {
    try {
      final result = await Process.run(
        'rundll32',
        <String>['url.dll,FileProtocolHandler', uri.toString()],
      );
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _awaitLoopbackCallback({
    required HttpServer server,
    required String expectedState,
  }) async {
    final completer = Completer<String?>();
    late final StreamSubscription<HttpRequest> sub;

    sub = server.listen((HttpRequest req) async {
      if (req.uri.path != '/callback') {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
        return;
      }

      final params = req.uri.queryParameters;
      final error = params['error'];
      final returnedState = params['state'] ?? '';
      final code = params['code'] ?? '';

      req.response.headers.contentType = ContentType.html;
      if (error != null) {
        req.response.write(
          '<html><body style="font-family:sans-serif;padding:32px">'
          '<h2>Sign-In Cancelled</h2>'
          '<p>You may close this browser tab and return to Coiny.</p>'
          '</body></html>',
        );
        await req.response.close();
        if (!completer.isCompleted) {
          if (error == 'access_denied') {
            completer.complete(null);
          } else {
            completer.completeError(
              GoogleSignInConfigException('Google Sign-In returned error: $error'),
            );
          }
        }
        return;
      }

      if (!PkcePair.constantTimeEquals(returnedState, expectedState)) {
        req.response.statusCode = HttpStatus.badRequest;
        req.response.write(
          '<html><body style="font-family:sans-serif;padding:32px">'
          '<h2>Security Verification Failed</h2>'
          '<p>OAuth state mismatch. Please close this tab and try again in Coiny.</p>'
          '</body></html>',
        );
        await req.response.close();
        if (!completer.isCompleted) {
          completer.completeError(
            const GoogleSignInConfigException(
              'OAuth state verification failed. Please try signing in again.',
            ),
          );
        }
        return;
      }

      req.response.write(
        '<html><body style="font-family:sans-serif;padding:32px">'
        '<h2>Google Sign-In Complete</h2>'
        '<p>You may close this browser tab and return to Coiny.</p>'
        '</body></html>',
      );
      await req.response.close();
      if (!completer.isCompleted) {
        completer.complete(code.isEmpty ? null : code);
      }
    });

    try {
      return await completer.future.timeout(_desktopTimeout);
    } finally {
      await sub.cancel();
    }
  }

  Future<String> _exchangeDesktopCodeWithBackend({
    required String code,
    required String codeVerifier,
    required String redirectUri,
  }) async {
    final httpClient = HttpClient();
    httpClient.connectionTimeout = config.requestTimeout;
    try {
      final uri = config.buildUri('/auth/google/desktop-exchange');
      final request = await httpClient.postUrl(uri).timeout(config.requestTimeout);
      request.headers.set('Accept', 'application/json');
      request.headers.set('Content-Type', 'application/json');
      final body = jsonEncode(<String, dynamic>{
        'code': code,
        'code_verifier': codeVerifier,
        'redirect_uri': redirectUri,
      });
      request.add(utf8.encode(body));

      final response = await request.close().timeout(config.requestTimeout);
      final responseBody = await utf8.decoder.bind(response).join();
      final decoded = responseBody.isNotEmpty ? jsonDecode(responseBody) : <String, dynamic>{};

      if (response.statusCode == 200 && decoded is Map<String, dynamic>) {
        final idToken = decoded['id_token'];
        if (idToken is String && idToken.trim().isNotEmpty) {
          return idToken.trim();
        }
      }

      var message = 'Could not complete Windows Google Sign-In code exchange.';
      if (decoded is Map<String, dynamic>) {
        final err = decoded['error'];
        if (err is Map<String, dynamic> && err['message'] is String) {
          message = err['message'] as String;
        }
      }
      throw GoogleSignInConfigException(message);
    } on SocketException {
      throw const GoogleSignInConfigException(
        'Unable to reach the Coiny backend to complete Google Sign-In.',
      );
    } finally {
      httpClient.close(force: false);
    }
  }
}
