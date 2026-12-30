import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'accessibility_settings.dart';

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
    File? desktopFileOverride,
  }) : _channel = channel ?? const MethodChannel('coiny/storage'),
       _desktopFile = desktopFileOverride;

  final MethodChannel _channel;
  final File? _desktopFile;
  Future<void> _writeChain = Future<void>.value();

  Future<void> flush() => _writeChain;

  File? _resolveDesktopFile() {
    if (_desktopFile != null) return _desktopFile;
    if (kIsWeb) return null;
    if (!Platform.isWindows && !Platform.isLinux && !Platform.isMacOS) {
      return null;
    }
    final baseDir = Platform.environment['LOCALAPPDATA'] ??
        Platform.environment['APPDATA'] ??
        Platform.environment['HOME'];
    if (baseDir == null || baseDir.isEmpty) return null;
    final dir = Directory('$baseDir${Platform.pathSeparator}Coiny');
    return File('${dir.path}${Platform.pathSeparator}accessibility_profiles.json');
  }

  @override
  Future<Map<String, AccessibilitySettings>> loadAllProfiles() async {
    await _writeChain;
    try {
      String? rawJson;
      if (!kIsWeb && Platform.isAndroid) {
        rawJson = await _channel.invokeMethod<String>('loadAll');
      } else {
        final file = _resolveDesktopFile();
        if (file != null && await file.exists()) {
          rawJson = await file.readAsString();
        }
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

      if (!kIsWeb && Platform.isAndroid) {
        await _channel.invokeMethod<bool>(
          'saveAll',
          <String, dynamic>{'json': encoded},
        );
      } else {
        final file = _resolveDesktopFile();
        if (file != null) {
          if (!await file.parent.exists()) {
            await file.parent.create(recursive: true);
          }
          await file.writeAsString(encoded, flush: true);
        }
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
