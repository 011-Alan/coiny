import 'package:material_ui/material_ui.dart';

/// Reusable pastel card color combination pairing a gentle card fill,
/// a richer icon badge accent, a soft border, and readable foreground colors.
class AppPastelSwatch {
  const AppPastelSwatch({
    required this.cardFill,
    required this.accentFill,
    required this.border,
    required this.iconColor,
  });

  final Color cardFill;
  final Color accentFill;
  final Color border;
  final Color iconColor;
}

/// Design-system color tokens for Coiny.
///
/// Built around Coiny's warm golden identity (gold, warm yellow, cream) paired
/// with soft pastel accents for secondary elements, cards, and categories.
/// High-contrast tokens preserve WCAG AAA legibility when enabled.
class AppColors {
  const AppColors._();

  // Official Pastel & Golden Palette
  static const Color coral = Color(0xFFFFB6AB);
  static const Color peach = Color(0xFFFFD699);
  static const Color goldenOrange = Color(0xFFFFB74F);
  static const Color softYellow = Color(0xFFFFED85);
  static const Color lightLime = Color(0xFFDDFF87);
  static const Color softGreen = Color(0xFFA5FF9E);
  static const Color mint = Color(0xFF9EFFE4);
  static const Color lightCyan = Color(0xFF9EFFF9);
  static const Color periwinkle = Color(0xFF9EB0FF);
  static const Color lavender = Color(0xFFEDA9FC);
  static const Color gold = Color(0xFFFECC2B);
  static const Color warmGold = Color(0xFFFED746);
  static const Color cream = Color(0xFFFDF6AA);
  static const Color softCoral = Color(0xFFFE7853);
  static const Color deepGold = Color(0xFFCE7703);

  // Derived Warm Neutrals & Readable Foregrounds (WCAG AA+ contrast)
  static const Color backgroundCream = Color(0xFFFFFDF4);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceSoftCream = Color(0xFFFEF6D8);
  static const Color surfaceWarmMuted = Color(0xFFFDF1C6);
  static const Color outlineSoft = Color(0xFFE7D3A3);
  static const Color outlineSubtle = Color(0xFFF0E2BE);

  /// Rich accessible gold-brown for brand headlines & icons on light surfaces.
  static const Color deepGoldText = Color(0xFF945200);
  static const Color textPrimary = Color(0xFF2B2118);
  static const Color textSecondary = Color(0xFF5D4B3A);
  static const Color focusRingStandard = Color(0xFF945200);

  // Legacy aliases retained for compatibility with existing widgets
  static const Color coinGold = gold;
  static const Color coinGoldLight = cream;
  static const Color coinGoldDeep = deepGoldText;

  // Reusable Pastel Swatches for Cards, Profiles, and Grades
  static const AppPastelSwatch goldSwatch = AppPastelSwatch(
    cardFill: Color(0xFFFFF8D9),
    accentFill: warmGold,
    border: Color(0xFFE6BC45),
    iconColor: Color(0xFF6B3C00),
  );

  static const AppPastelSwatch peachSwatch = AppPastelSwatch(
    cardFill: Color(0xFFFFF3E0),
    accentFill: peach,
    border: Color(0xFFE5B878),
    iconColor: Color(0xFF6E3F00),
  );

  static const AppPastelSwatch goldenOrangeSwatch = AppPastelSwatch(
    cardFill: Color(0xFFFFF1DB),
    accentFill: goldenOrange,
    border: Color(0xFFE2A24B),
    iconColor: Color(0xFF663700),
  );

  static const AppPastelSwatch yellowSwatch = AppPastelSwatch(
    cardFill: Color(0xFFFFFBE0),
    accentFill: softYellow,
    border: Color(0xFFE4CF64),
    iconColor: Color(0xFF614700),
  );

  static const AppPastelSwatch limeSwatch = AppPastelSwatch(
    cardFill: Color(0xFFF5FFE0),
    accentFill: lightLime,
    border: Color(0xFFB5DA66),
    iconColor: Color(0xFF365200),
  );

  static const AppPastelSwatch greenSwatch = AppPastelSwatch(
    cardFill: Color(0xFFEBFFE8),
    accentFill: softGreen,
    border: Color(0xFF83D97E),
    iconColor: Color(0xFF145218),
  );

