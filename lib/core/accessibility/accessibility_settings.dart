import '../constants/app_constants.dart';
import '../constants/app_strings.dart';

/// Visual contrast theme modes supported by Coiny.
enum ContrastThemeMode {
  standard,
  highContrastLight,
  highContrastDark,
}

/// Named text-size levels for independent body text customization.
enum TextSizeLevel {
  small(0.90),
  medium(1.00),
  large(1.18),
  extraLarge(1.38);

  const TextSizeLevel(this.factor);

  final double factor;

  static TextSizeLevel fromFactor(double factor) {
    TextSizeLevel best = TextSizeLevel.medium;
    double bestDiff = double.infinity;
    for (final level in TextSizeLevel.values) {
      final diff = (level.factor - factor).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        best = level;
      }
    }
    return best;
  }
}

/// Immutable, JSON-serializable snapshot of a student's (or device default's)
/// complete Coiny accessibility preferences.
class AccessibilitySettings {
  const AccessibilitySettings({
    this.contrastMode = ContrastThemeMode.standard,
    this.enhancedContrast = false,
    this.reduceVisualDistractions = false,
    this.brightnessLevel = 1.0,
    this.textSize = TextSizeLevel.medium,
    this.headingScaleFactor = 1.0,
    this.buttonLabelScaleFactor = 1.0,
    this.lineSpacingFactor = 1.0,
    this.letterSpacingExtra = 0.0,
    this.buttonSizeScale = 1.0,
    this.cardSizeScale = 1.0,
    this.iconSizeScale = 1.0,
    this.elementSpacingScale = 1.0,
    this.language = AppLanguage.english,
    this.speechEnabled = false,
    this.hoverToSpeak = false,
    this.speechRate = 1.0,
    this.englishVoiceName,
    this.tamilVoiceName,
    this.soundEffectsEnabled = true,
    this.soundEffectsVolume = 0.65,
    this.reducedMotion = false,
    this.readingAssistantEnabled = false,
    this.simplifiedInterface = false,
  });

  // Visual Accessibility
  final ContrastThemeMode contrastMode;
  final bool enhancedContrast;
  final bool reduceVisualDistractions;
  final double brightnessLevel;

  // Text Customization
  final TextSizeLevel textSize;
  final double headingScaleFactor;
  final double buttonLabelScaleFactor;
  final double lineSpacingFactor;
  final double letterSpacingExtra;

  // Interface Scaling
  final double buttonSizeScale;
  final double cardSizeScale;
  final double iconSizeScale;
  final double elementSpacingScale;

  // Speech & Language
  final AppLanguage language;
  final bool speechEnabled;
  final bool hoverToSpeak;
  final double speechRate;
  final String? englishVoiceName;
  final String? tamilVoiceName;

  // Sound Effects
  final bool soundEffectsEnabled;
  final double soundEffectsVolume;

  // Motion, Reading & Simplified Interface
  final bool reducedMotion;
  final bool readingAssistantEnabled;
  final bool simplifiedInterface;

  // Convenience & backward-compatible getters
  bool get highContrast => contrastMode != ContrastThemeMode.standard;

  bool get isDarkHighContrast =>
      contrastMode == ContrastThemeMode.highContrastDark;

  double get textScaleFactor => textSize.factor;

  bool get audioEnabled => soundEffectsEnabled;

  String? get preferredVoiceForCurrentLanguage => switch (language) {
    AppLanguage.english => englishVoiceName,
    AppLanguage.tamil => tamilVoiceName,
  };

  /// Effective spacing multiplier (boosted gently when simplified interface is on).
  double get effectiveSpacingScale =>
      simplifiedInterface ? (elementSpacingScale * 1.15).clamp(1.0, 1.65) : elementSpacingScale;

  /// Effective button size multiplier (boosted gently in simplified interface).
  double get effectiveButtonScale =>
      simplifiedInterface ? (buttonSizeScale * 1.12).clamp(1.0, 1.45) : buttonSizeScale;

  /// Effective duration for short animations (zero when reduced motion is on).
  Duration get animationDuration =>
      reducedMotion ? Duration.zero : AppConstants.standardAnimationDuration;

  /// Effective duration for route transitions (zero when reduced motion is on).
  Duration get pageTransitionDuration =>
      reducedMotion ? Duration.zero : AppConstants.pageTransitionDuration;

  AppStrings get strings => AppStrings.forLanguage(language);

