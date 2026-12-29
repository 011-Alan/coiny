/// Core application constants shared across Coiny.
class AppConstants {
  const AppConstants._();

  static const String appName = 'Coiny';
  static const String defaultTagline = 'A Little World of Money & Learning';

  /// Supported discrete text scale options (no drag slider required).
  static const List<double> textScaleOptions = <double>[
    1.0,
    1.15,
    1.3,
    1.5,
  ];

  static const double defaultTextScale = 1.0;

  /// Responsive layout breakpoints (logical pixels).
  static const double compactBreakpoint = 600.0;
  static const double expandedBreakpoint = 920.0;

  /// Maximum readable content widths on tablets and desktop windows.
  static const double narrowContentMaxWidth = 640.0;
  static const double wideContentMaxWidth = 980.0;

  /// Motion durations (collapsed to zero when reduced motion is enabled).
  static const Duration standardAnimationDuration = Duration(milliseconds: 200);
  static const Duration pageTransitionDuration = Duration(milliseconds: 220);
}
