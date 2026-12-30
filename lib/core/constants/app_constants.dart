/// Core application constants shared across Coiny.
class AppConstants {
  const AppConstants._();

  static const String appName = 'Coiny';
  static const String defaultTagline = 'A Little World of Money & Learning';

  /// Discrete scale options (no drag sliders required).
  static const List<double> headingScaleOptions = <double>[1.0, 1.15, 1.30];
  static const List<double> buttonLabelScaleOptions = <double>[1.0, 1.15, 1.30];
  static const List<double> lineSpacingOptions = <double>[1.0, 1.2, 1.4];
  static const List<double> letterSpacingOptions = <double>[0.0, 0.6, 1.4];

  static const List<double> buttonSizeScaleOptions = <double>[1.0, 1.15, 1.30];
  static const List<double> cardSizeScaleOptions = <double>[1.0, 1.12, 1.25];
  static const List<double> iconSizeScaleOptions = <double>[1.0, 1.15, 1.30];
  static const List<double> elementSpacingScaleOptions = <double>[
    1.0,
    1.25,
    1.50,
  ];

  /// In-app visual brightness comfort presets (never alters OS brightness).
  static const List<double> brightnessOptions = <double>[
    0.55,
    0.70,
    0.85,
    1.0,
  ];

  /// Speech speed presets from slower to faster.
  static const List<double> speechRateOptions = <double>[
    0.65,
    0.85,
    1.0,
    1.2,
    1.4,
  ];

  /// Sound-effect volume presets.
  static const List<double> soundVolumeOptions = <double>[
    0.25,
    0.50,
    0.75,
    1.0,
  ];

  static const double defaultTextScale = 1.0;

  /// Responsive layout breakpoints (logical pixels).
  static const double compactBreakpoint = 600.0;
  static const double expandedBreakpoint = 920.0;

  /// Maximum readable content widths on tablets and desktop windows.
  static const double narrowContentMaxWidth = 680.0;
  static const double wideContentMaxWidth = 980.0;

  /// Motion durations (collapsed to zero when reduced motion is enabled).
  static const Duration standardAnimationDuration = Duration(milliseconds: 200);
  static const Duration pageTransitionDuration = Duration(milliseconds: 220);
}
