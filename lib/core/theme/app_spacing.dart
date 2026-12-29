/// Consistent spacing, corner radii, and touch-target metrics for Coiny.
class AppSpacing {
  const AppSpacing._();

  static const double xxs = 4.0;
  static const double xs = 8.0;
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 44.0;

  // Rounded corner radii
  static const double radiusSm = 12.0;
  static const double radiusMd = 18.0;
  static const double radiusLg = 24.0;
  static const double radiusPill = 999.0;

  // Accessible touch targets (exceeding WCAG 48dp minimum)
  static const double minTouchTarget = 56.0;
  static const double prominentActionMinHeight = 96.0;
  static const double secondaryActionMinHeight = 76.0;
}
