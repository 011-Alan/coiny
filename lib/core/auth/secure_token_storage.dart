import 'dart:convert';

import 'package:flutter/services.dart';

/// Serialized short-lived access token and rotating refresh token stored inside
/// platform-secure credential storage.
class StoredSessionTokens {
  const StoredSessionTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.accessExpiresAt,
    required this.refreshExpiresAt,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime accessExpiresAt;
  final DateTime refreshExpiresAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'access_expires_at': accessExpiresAt.toUtc().toIso8601String(),
    'refresh_expires_at': refreshExpiresAt.toUtc().toIso8601String(),
  };

  static StoredSessionTokens? fromJson(Map<String, dynamic> json) {
    final access = json['access_token'];
    final refresh = json['refresh_token'];
    final accessExp = json['access_expires_at'];
    final refreshExp = json['refresh_expires_at'];
    if (access is! String ||
        refresh is! String ||
        accessExp is! String ||
        refreshExp is! String) {
      return null;
    }
    final parsedAccessExp = DateTime.tryParse(accessExp);
    final parsedRefreshExp = DateTime.tryParse(refreshExp);
    if (parsedAccessExp == null || parsedRefreshExp == null) {
      return null;
    }
    return StoredSessionTokens(
      accessToken: access,
      refreshToken: refresh,
      accessExpiresAt: parsedAccessExp,
      refreshExpiresAt: parsedRefreshExp,
    );
  }
}

/// Platform-secure storage contract for authentication tokens.
abstract class SecureTokenStorage {
  Future<StoredSessionTokens?> readTokens();
  Future<void> writeTokens(StoredSessionTokens tokens);
  Future<void> clearTokens();
}

/// OS-backed secure token storage via `coiny/secure_storage` MethodChannel:
/// - Android: Android Keystore AES-256-GCM encryption.
/// - Windows: Windows DPAPI (`CryptProtectData` / `CryptUnprotectData`).
///
/// Never falls back to plaintext files or ordinary SharedPreferences.
class PlatformSecureTokenStorage implements SecureTokenStorage {
  PlatformSecureTokenStorage({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('coiny/secure_storage');

  static const String _sessionKey = 'coiny_auth_session_v1';

  final MethodChannel _channel;

  @override
  Future<StoredSessionTokens?> readTokens() async {
    try {
      final raw = await _channel.invokeMethod<String>(
        'read',
        <String, dynamic>{'key': _sessionKey},
      );
      if (raw == null || raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return StoredSessionTokens.fromJson(decoded);
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeTokens(StoredSessionTokens tokens) async {
    try {
      await _channel.invokeMethod<bool>(
        'write',
        <String, dynamic>{
          'key': _sessionKey,
          'value': jsonEncode(tokens.toJson()),
        },
      );
    } on MissingPluginException {
      // In environments without the native channel (e.g. headless widget tests),
      // keep tokens in memory only rather than writing plaintext to disk.
    }
  }

  @override
  Future<void> clearTokens() async {
    try {
      await _channel.invokeMethod<bool>(
        'delete',
        <String, dynamic>{'key': _sessionKey},
      );
    } on MissingPluginException {
      // No-op in headless test environments.
    }
  }
}

/// Deterministic in-memory secure storage for automated tests.
class InMemorySecureTokenStorage implements SecureTokenStorage {
  InMemorySecureTokenStorage([this._tokens]);

  StoredSessionTokens? _tokens;

  @override
  Future<StoredSessionTokens?> readTokens() async => _tokens;

  @override
  Future<void> writeTokens(StoredSessionTokens tokens) async {
    _tokens = tokens;
  }

  @override
  Future<void> clearTokens() async {
    _tokens = null;
  }
}
