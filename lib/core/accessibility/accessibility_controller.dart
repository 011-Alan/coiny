import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../constants/app_strings.dart';
import 'accessibility_settings.dart';
import 'accessibility_storage.dart';
import 'sound_effects_service.dart';
import 'speech_service.dart';

/// Centralized accessibility controller managing:
/// - Active visual, text, interface-scaling, speech, sound, motion, reading,
///   and simplified-interface preferences.
/// - Per-student local persistence across app restarts.
/// - Device voice discovery, hover/focus-to-speak orchestration with
///   non-repetition and interruption, and gentle non-overlapping click sounds.
class AccessibilityController extends ChangeNotifier {
  AccessibilityController({
    AccessibilitySettings initialSettings = const AccessibilitySettings(),
    AccessibilityStorage? storage,
    CoinySpeechService? speechService,
    CoinySoundService? soundService,
  }) : _settings = initialSettings,
       _storage = storage ?? LocalAccessibilityStorage(),
       _speechService = speechService ?? PlatformSpeechService(),
       _soundService = soundService ?? PlatformSoundService() {
    _savedByProfile[defaultProfileKey] = initialSettings;
  }

  static const String defaultProfileKey = '__default__';

  final AccessibilityStorage _storage;
  final CoinySpeechService _speechService;
  final CoinySoundService _soundService;

  final Map<String, AccessibilitySettings> _savedByProfile =
      <String, AccessibilitySettings>{};

  String _activeProfileKey = defaultProfileKey;
  String? _activeStudentName;
  AccessibilitySettings _settings;

  List<SpeechVoice> _availableVoices = const <SpeechVoice>[];
  bool _voicesLoaded = false;
  String? _lastAnnouncement;
  String? _lastHoveredOrFocusedElementId;
  SpeechStatus _lastSpeechStatus = SpeechStatus.ok;
  bool _initialized = false;

  AccessibilitySettings get settings => _settings;
  AppStrings get strings => _settings.strings;

  String get activeProfileKey => _activeProfileKey;
  String? get activeStudentName => _activeStudentName;
  bool get isUsingStudentProfile => _activeProfileKey != defaultProfileKey;

  List<SpeechVoice> get availableVoices => _availableVoices;
  bool get voicesLoaded => _voicesLoaded;
  String? get lastAnnouncement => _lastAnnouncement;
  SpeechStatus get lastSpeechStatus => _lastSpeechStatus;
  bool get isInitialized => _initialized;

  List<SpeechVoice> voicesForLanguage(AppLanguage language) {
    return _availableVoices
        .where((voice) => voice.matchesLanguage(language))
        .toList(growable: false);
  }

  /// Loads persisted per-student profiles and enumerates installed device voices.
  Future<void> initialize() async {
    final loaded = await _storage.loadAllProfiles();
    if (loaded.isNotEmpty) {
      _savedByProfile
        ..clear()
        ..addAll(loaded);
      final activeSaved = _savedByProfile[_activeProfileKey];
      if (activeSaved != null) {
        _settings = activeSaved;
      }
    }
    _initialized = true;
    notifyListeners();
    await refreshVoices();
  }

  Future<void> refreshVoices() async {
    final voices = await _speechService.getAvailableVoices();
    _availableVoices = List<SpeechVoice>.unmodifiable(voices);
    _voicesLoaded = true;
    notifyListeners();
  }

  /// Switches the active accessibility profile when entering/changing a student
  /// profile (or returning to the device default when [studentId] is null).
  void activateProfile({String? studentId, String? studentName}) {
    final nextKey = (studentId == null || studentId.isEmpty)
        ? defaultProfileKey
        : studentId;
    final nextName = nextKey == defaultProfileKey ? null : studentName;
    if (_activeProfileKey == nextKey && _activeStudentName == nextName) {
      return;
    }

    _activeProfileKey = nextKey;
    _activeStudentName = nextName;
    _lastHoveredOrFocusedElementId = null;
    _lastSpeechStatus = SpeechStatus.ok;
    unawaited(_speechService.stop());

    final existing = _savedByProfile[nextKey];
    if (existing != null) {
      _settings = existing;
    } else {
      // New student starts with clean defaults preserving current language.
      final defaultLang =
          _savedByProfile[defaultProfileKey]?.language ?? _settings.language;
      _settings = AccessibilitySettings(language: defaultLang);
    }
    notifyListeners();
  }

