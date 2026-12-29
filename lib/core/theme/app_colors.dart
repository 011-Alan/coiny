import 'package:material_ui/material_ui.dart';

/// Design-system color tokens for Coiny.
///
/// The standard palette is warm, calm, and child-friendly with WCAG AA+
/// contrast. The high-contrast palette increases contrast to WCAG AAA levels
/// with crisp borders and unmistakable focus indicators.
class AppColors {
  const AppColors._();

  // Standard (Friendly & Calm) Palette
  static const Color primaryTeal = Color(0xFF1A6E67);
  static const Color primaryTealDark = Color(0xFF12524C);
  static const Color primaryTealContainer = Color(0xFFD6F0EC);
  static const Color onPrimaryTealContainer = Color(0xFF0A3834);

  static const Color coinGold = Color(0xFFE09F24);
  static const Color coinGoldLight = Color(0xFFFFF1CE);
  static const Color coinGoldDeep = Color(0xFF6B4700);

  static const Color teacherBlue = Color(0xFF2F5E94);
  static const Color teacherBlueContainer = Color(0xFFE1EEFC);
  static const Color onTeacherBlueContainer = Color(0xFF133357);

  static const Color backgroundCream = Color(0xFFFAF8F3);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF2EDE3);
  static const Color outlineSoft = Color(0xFFD5CCBC);

  static const Color textPrimary = Color(0xFF1C2729);
  static const Color textSecondary = Color(0xFF47575B);

  static const Color focusRingStandard = Color(0xFF0F4C46);

  // High-Contrast Palette (WCAG AAA focused)
  static const Color hcPrimary = Color(0xFF004740);
  static const Color hcOnPrimary = Color(0xFFFFFFFF);
  static const Color hcPrimaryContainer = Color(0xFFCCF2ED);
  static const Color hcOnPrimaryContainer = Color(0xFF000000);

  static const Color hcSecondary = Color(0xFF003366);
  static const Color hcOnSecondary = Color(0xFFFFFFFF);
  static const Color hcSecondaryContainer = Color(0xFFD9EBFF);
  static const Color hcOnSecondaryContainer = Color(0xFF000000);

  static const Color hcCoinGold = Color(0xFF996300);
  static const Color hcCoinGoldSurface = Color(0xFFFFE599);

  static const Color hcBackground = Color(0xFFFFFFFF);
  static const Color hcSurface = Color(0xFFFFFFFF);
  static const Color hcSurfaceMuted = Color(0xFFF0F0F0);
  static const Color hcTextPrimary = Color(0xFF000000);
  static const Color hcTextSecondary = Color(0xFF1A1A1A);
  static const Color hcBorder = Color(0xFF000000);
  static const Color hcFocusRing = Color(0xFFFFB700);
}
