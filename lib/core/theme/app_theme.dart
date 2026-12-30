import 'package:material_ui/material_ui.dart';

import '../accessibility/accessibility_settings.dart';
import 'app_colors.dart';
import 'app_spacing.dart';

/// Builds Material 3 themes for Coiny dynamically driven by the active
/// [AccessibilitySettings] (color theme, enhanced contrast, distraction
/// reduction, independent text customization, and interface scaling).
class AppTheme {
  const AppTheme._();

  static ThemeData standard() => fromSettings(const AccessibilitySettings());

  static ThemeData highContrast() => fromSettings(
    const AccessibilitySettings(
      contrastMode: ContrastThemeMode.highContrastLight,
    ),
  );

  static ThemeData highContrastDark() => fromSettings(
    const AccessibilitySettings(
      contrastMode: ContrastThemeMode.highContrastDark,
    ),
  );

  static ThemeData fromSettings(AccessibilitySettings settings) {
    final colorScheme = switch (settings.contrastMode) {
      ContrastThemeMode.standard => _standardColorScheme(settings),
      ContrastThemeMode.highContrastLight => _highContrastLightColorScheme(),
      ContrastThemeMode.highContrastDark => _highContrastDarkColorScheme(),
    };

    return _buildTheme(
      colorScheme: colorScheme,
      settings: settings,
    );
  }