  void _update(AccessibilitySettings next) {
    if (_settings == next) return;
    _settings = next;
    _savedByProfile[_activeProfileKey] = next;
    notifyListeners();
    _pendingSave = _storage.saveAllProfiles(
      Map<String, AccessibilitySettings>.from(_savedByProfile),
    );
    unawaited(_pendingSave);
  }

  Future<void> _pendingSave = Future<void>.value();

  /// Waits for any in-flight preference persistence write to complete.
  Future<void> flushPendingSaves() => _pendingSave;

  // --- Visual Accessibility Setters ---

  void setContrastMode(ContrastThemeMode mode) {
    _update(_settings.copyWith(contrastMode: mode));
  }

  /// Backward-compatible helper toggling standard vs. high-contrast light.
  void setHighContrast(bool enabled) {
    setContrastMode(
      enabled
          ? ContrastThemeMode.highContrastLight
          : ContrastThemeMode.standard,
    );
  }

  void setEnhancedContrast(bool enabled) {
    _update(_settings.copyWith(enhancedContrast: enabled));
  }

  void setReduceVisualDistractions(bool enabled) {
    _update(_settings.copyWith(reduceVisualDistractions: enabled));
  }

  void setBrightnessLevel(double level) {
    _update(_settings.copyWith(brightnessLevel: level.clamp(0.55, 1.0)));
  }

  // --- Text Customization Setters ---

  void setTextSize(TextSizeLevel size) {
    _update(_settings.copyWith(textSize: size));
  }

  /// Backward-compatible helper accepting a numeric scale factor.
  void setTextScaleFactor(double factor) {
    setTextSize(TextSizeLevel.fromFactor(factor));
  }

  void setHeadingScaleFactor(double factor) {
    _update(_settings.copyWith(headingScaleFactor: factor.clamp(0.95, 1.35)));
  }

  void setButtonLabelScaleFactor(double factor) {
    _update(
      _settings.copyWith(buttonLabelScaleFactor: factor.clamp(0.95, 1.35)),
    );
  }

  void setLineSpacingFactor(double factor) {
    _update(_settings.copyWith(lineSpacingFactor: factor.clamp(1.0, 1.5)));
  }

  void setLetterSpacingExtra(double extra) {
    _update(_settings.copyWith(letterSpacingExtra: extra.clamp(0.0, 2.0)));
  }

  // --- Interface Scaling Setters ---

  void setButtonSizeScale(double scale) {
    _update(_settings.copyWith(buttonSizeScale: scale.clamp(1.0, 1.35)));
  }

  void setCardSizeScale(double scale) {
    _update(_settings.copyWith(cardSizeScale: scale.clamp(1.0, 1.3)));
  }

  void setIconSizeScale(double scale) {
    _update(_settings.copyWith(iconSizeScale: scale.clamp(1.0, 1.35)));
  }

  void setElementSpacingScale(double scale) {
    _update(_settings.copyWith(elementSpacingScale: scale.clamp(1.0, 1.55)));
  }

  // --- Language & Speech Setters ---

  void setLanguage(AppLanguage language) {
    if (_settings.language == language) return;
    _lastSpeechStatus = SpeechStatus.ok;
    _lastHoveredOrFocusedElementId = null;
    unawaited(_speechService.stop());
    _update(_settings.copyWith(language: language));
  }

  void setSpeechEnabled(bool enabled) {
    if (!enabled) {
      _lastHoveredOrFocusedElementId = null;
      unawaited(_speechService.stop());
    }
    _update(
      _settings.copyWith(
        speechEnabled: enabled,
        hoverToSpeak: enabled ? _settings.hoverToSpeak : false,
      ),
    );
  }

  void setHoverToSpeak(bool enabled) {
    if (!enabled) {
      _lastHoveredOrFocusedElementId = null;
      unawaited(_speechService.stop());
    }
    _update(
      _settings.copyWith(
        hoverToSpeak: enabled,
        speechEnabled: enabled ? true : _settings.speechEnabled,
      ),
    );
  }

  void setSpeechRate(double rate) {
    _update(_settings.copyWith(speechRate: rate.clamp(0.60, 1.50)));
  }

  void setVoiceForLanguage(AppLanguage language, String? voiceName) {
    _lastSpeechStatus = SpeechStatus.ok;
    switch (language) {
      case AppLanguage.english:
        _update(
          voiceName == null
              ? _settings.copyWith(clearEnglishVoice: true)
              : _settings.copyWith(englishVoiceName: voiceName),
        );
      case AppLanguage.tamil:
        _update(
          voiceName == null
              ? _settings.copyWith(clearTamilVoice: true)
              : _settings.copyWith(tamilVoiceName: voiceName),
        );
    }
  }

