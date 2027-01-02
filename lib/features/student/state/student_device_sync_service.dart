import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/auth_models.dart';
import '../../../core/network/api_client.dart';

/// Persisted local state for a paired registered student device.
///
/// Strictly isolated from Guest Mode profiles: guest learning never writes to
/// this record and never syncs to the central backend.
class PairedStudentRecord {
  const PairedStudentRecord({
    required this.studentId,
    required this.institutionId,
    required this.displayName,
    required this.learningGrade,
    required this.progressSummary,
    required this.accessibilityPreferences,
    this.pendingSync = false,
    this.lastSyncedAt,
  });

  final String studentId;
  final String institutionId;
  final String displayName;
  final String learningGrade;
  final Map<String, dynamic> progressSummary;
  final Map<String, dynamic> accessibilityPreferences;
  final bool pendingSync;
  final DateTime? lastSyncedAt;

  PairedStudentRecord copyWith({
    String? displayName,
    String? learningGrade,
    Map<String, dynamic>? progressSummary,
    Map<String, dynamic>? accessibilityPreferences,
    bool? pendingSync,
    DateTime? lastSyncedAt,
  }) {
    return PairedStudentRecord(
      studentId: studentId,
      institutionId: institutionId,
      displayName: displayName ?? this.displayName,
      learningGrade: learningGrade ?? this.learningGrade,
      progressSummary: progressSummary ?? this.progressSummary,
      accessibilityPreferences:
          accessibilityPreferences ?? this.accessibilityPreferences,
      pendingSync: pendingSync ?? this.pendingSync,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'student_id': studentId,
    'institution_id': institutionId,
    'display_name': displayName,
    'learning_grade': learningGrade,
    'progress_summary': progressSummary,
    'accessibility_preferences': accessibilityPreferences,
    'pending_sync': pendingSync,
    'last_synced_at': lastSyncedAt?.toUtc().toIso8601String(),
  };

  static PairedStudentRecord? fromJson(Map<String, dynamic> json) {
    final id = json['student_id'];
    final instId = json['institution_id'];
    final name = json['display_name'];
    if (id is! String || instId is! String || name is! String) return null;
    return PairedStudentRecord(
      studentId: id,
      institutionId: instId,
      displayName: name,
      learningGrade: json['learning_grade'] as String? ?? 'kg',
      progressSummary: Map<String, dynamic>.from(
        json['progress_summary'] as Map<String, dynamic>? ??
            const <String, dynamic>{},
      ),
      accessibilityPreferences: Map<String, dynamic>.from(
        json['accessibility_preferences'] as Map<String, dynamic>? ??
            const <String, dynamic>{},
      ),
      pendingSync: json['pending_sync'] as bool? ?? false,
      lastSyncedAt: json['last_synced_at'] != null
          ? DateTime.tryParse(json['last_synced_at'] as String)
          : null,
    );
  }
}

/// Abstract secure persistence for paired student device credentials & local
/// offline sync queue.
abstract class StudentDeviceStorage {
  Future<String?> readDeviceToken();
  Future<void> writeDeviceToken(String token);
  Future<void> deleteDeviceToken();

