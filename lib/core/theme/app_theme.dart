import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

/// Builds Material 3 themes for Coiny in warm golden pastel and high-contrast
/// modes.
class AppTheme {
  const AppTheme._();

  static ThemeData standard() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.gold,
      onPrimary: AppColors.textPrimary,
      primaryContainer: AppColors.surfaceSoftCream,
      onPrimaryContainer: AppColors.deepGoldText,
      secondary: AppColors.periwinkle,
      onSecondary: AppColors.textPrimary,
      secondaryContainer: Color(0xFFEEF1FF),
      onSecondaryContainer: Color(0xFF1E2D70),
      tertiary: AppColors.deepGoldText,
      onTertiary: Colors.white,
      tertiaryContainer: AppColors.cream,
      onTertiaryContainer: AppColors.deepGoldText,
      error: Color(0xFFB3261E),
      onError: Colors.white,
      surface: AppColors.backgroundCream,
      onSurface: AppColors.textPrimary,
      surfaceContainerLowest: AppColors.surfaceWhite,
      surfaceContainerLow: AppColors.surfaceWhite,
      surfaceContainer: AppColors.surfaceSoftCream,
      surfaceContainerHigh: AppColors.surfaceWarmMuted,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.outlineSoft,
      outlineVariant: AppColors.outlineSubtle,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      highContrast: false,
    );
  }

  static ThemeData highContrast() {
    const colorScheme = ColorScheme(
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

    return _buildTheme(
      colorScheme: colorScheme,
      highContrast: true,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required bool highContrast,
  }) {
    final borderWidth = highContrast ? 2.5 : 1.5;
    final focusColor = highContrast
        ? AppColors.hcFocusRing
        : AppColors.focusRingStandard;

    final baseTextTheme = Typography.material2021().black.apply(
      bodyColor: colorScheme.onSurface,
      displayColor: colorScheme.onSurface,
    );

    final textTheme = baseTextTheme.copyWith(
      displaySmall: baseTextTheme.displaySmall?.copyWith(
        fontSize: 36,
        fontWeight: FontWeight.w800,
        height: 1.2,
        letterSpacing: -0.4,
      ),
      headlineMedium: baseTextTheme.headlineMedium?.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        height: 1.25,
      ),
      headlineSmall: baseTextTheme.headlineSmall?.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
      titleLarge: baseTextTheme.titleLarge?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
      titleMedium: baseTextTheme.titleMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.35,
      ),
      bodyLarge: baseTextTheme.bodyLarge?.copyWith(
        fontSize: 17,
        fontWeight: highContrast ? FontWeight.w600 : FontWeight.w500,
        height: 1.45,
      ),
      bodyMedium: baseTextTheme.bodyMedium?.copyWith(
        fontSize: 15,
        fontWeight: highContrast ? FontWeight.w600 : FontWeight.w400,
        height: 1.45,
      ),
      labelLarge: baseTextTheme.labelLarge?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.25,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      textTheme: textTheme,
      focusColor: focusColor.withValues(alpha: 0.25),
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: colorScheme.onSurface,
        ),
        shape: highContrast
            ? Border(
                bottom: BorderSide(
                  color: colorScheme.outline,
                  width: 2,
                ),
              )
            : Border(
                bottom: BorderSide(
                  color: colorScheme.outlineVariant,
                  width: 1,
                ),
              ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLowest,
        elevation: highContrast ? 0 : 1,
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
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll<Size>(
            Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
          ),
          padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
            EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
          ),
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
              return BorderSide(color: colorScheme.outline, width: 2.5);
            }
            return const BorderSide(color: AppColors.deepGold, width: 1.5);
          }),
          textStyle: WidgetStatePropertyAll<TextStyle?>(textTheme.labelLarge),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll<Size>(
            Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
          ),
          padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
            EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
          ),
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
        trackOutlineColor: WidgetStatePropertyAll<Color>(
          highContrast ? colorScheme.outline : colorScheme.outline,
        ),
        trackOutlineWidth: WidgetStatePropertyAll<double>(borderWidth),
      ),
    );
  }
}
