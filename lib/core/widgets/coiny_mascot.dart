import 'package:material_ui/material_ui.dart';

import '../accessibility/accessibility_controller.dart';
import '../constants/app_assets.dart';
import '../constants/app_constants.dart';
import '../layout/responsive_scaffold.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Standard display sizes for the official Coiny mascot across screens.
enum CoinyMascotSize {
  /// Compact companion badge (e.g., headers and settings intro).
  small,

  /// Balanced illustration size for placeholder and feature cards.
  medium,

  /// Large brand emblem.
  large,

  /// Prominent hero mascot for the Welcome screen.
  hero,
}

/// Optional wrapper hook allowing future milestones to attach gentle
/// animations (e.g., idle bounce or celebration) without changing call sites.
typedef CoinyMascotAnimationBuilder =
    Widget Function(BuildContext context, Widget child);

/// Reusable widget displaying the official Coiny logo and mascot.
///
/// Preserves the original image design, colours, and 1:1 proportions using
/// [BoxFit.contain] with no cropping or color tinting, while scaling smoothly
/// across Android phones, Android tablets, and Windows desktop windows.
class CoinyMascot extends StatelessWidget {
  const CoinyMascot({
    super.key,
    this.size = CoinyMascotSize.medium,
    this.customSize,
    this.showFrame = true,
    this.semanticLabel,
    this.excludeFromSemantics = false,
    this.heroTag,
    this.animationBuilder,
  });

  final CoinyMascotSize size;

  /// Optional explicit square dimension in logical pixels.
  final double? customSize;

  /// Wraps the mascot in a clean rounded white frame with subtle border so
  /// it harmonizes with non-white surfaces (such as the warm cream background).
  final bool showFrame;

  /// Custom screen-reader label; defaults to the localized Coiny mascot label.
  final String? semanticLabel;

  /// Set to `true` when an ancestor [Semantics] node already describes the logo.
  final bool excludeFromSemantics;

  /// Optional [Hero] tag for smooth transitions when reduced motion is off.
  final String? heroTag;

  /// Optional animation wrapper hook (automatically bypassed when reduced
  /// motion is enabled).
  final CoinyMascotAnimationBuilder? animationBuilder;

  double _resolveDimension(BuildContext context) {
    if (customSize != null) return customSize!;

    final mediaQuery = MediaQuery.of(context);
    final sizeClass = viewportSizeClassForWidth(mediaQuery.size.width);
    final isShortLandscape =
        mediaQuery.size.height < 480 &&
        mediaQuery.size.width > mediaQuery.size.height;

    return switch (size) {
      CoinyMascotSize.small => switch (sizeClass) {
        ViewportSizeClass.compact => 52.0,
        ViewportSizeClass.medium => 58.0,
        ViewportSizeClass.expanded => 64.0,
      },
      CoinyMascotSize.medium => switch (sizeClass) {
        ViewportSizeClass.compact => isShortLandscape ? 80.0 : 96.0,
        ViewportSizeClass.medium => 112.0,
        ViewportSizeClass.expanded => 124.0,
      },
      CoinyMascotSize.large => switch (sizeClass) {
        ViewportSizeClass.compact => isShortLandscape ? 104.0 : 124.0,
        ViewportSizeClass.medium => 140.0,
        ViewportSizeClass.expanded => 156.0,
      },
      CoinyMascotSize.hero => switch (sizeClass) {
        ViewportSizeClass.compact => isShortLandscape ? 112.0 : 144.0,
        ViewportSizeClass.medium => 160.0,
        ViewportSizeClass.expanded => 180.0,
      },
    };
  }

  @override
  Widget build(BuildContext context) {
    final controller = AccessibilityScope.maybeOf(context);
    final settings = controller?.settings;
    final highContrast = settings?.highContrast ?? false;
    final reducedMotion = settings?.reducedMotion ?? false;
    final colorScheme = Theme.of(context).colorScheme;

    final dimension = _resolveDimension(context);
    final resolvedLabel =
        semanticLabel ?? controller?.strings.mascotSemanticLabel ?? AppConstants.appName;

    Widget artwork = AspectRatio(
      aspectRatio: 1.0,
      child: Image.asset(
        AppAssets.coinyLogo,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        semanticLabel: excludeFromSemantics ? null : resolvedLabel,
        excludeFromSemantics: excludeFromSemantics,
      ),
    );

    if (showFrame) {
      final framePadding = dimension >= 120 ? AppSpacing.sm : AppSpacing.xs;
      artwork = Container(
        width: dimension,
        height: dimension,
        padding: EdgeInsets.all(framePadding),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(
            dimension >= 120 ? AppSpacing.radiusLg : AppSpacing.radiusMd,
          ),
          border: Border.all(
            color: highContrast ? AppColors.hcBorder : colorScheme.outlineVariant,
            width: highContrast ? 2.5 : 1.5,
          ),
          boxShadow: highContrast
              ? null
              : [
                  BoxShadow(
                    color: AppColors.coinGold.withValues(alpha: 0.16),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: artwork,
      );
    } else {
      artwork = Container(
        width: dimension,
        height: dimension,
        decoration: highContrast
            ? BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: AppColors.hcBorder, width: 2),
              )
            : null,
        padding: highContrast ? const EdgeInsets.all(AppSpacing.xxs) : null,
        child: artwork,
      );
    }

    if (animationBuilder != null && !reducedMotion) {
      artwork = animationBuilder!(context, artwork);
    }

    if (heroTag != null && !reducedMotion) {
      artwork = Hero(
        tag: heroTag!,
        child: artwork,
      );
    }

    return artwork;
  }
}