  static const AppPastelSwatch mintSwatch = AppPastelSwatch(
    cardFill: Color(0xFFE8FFF8),
    accentFill: mint,
    border: Color(0xFF7ADBC0),
    iconColor: Color(0xFF0A4F40),
  );

  static const AppPastelSwatch cyanSwatch = AppPastelSwatch(
    cardFill: Color(0xFFE8FFFE),
    accentFill: lightCyan,
    border: Color(0xFF79D8D2),
    iconColor: Color(0xFF084B52),
  );

  static const AppPastelSwatch periwinkleSwatch = AppPastelSwatch(
    cardFill: Color(0xFFEEF1FF),
    accentFill: periwinkle,
    border: Color(0xFF8F9FE6),
    iconColor: Color(0xFF1E2D70),
  );

  static const AppPastelSwatch lavenderSwatch = AppPastelSwatch(
    cardFill: Color(0xFFFBEDFF),
    accentFill: lavender,
    border: Color(0xFFD18EE0),
    iconColor: Color(0xFF541C63),
  );

  static const AppPastelSwatch coralSwatch = AppPastelSwatch(
    cardFill: Color(0xFFFFEFEC),
    accentFill: coral,
    border: Color(0xFFE6988D),
    iconColor: Color(0xFF7A2416),
  );

  static const AppPastelSwatch softCoralSwatch = AppPastelSwatch(
    cardFill: Color(0xFFFFEFEA),
    accentFill: softCoral,
    border: Color(0xFFE07D60),
    iconColor: Color(0xFF5E1B08),
  );

  /// Ordered pastel swatches for cycling across local student profile cards.
  static const List<AppPastelSwatch> profileSwatches = <AppPastelSwatch>[
    goldSwatch,
    coralSwatch,
    mintSwatch,
    periwinkleSwatch,
    peachSwatch,
    lavenderSwatch,
    limeSwatch,
    cyanSwatch,
    greenSwatch,
    goldenOrangeSwatch,
  ];

  // High-Contrast Light Palette (WCAG AAA focused)
  static const Color hcPrimary = Color(0xFF004740);
  static const Color hcOnPrimary = Color(0xFFFFFFFF);
  static const Color hcPrimaryContainer = Color(0xFFFFE599);
  static const Color hcOnPrimaryContainer = Color(0xFF000000);

  static const Color hcSecondary = Color(0xFF003366);
  static const Color hcOnSecondary = Color(0xFFFFFFFF);
  static const Color hcSecondaryContainer = Color(0xFFD9EBFF);
  static const Color hcOnSecondaryContainer = Color(0xFF000000);

  static const Color hcCoinGold = Color(0xFF7A4400);
  static const Color hcCoinGoldSurface = Color(0xFFFFE599);

  static const Color hcBackground = Color(0xFFFFFFFF);
  static const Color hcSurface = Color(0xFFFFFFFF);
  static const Color hcSurfaceMuted = Color(0xFFF0F0F0);
  static const Color hcTextPrimary = Color(0xFF000000);
  static const Color hcTextSecondary = Color(0xFF1A1A1A);
  static const Color hcBorder = Color(0xFF000000);
  static const Color hcFocusRing = Color(0xFFFFB700);

  // High-Contrast Dark Palette (WCAG AAA focused)
  static const Color hcDarkBackground = Color(0xFF0A0A0D);
  static const Color hcDarkSurface = Color(0xFF16161C);
  static const Color hcDarkSurfaceMuted = Color(0xFF23232C);
  static const Color hcDarkPrimary = Color(0xFFFFD43B);
  static const Color hcDarkOnPrimary = Color(0xFF000000);
  static const Color hcDarkPrimaryContainer = Color(0xFF332900);
  static const Color hcDarkOnPrimaryContainer = Color(0xFFFFE885);
  static const Color hcDarkSecondary = Color(0xFF74C0FC);
  static const Color hcDarkOnSecondary = Color(0xFF000000);
  static const Color hcDarkSecondaryContainer = Color(0xFF0F2B46);
  static const Color hcDarkOnSecondaryContainer = Color(0xFFD0EBFF);
  static const Color hcDarkTextPrimary = Color(0xFFFFFFFF);
  static const Color hcDarkTextSecondary = Color(0xFFE9ECEF);
  static const Color hcDarkBorder = Color(0xFFFFFFFF);
  static const Color hcDarkFocusRing = Color(0xFFFFD43B);
}