  AccessibilitySettings copyWith({
    ContrastThemeMode? contrastMode,
    bool? enhancedContrast,
    bool? reduceVisualDistractions,
    double? brightnessLevel,
    TextSizeLevel? textSize,
    double? headingScaleFactor,
    double? buttonLabelScaleFactor,
    double? lineSpacingFactor,
    double? letterSpacingExtra,
    double? buttonSizeScale,
    double? cardSizeScale,
    double? iconSizeScale,
    double? elementSpacingScale,
    AppLanguage? language,
    bool? speechEnabled,
    bool? hoverToSpeak,
    double? speechRate,
    String? englishVoiceName,
    bool clearEnglishVoice = false,
    String? tamilVoiceName,
    bool clearTamilVoice = false,
    bool? soundEffectsEnabled,
    double? soundEffectsVolume,
    bool? reducedMotion,
    bool? readingAssistantEnabled,
    bool? simplifiedInterface,
  }) {
    return AccessibilitySettings(
      contrastMode: contrastMode ?? this.contrastMode,
      enhancedContrast: enhancedContrast ?? this.enhancedContrast,
      reduceVisualDistractions:
          reduceVisualDistractions ?? this.reduceVisualDistractions,
      brightnessLevel: brightnessLevel ?? this.brightnessLevel,
      textSize: textSize ?? this.textSize,
      headingScaleFactor: headingScaleFactor ?? this.headingScaleFactor,
      buttonLabelScaleFactor:
          buttonLabelScaleFactor ?? this.buttonLabelScaleFactor,
      lineSpacingFactor: lineSpacingFactor ?? this.lineSpacingFactor,
      letterSpacingExtra: letterSpacingExtra ?? this.letterSpacingExtra,
      buttonSizeScale: buttonSizeScale ?? this.buttonSizeScale,
      cardSizeScale: cardSizeScale ?? this.cardSizeScale,
      iconSizeScale: iconSizeScale ?? this.iconSizeScale,
      elementSpacingScale: elementSpacingScale ?? this.elementSpacingScale,
      language: language ?? this.language,
      speechEnabled: speechEnabled ?? this.speechEnabled,
      hoverToSpeak: hoverToSpeak ?? this.hoverToSpeak,
      speechRate: speechRate ?? this.speechRate,
      englishVoiceName: clearEnglishVoice
          ? null
          : (englishVoiceName ?? this.englishVoiceName),
      tamilVoiceName: clearTamilVoice
          ? null
          : (tamilVoiceName ?? this.tamilVoiceName),
      soundEffectsEnabled: soundEffectsEnabled ?? this.soundEffectsEnabled,
      soundEffectsVolume: soundEffectsVolume ?? this.soundEffectsVolume,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      readingAssistantEnabled:
          readingAssistantEnabled ?? this.readingAssistantEnabled,
      simplifiedInterface: simplifiedInterface ?? this.simplifiedInterface,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'contrastMode': contrastMode.name,
      'enhancedContrast': enhancedContrast,
      'reduceVisualDistractions': reduceVisualDistractions,
      'brightnessLevel': brightnessLevel,
      'textSize': textSize.name,
      'headingScaleFactor': headingScaleFactor,
      'buttonLabelScaleFactor': buttonLabelScaleFactor,
      'lineSpacingFactor': lineSpacingFactor,
      'letterSpacingExtra': letterSpacingExtra,
      'buttonSizeScale': buttonSizeScale,
      'cardSizeScale': cardSizeScale,
      'iconSizeScale': iconSizeScale,
      'elementSpacingScale': elementSpacingScale,
      'language': language.code,
      'speechEnabled': speechEnabled,
      'hoverToSpeak': hoverToSpeak,
      'speechRate': speechRate,
      'englishVoiceName': englishVoiceName,
      'tamilVoiceName': tamilVoiceName,
      'soundEffectsEnabled': soundEffectsEnabled,
      'soundEffectsVolume': soundEffectsVolume,
      'reducedMotion': reducedMotion,
      'readingAssistantEnabled': readingAssistantEnabled,
      'simplifiedInterface': simplifiedInterface,
    };
  }