  // --- Sound Effects Setters ---

  void setSoundEffectsEnabled(bool enabled) {
    _update(_settings.copyWith(soundEffectsEnabled: enabled));
  }

  /// Backward-compatible alias for [setSoundEffectsEnabled].
  void setAudioEnabled(bool enabled) => setSoundEffectsEnabled(enabled);

  void setSoundEffectsVolume(double volume) {
    _update(_settings.copyWith(soundEffectsVolume: volume.clamp(0.1, 1.0)));
  }

  // --- Motion, Reading & Simplified Interface Setters ---

  void setReducedMotion(bool enabled) {
    _update(_settings.copyWith(reducedMotion: enabled));
  }

  void setReadingAssistantEnabled(bool enabled) {
    _update(_settings.copyWith(readingAssistantEnabled: enabled));
  }

  void setSimplifiedInterface(bool enabled) {
    _update(_settings.copyWith(simplifiedInterface: enabled));
  }

  void resetAccessibilityDefaults() {
    _lastHoveredOrFocusedElementId = null;
    _lastSpeechStatus = SpeechStatus.ok;
    unawaited(_speechService.stop());
    final next = AccessibilitySettings(language: _settings.language);
    _update(next);
  }

  // --- Speech Orchestration ---

  /// Speaks an interactive element's label on mouse hover or keyboard focus.
  ///
  /// Avoids repeating the same element while stationary and interrupts any
  /// previous utterance when moving to a new element.
  Future<void> announceInteractive({
    required String elementId,
    required String label,
  }) async {
    if (!_settings.speechEnabled || !_settings.hoverToSpeak) return;
    final trimmed = label.trim();
    if (trimmed.isEmpty) return;
    if (_lastHoveredOrFocusedElementId == elementId) return;

    _lastHoveredOrFocusedElementId = elementId;
    await speakText(trimmed);
  }

  /// Clears hover tracking when pointer exits an interactive target so
  /// returning to it later announces it again cleanly.
  void clearHoverTarget(String elementId) {
    if (_lastHoveredOrFocusedElementId == elementId) {
      _lastHoveredOrFocusedElementId = null;
    }
  }

  /// Speaks arbitrary text immediately using the active language, voice, and
  /// speed (or preview overrides), interrupting prior speech cleanly.
  Future<SpeechResult> speakText(
    String text, {
    AppLanguage? overrideLanguage,
    String? overrideVoiceName,
    double? overrideSpeechRate,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const SpeechResult(spoken: false, status: SpeechStatus.ok);
    }

    final targetLanguage = overrideLanguage ?? _settings.language;
    final voiceName =
        overrideVoiceName ??
        (targetLanguage == AppLanguage.tamil
            ? _settings.tamilVoiceName
            : _settings.englishVoiceName);
    final rate = overrideSpeechRate ?? _settings.speechRate;

    _lastAnnouncement = trimmed;
    final result = await _speechService.speak(
      text: trimmed,
      language: targetLanguage,
      speechRate: rate,
      preferredVoiceName: voiceName,
    );

    if (_lastSpeechStatus != result.status) {
      _lastSpeechStatus = result.status;
      notifyListeners();
    } else {
      notifyListeners();
    }
    return result;
  }

  Future<SpeechResult?> repeatLastAnnouncement() async {
    final last = _lastAnnouncement;
    if (last == null || last.isEmpty) return null;
    return speakText(last);
  }

  Future<void> stopSpeaking() async {
    _lastHoveredOrFocusedElementId = null;
    await _speechService.stop();
  }

  // --- Sound Effects Orchestration ---

  Future<void> playClickSound({double? overrideVolume}) async {
    if (!_settings.soundEffectsEnabled) return;
    await _soundService.playClick(
      volume: overrideVolume ?? _settings.soundEffectsVolume,
    );
  }
}

/// Provides [AccessibilityController] down the widget tree and rebuilds
/// dependents whenever any accessibility or language preference changes.
class AccessibilityScope extends InheritedNotifier<AccessibilityController> {
  const AccessibilityScope({
    super.key,
    required AccessibilityController controller,
    required super.child,
  }) : super(notifier: controller);

  static AccessibilityController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AccessibilityScope>();
    assert(
      scope != null,
      'AccessibilityScope.of() called without an AccessibilityScope ancestor.',
    );
    return scope!.notifier!;
  }

  static AccessibilityController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AccessibilityScope>()
        ?.notifier;
  }
}