  Future<PairedStudentRecord?> readPairedRecord();
  Future<void> writePairedRecord(PairedStudentRecord record);
  Future<void> deletePairedRecord();
}

/// Uses OS-backed `coiny/secure_storage` (Android Keystore AES-256-GCM /
/// Windows DPAPI) so paired device tokens and student records are protected at rest.
class PlatformStudentDeviceStorage implements StudentDeviceStorage {
  PlatformStudentDeviceStorage({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('coiny/secure_storage');

  static const String _tokenKey = 'coiny_paired_student_device_token_v1';
  static const String _recordKey = 'coiny_paired_student_record_v1';

  final MethodChannel _channel;

  @override
  Future<String?> readDeviceToken() async {
    try {
      final raw = await _channel.invokeMethod<String>(
        'read',
        <String, dynamic>{'key': _tokenKey},
      );
      return (raw == null || raw.trim().isEmpty) ? null : raw.trim();
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeDeviceToken(String token) async {
    try {
      await _channel.invokeMethod<bool>(
        'write',
        <String, dynamic>{'key': _tokenKey, 'value': token.trim()},
      );
    } on MissingPluginException {
      // No-op in headless tests.
    }
  }

  @override
  Future<void> deleteDeviceToken() async {
    try {
      await _channel.invokeMethod<bool>(
        'delete',
        <String, dynamic>{'key': _tokenKey},
      );
    } on MissingPluginException {
      // No-op in headless tests.
    }
  }

  @override
  Future<PairedStudentRecord?> readPairedRecord() async {
    try {
      final raw = await _channel.invokeMethod<String>(
        'read',
        <String, dynamic>{'key': _recordKey},
      );
      if (raw == null || raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return PairedStudentRecord.fromJson(decoded);
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writePairedRecord(PairedStudentRecord record) async {
    try {
      await _channel.invokeMethod<bool>(
        'write',
        <String, dynamic>{
          'key': _recordKey,
          'value': jsonEncode(record.toJson()),
        },
      );
    } on MissingPluginException {
      // No-op in headless tests.
    }
  }

  @override
  Future<void> deletePairedRecord() async {
    try {
      await _channel.invokeMethod<bool>(
        'delete',
        <String, dynamic>{'key': _recordKey},
      );
    } on MissingPluginException {
      // No-op in headless tests.
    }
  }
}

/// Deterministic in-memory storage for automated unit and widget tests.
class InMemoryStudentDeviceStorage implements StudentDeviceStorage {
  String? _token;
  PairedStudentRecord? _record;

  @override
  Future<String?> readDeviceToken() async => _token;

  @override
  Future<void> writeDeviceToken(String token) async {
    _token = token.trim();
  }

  @override
  Future<void> deleteDeviceToken() async {
    _token = null;
  }

  @override
  Future<PairedStudentRecord?> readPairedRecord() async => _record;

  @override
  Future<void> writePairedRecord(PairedStudentRecord record) async {
    _record = record;
  }

  @override
  Future<void> deletePairedRecord() async {
    _record = null;
  }
}

/// Manages passwordless registered student device pairing, offline progress
/// persistence, and later online synchronisation to Coiny's FastAPI backend.
class StudentDeviceSyncController extends ChangeNotifier {
  StudentDeviceSyncController({
    required this.apiClient,
    StudentDeviceStorage? storage,
  }) : _storage = storage ?? PlatformStudentDeviceStorage();

  final CoinyApiClient apiClient;
  final StudentDeviceStorage _storage;

  PairedStudentRecord? _pairedRecord;
  String? _deviceToken;
  bool _busy = false;
  String? _statusMessage;

  PairedStudentRecord? get pairedRecord => _pairedRecord;
  bool get isPaired => _pairedRecord != null && _deviceToken != null;
  bool get isBusy => _busy;
  String? get statusMessage => _statusMessage;

  /// Loads any previously paired student record from local secure storage.
  /// Works completely offline without contacting the backend.
  Future<void> loadLocalPairing() async {
    _deviceToken = await _storage.readDeviceToken();
    _pairedRecord = await _storage.readPairedRecord();
    notifyListeners();
  }

  /// Pairs this device with a teacher/admin-issued one-time `X-Device-Token`.
  Future<PairedStudentRecord> pairDevice({required String deviceToken}) async {
    final trimmed = deviceToken.trim();
    if (trimmed.isEmpty) {
      throw const ApiException(
        message: 'Please enter the device pairing token provided by your teacher or administrator.',
        code: 'missing_device_token',
      );
    }
    _busy = true;
    _statusMessage = null;
    notifyListeners();
    try {
      final BackendStudent remote = await apiClient.getPairedStudentMe(
        deviceToken: trimmed,
      );
      final record = PairedStudentRecord(
        studentId: remote.id,
        institutionId: remote.institutionId,
        displayName: remote.displayName,
        learningGrade: remote.learningGrade,
        progressSummary: remote.progressSummary,
        accessibilityPreferences: remote.accessibilityPreferences,
        pendingSync: false,
        lastSyncedAt: DateTime.now().toUtc(),
      );
      await _storage.writeDeviceToken(trimmed);
      await _storage.writePairedRecord(record);
      _deviceToken = trimmed;
      _pairedRecord = record;
      _statusMessage = 'Device paired with ${record.displayName}.';
      return record;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Records student progress locally (100% offline-first) and flags it for
  /// synchronisation when connectivity returns.
  Future<void> recordOfflineProgress(
    Map<String, dynamic> progressPatch,
  ) async {
    if (_pairedRecord == null) return;
    final merged = <String, dynamic>{
      ..._pairedRecord!.progressSummary,
      ...progressPatch,
    };
    _pairedRecord = _pairedRecord!.copyWith(
      progressSummary: merged,
      pendingSync: true,
    );
    await _storage.writePairedRecord(_pairedRecord!);
    notifyListeners();
  }

  /// Synchronises locally saved progress for the paired student to FastAPI.
  /// If the device is offline, local progress remains safely queued.
  Future<bool> syncNow() async {
    if (_pairedRecord == null || _deviceToken == null) return false;
    _busy = true;
    _statusMessage = null;
    notifyListeners();
    try {
      final updated = await apiClient.updatePairedStudent(
        deviceToken: _deviceToken!,
        studentId: _pairedRecord!.studentId,
        progressSummary: _pairedRecord!.progressSummary,
        accessibilityPreferences: _pairedRecord!.accessibilityPreferences,
      );
      _pairedRecord = _pairedRecord!.copyWith(
        displayName: updated.displayName,
        learningGrade: updated.learningGrade,
        progressSummary: updated.progressSummary,
        accessibilityPreferences: updated.accessibilityPreferences,
        pendingSync: false,
        lastSyncedAt: DateTime.now().toUtc(),
      );
      await _storage.writePairedRecord(_pairedRecord!);
      _statusMessage = 'Progress synced for ${_pairedRecord!.displayName}.';
      return true;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        _statusMessage =
            'Offline right now. Progress is saved locally and will sync when online.';
      } else {
        _statusMessage = e.message;
      }
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> unpairDevice() async {
    await _storage.deleteDeviceToken();
    await _storage.deletePairedRecord();
    _deviceToken = null;
    _pairedRecord = null;
    _statusMessage = 'Device unpaired.';
    notifyListeners();
  }
}
