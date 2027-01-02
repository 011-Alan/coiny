import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'accessibility_settings.dart';
import 'desktop_file_storage_io.dart'
    if (dart.library.js_interop) 'desktop_file_storage_stub.dart';

/// Persistence contract for storing independent [AccessibilitySettings] per
/// student profile (plus the default welcome/device profile).
abstract class AccessibilityStorage {
  Future<Map<String, AccessibilitySettings>> loadAllProfiles();
  Future<void> saveAllProfiles(Map<String, AccessibilitySettings> profiles);
}

/// Cross-platform local persistence backed by:
/// - Android: native `SharedPreferences` via `coiny/storage` MethodChannel.
/// - Windows/Desktop: JSON file in `%LOCALAPPDATA%\Coiny\accessibility_profiles.json`.
class LocalAccessibilityStorage implements AccessibilityStorage {
  LocalAccessibilityStorage({
    MethodChannel? channel,
    Object? desktopFileOverride,
  }) : _channel = channel ?? const MethodChannel('coiny/storage'),
       _desktopFile = desktopFileOverride;

  final MethodChannel _channel;
  final Object? _desktopFile;
  Future<void> _writeChain = Future<void>.value();

  Future<void> flush() => _writeChain;

  @override
  Future<Map<String, AccessibilitySettings>> loadAllProfiles() async {
    await _writeChain;
    try {
      String? rawJson;
      if (!kIsWeb && isAndroidPlatform) {
        rawJson = await _channel.invokeMethod<String>('loadAll');
      } else {
        rawJson = await readDesktopJsonFile(fileOverride: _desktopFile);
      }

      if (rawJson == null || rawJson.trim().isEmpty) {
        return <String, AccessibilitySettings>{};
      }
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return <String, AccessibilitySettings>{};
      }

      final result = <String, AccessibilitySettings>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map<String, dynamic>) {
          result[entry.key] = AccessibilitySettings.fromJson(
            entry.value as Map<String, dynamic>,
          );
        }
      }
      return result;
    } catch (_) {
      return <String, AccessibilitySettings>{};
    }
  }

  @override
  Future<void> saveAllProfiles(
    Map<String, AccessibilitySettings> profiles,
  ) {
    final snapshot = Map<String, AccessibilitySettings>.from(profiles);
    _writeChain = _writeChain.then((_) => _performWrite(snapshot));
    return _writeChain;
  }

  Future<void> _performWrite(
    Map<String, AccessibilitySettings> profiles,
  ) async {
    try {
      final encoded = jsonEncode(<String, dynamic>{
        for (final entry in profiles.entries) entry.key: entry.value.toJson(),
      });

      if (!kIsWeb && isAndroidPlatform) {
        await _channel.invokeMethod<bool>(
          'saveAll',
          <String, dynamic>{'json': encoded},
        );
      } else {
        await writeDesktopJsonFile(encoded, fileOverride: _desktopFile);
      }
    } catch (_) {
      // Never block UI interactions on storage I/O failures.
    }
  }
}

/// Deterministic in-memory persistence store for widget and unit tests.
class InMemoryAccessibilityStorage implements AccessibilityStorage {
  InMemoryAccessibilityStorage([
    Map<String, AccessibilitySettings>? initialProfiles,
  ]) : _store = <String, AccessibilitySettings>{
         ...?initialProfiles,
       };

  final Map<String, AccessibilitySettings> _store;

  @override
  Future<Map<String, AccessibilitySettings>> loadAllProfiles() async {
    return Map<String, AccessibilitySettings>.from(_store);
  }

  @override
  Future<void> saveAllProfiles(
    Map<String, AccessibilitySettings> profiles,
  ) async {
    _store
      ..clear()
      ..addAll(profiles);
  }
}
