import 'package:material_ui/material_ui.dart';

import '../accessibility/accessibility_controller.dart';
import '../accessibility/audio_feedback.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Reusable, accessible pastel card button used across student flows
/// (Student Home sections, Grade Selection cards, and Student Profile cards).
///
/// Adapts automatically to high-contrast mode, reduced motion, audio feedback,
/// hover states, and Windows keyboard focus traversal.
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

  @override
  State<PastelTileCard> createState() => _PastelTileCardState();
}

class _PastelTileCardState extends State<PastelTileCard> {
  bool _focused = false;
  bool _hovered = false;

  void _handleActivate() {
    final controller = AccessibilityScope.maybeOf(context);
    if (controller != null) {
      AudioFeedback.onPrimaryAction(controller.settings);
    }
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final settings = AccessibilityScope.maybeOf(context)?.settings;
    final highContrast = settings?.highContrast ?? false;
    final animDuration = settings?.animationDuration ?? Duration.zero;

    final Color backgroundColor = highContrast
        ? (_hovered ? colorScheme.surfaceContainer : colorScheme.surface)
        : (_hovered
              ? Color.alphaBlend(
                  widget.swatch.accentFill.withValues(alpha: 0.28),
                  widget.swatch.cardFill,
                )
              : widget.swatch.cardFill);

    final Color restingBorderColor = highContrast
        ? colorScheme.outline
        : widget.swatch.border;

    final Color focusRingColor = highContrast
        ? AppColors.hcFocusRing
        : AppColors.focusRingStandard;

    final Color badgeFill = highContrast
        ? colorScheme.primaryContainer
        : widget.swatch.accentFill;

    final Color badgeForeground = highContrast
        ? colorScheme.onPrimaryContainer
        : widget.swatch.iconColor;

    final Widget iconVisual =
        widget.leading ??
        Container(
          width: widget.centered ? 68 : 60,
          height: widget.centered ? 68 : 60,
          decoration: BoxDecoration(
            color: badgeFill,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: highContrast
                  ? colorScheme.outline
                  : widget.swatch.border.withValues(alpha: 0.7),
              width: highContrast ? 2.0 : 1.25,
            ),
          ),
          child: Icon(
            widget.icon,
            size: widget.centered ? 34 : 30,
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
              color: highContrast ? colorScheme.surface : Colors.white,
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              border: Border.all(
                color: highContrast
                    ? colorScheme.outline
                    : widget.swatch.border,
                width: highContrast ? 2.0 : 1.25,
              ),
            ),
            child: Text(
              widget.badgeText!,
              style: theme.textTheme.labelMedium?.copyWith(
                color: highContrast
                    ? colorScheme.onSurface
                    : widget.swatch.iconColor,
                fontWeight: FontWeight.w800,
              ),
            ),
          );

    return FocusTraversalOrder(
      order: NumericFocusOrder(widget.scanOrder),
      child: Semantics(
        button: true,
        enabled: true,
        label: widget.semanticLabel,
        hint: widget.semanticHint,
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: animDuration,
          constraints: BoxConstraints(minHeight: widget.minHeight),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(
              color: _focused ? focusRingColor : restingBorderColor,
              width: _focused ? 3.5 : (highContrast ? 2.5 : 1.75),
            ),
            boxShadow: highContrast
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
                padding: widget.padding,
                child: widget.centered
                    ? _buildCenteredContent(
                        theme,
                        colorScheme,
                        iconVisual,
                        badgeChip,
                      )
                    : _buildHorizontalContent(
                        theme,
                        colorScheme,
                        iconVisual,
                        badgeChip,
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
        if (widget.subtitle != null) ...[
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
              if (widget.subtitle != null) ...[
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
            size: 26,
            color: colorScheme.onSurface,
          ),
        ],
      ],
    );
  }
}