  static ColorScheme _standardColorScheme(AccessibilitySettings settings) {
    final enhanced = settings.enhancedContrast;
    final reducedDistractions = settings.reduceVisualDistractions;
    return ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.gold,
      onPrimary: AppColors.textPrimary,
      primaryContainer: reducedDistractions
          ? const Color(0xFFF6F2E7)
          : AppColors.surfaceSoftCream,
      onPrimaryContainer: AppColors.deepGoldText,
      secondary: AppColors.periwinkle,
      onSecondary: AppColors.textPrimary,
      secondaryContainer: reducedDistractions
          ? const Color(0xFFF0F2F7)
          : const Color(0xFFEEF1FF),
      onSecondaryContainer: const Color(0xFF1E2D70),
      tertiary: enhanced ? const Color(0xFF6B3900) : AppColors.deepGoldText,
      onTertiary: Colors.white,
      tertiaryContainer: AppColors.cream,
      onTertiaryContainer: AppColors.deepGoldText,
      error: const Color(0xFFB3261E),
      onError: Colors.white,
      surface: reducedDistractions
          ? const Color(0xFFFCFBF8)
          : AppColors.backgroundCream,
      onSurface: enhanced ? Colors.black : AppColors.textPrimary,
      surfaceContainerLowest: AppColors.surfaceWhite,
      surfaceContainerLow: AppColors.surfaceWhite,
      surfaceContainer: reducedDistractions
          ? const Color(0xFFF3F0E8)
          : AppColors.surfaceSoftCream,
      surfaceContainerHigh: reducedDistractions
          ? const Color(0xFFEBE6DB)
          : AppColors.surfaceWarmMuted,
      onSurfaceVariant: enhanced
          ? const Color(0xFF2B2118)
          : AppColors.textSecondary,
      outline: enhanced ? const Color(0xFF7A561E) : AppColors.outlineSoft,
      outlineVariant: enhanced
          ? const Color(0xFF9C773B)
          : AppColors.outlineSubtle,
    );
  }

  static ColorScheme _highContrastLightColorScheme() {
    return const ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.hcPrimary,
      onPrimary: AppColors.hcOnPrimary,
      primaryContainer: AppColors.hcPrimaryContainer,
      onPrimaryContainer: AppColors.hcOnPrimaryContainer,
      secondary: AppColors.hcSecondary,
      onSecondary: AppColors.hcOnSecondary,
      secondaryContainer: AppColors.hcSecondaryContainer,
      onSecondaryContainer: AppColors.hcOnSecondaryContainer,
      tertiary: AppColors.hcCoinGold,
      onTertiary: Colors.white,
      tertiaryContainer: AppColors.hcCoinGoldSurface,
      onTertiaryContainer: AppColors.hcTextPrimary,
      error: Color(0xFF9E0000),
      onError: Colors.white,
      surface: AppColors.hcBackground,
      onSurface: AppColors.hcTextPrimary,
      surfaceContainerLowest: AppColors.hcSurface,
      surfaceContainerLow: AppColors.hcSurface,
      surfaceContainer: AppColors.hcSurfaceMuted,
      surfaceContainerHigh: AppColors.hcSurfaceMuted,
      onSurfaceVariant: AppColors.hcTextSecondary,
      outline: AppColors.hcBorder,
      outlineVariant: AppColors.hcBorder,
    );
  }

  static ColorScheme _highContrastDarkColorScheme() {
    return const ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.hcDarkPrimary,
      onPrimary: AppColors.hcDarkOnPrimary,
      primaryContainer: AppColors.hcDarkPrimaryContainer,
      onPrimaryContainer: AppColors.hcDarkOnPrimaryContainer,
      secondary: AppColors.hcDarkSecondary,
      onSecondary: AppColors.hcDarkOnSecondary,
      secondaryContainer: AppColors.hcDarkSecondaryContainer,
      onSecondaryContainer: AppColors.hcDarkOnSecondaryContainer,
      tertiary: AppColors.hcDarkPrimary,
      onTertiary: AppColors.hcDarkOnPrimary,
      tertiaryContainer: AppColors.hcDarkPrimaryContainer,
      onTertiaryContainer: AppColors.hcDarkOnPrimaryContainer,
      error: Color(0xFFFF6B6B),
      onError: Colors.black,
      surface: AppColors.hcDarkBackground,
      onSurface: AppColors.hcDarkTextPrimary,
      surfaceContainerLowest: AppColors.hcDarkSurface,
      surfaceContainerLow: AppColors.hcDarkSurface,
      surfaceContainer: AppColors.hcDarkSurfaceMuted,
      surfaceContainerHigh: AppColors.hcDarkSurfaceMuted,
      onSurfaceVariant: AppColors.hcDarkTextSecondary,
      outline: AppColors.hcDarkBorder,
      outlineVariant: AppColors.hcDarkBorder,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required AccessibilitySettings settings,
  }) {
    final highContrast = settings.highContrast;
    final isDark = settings.isDarkHighContrast;
    final enhanced = settings.enhancedContrast;
    final reducedDistractions = settings.reduceVisualDistractions;

    final borderWidth = highContrast
        ? (enhanced ? 3.2 : 2.5)
        : (enhanced ? 2.4 : 1.5);

    final focusColor = isDark
        ? AppColors.hcDarkFocusRing
        : (highContrast ? AppColors.hcFocusRing : AppColors.focusRingStandard);

    final headingScale = settings.headingScaleFactor;
    final buttonLabelScale = settings.buttonLabelScaleFactor;
    final lineScale = settings.lineSpacingFactor;
    final extraLetterSpacing = settings.letterSpacingExtra;
    final extraWordSpacing = extraLetterSpacing * 1.5;

    final buttonScale = settings.effectiveButtonScale;
    final iconScale = settings.iconSizeScale;

    final baseTypography = isDark
        ? Typography.material2021().white
        : Typography.material2021().black;
    final baseTextTheme = baseTypography.apply(
      bodyColor: colorScheme.onSurface,
      displayColor: colorScheme.onSurface,
    );

    final textTheme = baseTextTheme.copyWith(
      displaySmall: baseTextTheme.displaySmall?.copyWith(
        fontSize: 36 * headingScale,
        fontWeight: FontWeight.w800,
        height: 1.2 * lineScale,
        letterSpacing: -0.4 + extraLetterSpacing,
        wordSpacing: extraWordSpacing,
      ),
      headlineMedium: baseTextTheme.headlineMedium?.copyWith(
        fontSize: 28 * headingScale,
        fontWeight: FontWeight.w800,
        height: 1.25 * lineScale,
        letterSpacing: extraLetterSpacing,
        wordSpacing: extraWordSpacing,
      ),
      headlineSmall: baseTextTheme.headlineSmall?.copyWith(
        fontSize: 24 * headingScale,
        fontWeight: FontWeight.w700,
        height: 1.3 * lineScale,
        letterSpacing: extraLetterSpacing,
        wordSpacing: extraWordSpacing,
      ),
      titleLarge: baseTextTheme.titleLarge?.copyWith(
        fontSize: 22 * headingScale,
        fontWeight: FontWeight.w700,
        height: 1.3 * lineScale,
        letterSpacing: extraLetterSpacing,
        wordSpacing: extraWordSpacing,
      ),
      titleMedium: baseTextTheme.titleMedium?.copyWith(
        fontSize: 18 * headingScale,
        fontWeight: FontWeight.w700,
        height: 1.35 * lineScale,
        letterSpacing: extraLetterSpacing,
        wordSpacing: extraWordSpacing,
      ),
      bodyLarge: baseTextTheme.bodyLarge?.copyWith(
        fontSize: 17,
        fontWeight: (highContrast || enhanced)
            ? FontWeight.w600
            : FontWeight.w500,
        height: 1.45 * lineScale,
        letterSpacing: extraLetterSpacing,
        wordSpacing: extraWordSpacing,
      ),
      bodyMedium: baseTextTheme.bodyMedium?.copyWith(
        fontSize: 15,
        fontWeight: (highContrast || enhanced)
            ? FontWeight.w600
            : FontWeight.w400,
        height: 1.45 * lineScale,
        letterSpacing: extraLetterSpacing,
        wordSpacing: extraWordSpacing,
      ),
      labelLarge: baseTextTheme.labelLarge?.copyWith(
        fontSize: 16 * buttonLabelScale,
        fontWeight: FontWeight.w700,
        height: 1.25 * lineScale,
        letterSpacing: extraLetterSpacing,
        wordSpacing: extraWordSpacing,
      ),
      labelMedium: baseTextTheme.labelMedium?.copyWith(
        fontSize: 13 * buttonLabelScale,
        fontWeight: FontWeight.w700,
        height: 1.25 * lineScale,
        letterSpacing: extraLetterSpacing,
        wordSpacing: extraWordSpacing,
      ),
    );

    final minButtonSize = Size(
      AppSpacing.minTouchTarget * buttonScale.clamp(1.0, 1.25),
      AppSpacing.minTouchTarget * buttonScale,
    );
    final buttonPadding = EdgeInsets.symmetric(
      horizontal: (AppSpacing.md * buttonScale).clamp(16.0, 22.0),
      vertical: AppSpacing.md * buttonScale,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      textTheme: textTheme,
      focusColor: focusColor.withValues(alpha: 0.25),
      visualDensity: VisualDensity.standard,
      iconTheme: IconThemeData(
        size: 24 * iconScale,
        color: colorScheme.onSurface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: colorScheme.onSurface,
        ),
        shape: Border(
          bottom: BorderSide(
            color: (highContrast || enhanced)
                ? colorScheme.outline
                : colorScheme.outlineVariant,
            width: (highContrast || enhanced) ? 2.0 : 1.0,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLowest,
        elevation: (highContrast || enhanced || reducedDistractions) ? 0 : 1,
        shadowColor: AppColors.deepGold.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          side: BorderSide(
            color: colorScheme.outline,
            width: borderWidth,
          ),
        ),
        margin: EdgeInsets.zero,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          side: BorderSide(
            color: colorScheme.outline,
            width: borderWidth,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll<Size>(minButtonSize),
          padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(buttonPadding),
          backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.disabled)) {
              return colorScheme.surfaceContainerHigh;
            }
            return colorScheme.primary;
          }),
          foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.disabled)) {
              return colorScheme.onSurfaceVariant.withValues(alpha: 0.5);
            }
            return colorScheme.onPrimary;
          }),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
          ),
          side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: focusColor, width: 3.5);
            }
            if (states.contains(WidgetState.disabled)) {
              return BorderSide(
                color: colorScheme.outlineVariant,
                width: borderWidth,
              );
            }
            if (highContrast) {
              return BorderSide(color: colorScheme.outline, width: borderWidth);
            }
            return BorderSide(
              color: enhanced ? colorScheme.outline : AppColors.deepGold,
              width: borderWidth,
            );
          }),
          textStyle: WidgetStatePropertyAll<TextStyle?>(textTheme.labelLarge),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll<Size>(minButtonSize),
          padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(buttonPadding),
          backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.disabled)) {
              return colorScheme.surfaceContainer.withValues(alpha: 0.6);
            }
            return colorScheme.surfaceContainerLowest;
          }),
          foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.disabled)) {
              return colorScheme.onSurfaceVariant.withValues(alpha: 0.45);
            }
            return colorScheme.onSurface;
          }),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
          ),
          side: WidgetStateProperty.resolveWith<BorderSide>((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: focusColor, width: 3.5);
            }
            if (states.contains(WidgetState.disabled)) {
              return BorderSide(
                color: colorScheme.outlineVariant,
                width: borderWidth,
              );
            }
            return BorderSide(
              color: colorScheme.outline,
              width: borderWidth,
            );
          }),
          textStyle: WidgetStatePropertyAll<TextStyle?>(textTheme.labelLarge),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return highContrast ? colorScheme.onPrimary : Colors.white;
          }
          return highContrast ? colorScheme.onSurface : AppColors.deepGoldText;
        }),
        trackColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return highContrast ? colorScheme.primary : AppColors.deepGold;
          }
          return colorScheme.surfaceContainer;
        }),
        trackOutlineColor: WidgetStatePropertyAll<Color>(colorScheme.outline),
        trackOutlineWidth: WidgetStatePropertyAll<double>(borderWidth),
      ),
    );
  }
}
