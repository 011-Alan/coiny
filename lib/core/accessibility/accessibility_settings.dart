import '../constants/app_constants.dart';
import '../constants/app_strings.dart';

/// Immutable snapshot of Coiny's active accessibility and language preferences.
class AccessibilitySettings {
  const AccessibilitySettings({
    this.textScaleFactor = AppConstants.defaultTextScale,
    this.highContrast = false,
    this.reducedMotion = false,
    this.audioEnabled = true,
    this.language = AppLanguage.english,
  });

  final double textScaleFactor;
  final bool highContrast;
  final bool reducedMotion;
  final bool audioEnabled;
  final AppLanguage language;

  /// Effective duration for short animations (zero when reduced motion is on).
  Duration get animationDuration => reducedMotion
      ? Duration.zero
      : AppConstants.standardAnimationDuration;

  /// Effective duration for route transitions (zero when reduced motion is on).
  Duration get pageTransitionDuration =>
      reducedMotion ? Duration.zero : AppConstants.pageTransitionDuration;

  AppStrings get strings => AppStrings.forLanguage(language);

  AccessibilitySettings copyWith({
    double? textScaleFactor,
    bool? highContrast,
    bool? reducedMotion,
    bool? audioEnabled,
    AppLanguage? language,
  }) {
    return AccessibilitySettings(
      textScaleFactor: textScaleFactor ?? this.textScaleFactor,
      highContrast: highContrast ?? this.highContrast,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      audioEnabled: audioEnabled ?? this.audioEnabled,
      language: language ?? this.language,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AccessibilitySettings &&
        other.textScaleFactor == textScaleFactor &&
        other.highContrast == highContrast &&
        other.reducedMotion == reducedMotion &&
        other.audioEnabled == audioEnabled &&
        other.language == language;
  }

  @override
  int get hashCode => Object.hash(
        textScaleFactor,
        highContrast,
        reducedMotion,
        audioEnabled,
        language,
      );
}
