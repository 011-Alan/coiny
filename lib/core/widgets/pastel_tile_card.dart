import 'package:material_ui/material_ui.dart';

import '../accessibility/accessibility_controller.dart';
import '../accessibility/accessible_interactive.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Reusable, accessible pastel card button used across student flows
/// (Student Home sections, Grade Selection cards, and Student Profile cards).
///
/// Responds dynamically to color/contrast theme, distraction reduction,
/// card/icon scaling, simplified interface, hover/focus speech, reduced
/// motion, sound effects, and keyboard focus traversal.
class PastelTileCard extends StatefulWidget {
  const PastelTileCard({
    super.key,
    required this.title,
    required this.swatch,
    required this.semanticLabel,
    required this.semanticHint,
    required this.scanOrder,
    required this.onPressed,
    this.subtitle,
    this.badgeText,
    this.icon,
    this.leading,
    this.trailingIcon = Icons.arrow_forward_rounded,
    this.centered = false,
    this.minHeight = 148.0,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.speechId,
  }) : assert(
         icon != null || leading != null,
         'Either icon or leading must be provided.',
       );

  final String title;
  final String? subtitle;
  final String? badgeText;
  final IconData? icon;
  final Widget? leading;
  final IconData? trailingIcon;
  final AppPastelSwatch swatch;
  final String semanticLabel;
  final String semanticHint;
  final double scanOrder;
  final VoidCallback onPressed;
  final bool centered;
  final double minHeight;
  final EdgeInsetsGeometry padding;
  final String? speechId;

  @override
  State<PastelTileCard> createState() => _PastelTileCardState();
}

class _PastelTileCardState extends State<PastelTileCard> {
  bool _focused = false;
  bool _hovered = false;

  void _handleActivate() {
    AccessibilityScope.maybeOf(context)?.playClickSound();
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final settings = AccessibilityScope.maybeOf(context)?.settings;
    final highContrast = settings?.highContrast ?? false;
    final isDark = settings?.isDarkHighContrast ?? false;
    final enhanced = settings?.enhancedContrast ?? false;
    final reducedDistractions = settings?.reduceVisualDistractions ?? false;
    final simplified = settings?.simplifiedInterface ?? false;
    final cardScale = settings?.cardSizeScale ?? 1.0;
    final iconScale = settings?.iconSizeScale ?? 1.0;
    final animDuration = settings?.animationDuration ?? Duration.zero;

    final Color backgroundColor = highContrast
        ? (_hovered ? colorScheme.surfaceContainer : colorScheme.surface)
        : (reducedDistractions
              ? (_hovered
                    ? colorScheme.surfaceContainer
                    : colorScheme.surfaceContainerLowest)
              : (_hovered
                    ? Color.alphaBlend(
                        widget.swatch.accentFill.withValues(alpha: 0.28),
                        widget.swatch.cardFill,
                      )
                    : widget.swatch.cardFill));

    final Color restingBorderColor = (highContrast || enhanced)
        ? colorScheme.outline
        : (reducedDistractions ? colorScheme.outline : widget.swatch.border);

    final Color focusRingColor = isDark
        ? AppColors.hcDarkFocusRing
        : (highContrast ? AppColors.hcFocusRing : AppColors.focusRingStandard);

    final Color badgeFill = highContrast
        ? colorScheme.primaryContainer
        : (reducedDistractions
              ? colorScheme.surfaceContainer
              : widget.swatch.accentFill);

    final Color badgeForeground = highContrast
        ? colorScheme.onPrimaryContainer
        : (reducedDistractions ? colorScheme.onSurface : widget.swatch.iconColor);

    final iconBoxDimension = (widget.centered ? 68.0 : 60.0) * iconScale;
    final iconGlyphSize = (widget.centered ? 34.0 : 30.0) * iconScale;

    final Widget iconVisual =
        widget.leading ??
        Container(
          width: iconBoxDimension,
          height: iconBoxDimension,
          decoration: BoxDecoration(
            color: badgeFill,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: (highContrast || enhanced)
                  ? colorScheme.outline
                  : widget.swatch.border.withValues(alpha: 0.7),
              width: (highContrast || enhanced) ? 2.0 : 1.25,
            ),
          ),
          child: Icon(
            widget.icon,
            size: iconGlyphSize,
            color: badgeForeground,
          ),
        );