  factory AccessibilitySettings.fromJson(Map<String, dynamic> json) {
    ContrastThemeMode parseContrast(Object? raw) {
      if (raw is String) {
        for (final mode in ContrastThemeMode.values) {
          if (mode.name == raw) return mode;
        }
      }
      return ContrastThemeMode.standard;
    }

    TextSizeLevel parseTextSize(Object? raw) {
      if (raw is String) {
        for (final size in TextSizeLevel.values) {
          if (size.name == raw) return size;
        }
      }
      if (raw is num) {
        return TextSizeLevel.fromFactor(raw.toDouble());
      }
      return TextSizeLevel.medium;
    }

    AppLanguage parseLanguage(Object? raw) {
      if (raw == AppLanguage.tamil.code) return AppLanguage.tamil;
      return AppLanguage.english;
    }

    double parseDouble(Object? raw, double fallback, double min, double max) {
      if (raw is num) {
        return raw.toDouble().clamp(min, max);
      }
      return fallback;
    }

    bool parseBool(Object? raw, bool fallback) =>
        raw is bool ? raw : fallback;

    return AccessibilitySettings(
      contrastMode: parseContrast(json['contrastMode']),
      enhancedContrast: parseBool(json['enhancedContrast'], false),
      reduceVisualDistractions: parseBool(
        json['reduceVisualDistractions'],
        false,
      ),
      brightnessLevel: parseDouble(json['brightnessLevel'], 1.0, 0.55, 1.0),
      textSize: parseTextSize(json['textSize']),
      headingScaleFactor: parseDouble(
        json['headingScaleFactor'],
        1.0,
        0.95,
        1.35,
      ),
      buttonLabelScaleFactor: parseDouble(
        json['buttonLabelScaleFactor'],
        1.0,
        0.95,
        1.35,
      ),
      lineSpacingFactor: parseDouble(json['lineSpacingFactor'], 1.0, 1.0, 1.5),
      letterSpacingExtra: parseDouble(
        json['letterSpacingExtra'],
        0.0,
        0.0,
        2.0,
      ),
      buttonSizeScale: parseDouble(json['buttonSizeScale'], 1.0, 1.0, 1.35),
      cardSizeScale: parseDouble(json['cardSizeScale'], 1.0, 1.0, 1.3),
      iconSizeScale: parseDouble(json['iconSizeScale'], 1.0, 1.0, 1.35),
      elementSpacingScale: parseDouble(
        json['elementSpacingScale'],
        1.0,
        1.0,
        1.55,
      ),
      language: parseLanguage(json['language']),
      speechEnabled: parseBool(json['speechEnabled'], false),
      hoverToSpeak: parseBool(json['hoverToSpeak'], false),
      speechRate: parseDouble(json['speechRate'], 1.0, 0.60, 1.50),
      englishVoiceName: json['englishVoiceName'] is String
          ? json['englishVoiceName'] as String
          : null,
      tamilVoiceName: json['tamilVoiceName'] is String
          ? json['tamilVoiceName'] as String
          : null,
      soundEffectsEnabled: parseBool(json['soundEffectsEnabled'], true),
      soundEffectsVolume: parseDouble(
        json['soundEffectsVolume'],
        0.65,
        0.1,
        1.0,
      ),
      reducedMotion: parseBool(json['reducedMotion'], false),
      readingAssistantEnabled: parseBool(
        json['readingAssistantEnabled'],
        false,
      ),
      simplifiedInterface: parseBool(json['simplifiedInterface'], false),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AccessibilitySettings &&
        other.contrastMode == contrastMode &&
        other.enhancedContrast == enhancedContrast &&
        other.reduceVisualDistractions == reduceVisualDistractions &&
        other.brightnessLevel == brightnessLevel &&
        other.textSize == textSize &&
        other.headingScaleFactor == headingScaleFactor &&
        other.buttonLabelScaleFactor == buttonLabelScaleFactor &&
        other.lineSpacingFactor == lineSpacingFactor &&
        other.letterSpacingExtra == letterSpacingExtra &&
        other.buttonSizeScale == buttonSizeScale &&
        other.cardSizeScale == cardSizeScale &&
        other.iconSizeScale == iconSizeScale &&
        other.elementSpacingScale == elementSpacingScale &&
        other.language == language &&
        other.speechEnabled == speechEnabled &&
        other.hoverToSpeak == hoverToSpeak &&
        other.speechRate == speechRate &&
        other.englishVoiceName == englishVoiceName &&
        other.tamilVoiceName == tamilVoiceName &&
        other.soundEffectsEnabled == soundEffectsEnabled &&
        other.soundEffectsVolume == soundEffectsVolume &&
        other.reducedMotion == reducedMotion &&
        other.readingAssistantEnabled == readingAssistantEnabled &&
        other.simplifiedInterface == simplifiedInterface;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    contrastMode,
    enhancedContrast,
    reduceVisualDistractions,
    brightnessLevel,
    textSize,
    headingScaleFactor,
    buttonLabelScaleFactor,
    lineSpacingFactor,
    letterSpacingExtra,
    buttonSizeScale,
    cardSizeScale,
    iconSizeScale,
    elementSpacingScale,
    language,
    speechEnabled,
    hoverToSpeak,
    speechRate,
    englishVoiceName,
    tamilVoiceName,
    soundEffectsEnabled,
    soundEffectsVolume,
    reducedMotion,
    readingAssistantEnabled,
    simplifiedInterface,
  ]);
}
