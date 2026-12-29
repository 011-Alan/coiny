import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import '../constants/app_strings.dart';
import 'accessibility_settings.dart';

/// Holds and mutates [AccessibilitySettings] using Flutter's built-in
/// [ChangeNotifier] so no external state-management dependency is required.
class AccessibilityController extends ChangeNotifier {
  AccessibilityController({
    AccessibilitySettings initialSettings = const AccessibilitySettings(),
  }) : _settings = initialSettings;

  AccessibilitySettings _settings;

  AccessibilitySettings get settings => _settings;

  AppStrings get strings => _settings.strings;

  void setTextScaleFactor(double factor) {
    final clamped = factor.clamp(
      AppConstants.textScaleOptions.first,
      AppConstants.textScaleOptions.last,
    );
    if (_settings.textScaleFactor == clamped) return;
    _settings = _settings.copyWith(textScaleFactor: clamped);
    notifyListeners();
  }

  void setHighContrast(bool enabled) {
    if (_settings.highContrast == enabled) return;
    _settings = _settings.copyWith(highContrast: enabled);
    notifyListeners();
  }

  void setReducedMotion(bool enabled) {
    if (_settings.reducedMotion == enabled) return;
    _settings = _settings.copyWith(reducedMotion: enabled);
    notifyListeners();
  }

  void setAudioEnabled(bool enabled) {
    if (_settings.audioEnabled == enabled) return;
    _settings = _settings.copyWith(audioEnabled: enabled);
    notifyListeners();
  }

  void setLanguage(AppLanguage language) {
    if (_settings.language == language) return;
    _settings = _settings.copyWith(language: language);
    notifyListeners();
  }

  void resetAccessibilityDefaults() {
    // Keep the chosen language while resetting accessibility overrides.
    final next = AccessibilitySettings(language: _settings.language);
    if (_settings == next) return;
    _settings = next;
    notifyListeners();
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
    final scope =
        context.dependOnInheritedWidgetOfExactType<AccessibilityScope>();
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