    final Widget? badgeChip = widget.badgeText == null
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xxs,
            ),
            decoration: BoxDecoration(
              color: highContrast
                  ? colorScheme.surface
                  : colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              border: Border.all(
                color: (highContrast || enhanced)
                    ? colorScheme.outline
                    : widget.swatch.border,
                width: (highContrast || enhanced) ? 2.0 : 1.25,
              ),
            ),
            child: Text(
              widget.badgeText!,
              style: theme.textTheme.labelMedium?.copyWith(
                color: (highContrast || reducedDistractions)
                    ? colorScheme.onSurface
                    : widget.swatch.iconColor,
                fontWeight: FontWeight.w800,
              ),
            ),
          );

    final effectivePadding = widget.padding.resolve(Directionality.of(context));
    final scaledPadding = EdgeInsets.fromLTRB(
      effectivePadding.left * cardScale,
      effectivePadding.top * cardScale,
      effectivePadding.right * cardScale,
      effectivePadding.bottom * cardScale,
    );

    final elementId =
        widget.speechId ??
        'pastel_tile.${widget.key?.toString() ?? widget.title}';

    return FocusTraversalOrder(
      order: NumericFocusOrder(widget.scanOrder),
      child: SpeakOnFocusOrHover(
        elementId: elementId,
        spokenLabel: widget.title,
        child: Semantics(
          button: true,
          enabled: true,
          label: widget.semanticLabel,
          hint: widget.semanticHint,
          excludeSemantics: true,
          child: AnimatedContainer(
            duration: animDuration,
            constraints: BoxConstraints(minHeight: widget.minHeight * cardScale),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(
                color: _focused ? focusRingColor : restingBorderColor,
                width: _focused
                    ? 3.5
                    : (highContrast ? 2.5 : (enhanced ? 2.4 : 1.75)),
              ),
              boxShadow: (highContrast || enhanced || reducedDistractions)
                  ? null
                  : [
                      BoxShadow(
                        color: AppColors.deepGold.withValues(
                          alpha: _hovered ? 0.16 : 0.09,
                        ),
                        blurRadius: _hovered ? 14 : 10,
                        offset: Offset(0, _hovered ? 6 : 4),
                      ),
                    ],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: _handleActivate,
                onFocusChange: (focused) => setState(() => _focused = focused),
                onHover: (hovered) => setState(() => _hovered = hovered),
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                splashFactory: (settings?.reducedMotion ?? false)
                    ? NoSplash.splashFactory
                    : InkRipple.splashFactory,
                child: Padding(
                  padding: scaledPadding,
                  child: widget.centered
                      ? _buildCenteredContent(
                          theme,
                          colorScheme,
                          iconVisual,
                          badgeChip,
                          simplified,
                        )
                      : _buildHorizontalContent(
                          theme,
                          colorScheme,
                          iconVisual,
                          badgeChip,
                          simplified,
                          iconScale,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCenteredContent(
    ThemeData theme,
    ColorScheme colorScheme,
    Widget iconVisual,
    Widget? badgeChip,
    bool simplified,
  ) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (badgeChip != null) ...[
          badgeChip,
          const SizedBox(height: AppSpacing.sm),
        ],
        iconVisual,
        const SizedBox(height: AppSpacing.md),
        Text(
          widget.title,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (widget.subtitle != null && !simplified) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            widget.subtitle!,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHorizontalContent(
    ThemeData theme,
    ColorScheme colorScheme,
    Widget iconVisual,
    Widget? badgeChip,
    bool simplified,
    double iconScale,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        iconVisual,
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (badgeChip != null) ...[
                badgeChip,
                const SizedBox(height: AppSpacing.xs),
              ],
              Text(
                widget.title,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (widget.subtitle != null && !simplified) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  widget.subtitle!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (widget.trailingIcon != null) ...[
          const SizedBox(width: AppSpacing.sm),
          Icon(
            widget.trailingIcon,
            size: 26 * iconScale,
            color: colorScheme.onSurface,
          ),
        ],
      ],
    );
  }
}
