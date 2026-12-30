import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'accessibility_controller.dart';
import 'accessible_interactive.dart';

/// Visual prominence level for discrete accessible actions.
enum AccessibleActionEmphasis {
  prominent,
  secondary,
}

/// Extensible assistive-interaction metadata attached to primary UI choices.
class AssistiveActionMetadata {
  const AssistiveActionMetadata({
    required this.actionId,
    required this.semanticLabel,
    required this.semanticHint,
    required this.scanOrder,
    this.aacSymbolKey,
  });

  final String actionId;
  final String semanticLabel;
  final String semanticHint;
  final double scanOrder;
  final String? aacSymbolKey;
}

/// Large, rounded, non-dragging action card designed for touch, keyboard,
/// screen readers, hover/focus speech, and future switch / AAC inputs.
class AccessibleActionCard extends StatefulWidget {
  const AccessibleActionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.metadata,
    required this.onPressed,
    this.emphasis = AccessibleActionEmphasis.secondary,
    this.trailingIcon = Icons.arrow_forward_rounded,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final AssistiveActionMetadata metadata;
  final VoidCallback onPressed;
  final AccessibleActionEmphasis emphasis;
  final IconData trailingIcon;

  @override
  State<AccessibleActionCard> createState() => _AccessibleActionCardState();
}

class _AccessibleActionCardState extends State<AccessibleActionCard> {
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
    final isProminent = widget.emphasis == AccessibleActionEmphasis.prominent;

    final Color backgroundColor;
    final Color foregroundColor;
    final Color subtitleColor;
    final Color iconTileColor;
    final Color iconColor;
    final Color restingBorderColor;

    if (isProminent) {
      backgroundColor = _hovered
          ? Color.alphaBlend(
              (isDark ? Colors.black : Colors.white).withValues(alpha: 0.14),
              colorScheme.primary,
            )
          : colorScheme.primary;
      foregroundColor = colorScheme.onPrimary;
      subtitleColor = colorScheme.onPrimary.withValues(
        alpha: (highContrast || enhanced) ? 1.0 : 0.88,
      );
      iconTileColor = highContrast
          ? colorScheme.tertiaryContainer
          : AppColors.surfaceWhite.withValues(alpha: 0.72);
      iconColor = highContrast
          ? colorScheme.onTertiaryContainer
          : AppColors.deepGoldText;
      restingBorderColor = highContrast
          ? colorScheme.outline
          : (enhanced ? colorScheme.outline : AppColors.deepGold);
    } else {
      backgroundColor = _hovered
          ? colorScheme.secondaryContainer.withValues(alpha: 0.6)
          : colorScheme.surfaceContainerLowest;
      foregroundColor = colorScheme.onSurface;
      subtitleColor = colorScheme.onSurfaceVariant;
      iconTileColor = colorScheme.secondaryContainer;
      iconColor = colorScheme.onSecondaryContainer;
      restingBorderColor = colorScheme.outline;
    }

    final focusRingColor = isDark
        ? AppColors.hcDarkFocusRing
        : (highContrast ? AppColors.hcFocusRing : AppColors.focusRingStandard);

    final borderSide = BorderSide(
      color: _focused ? focusRingColor : restingBorderColor,
      width: _focused ? 3.5 : (highContrast ? 2.5 : (enhanced ? 2.2 : 1.5)),
    );

    final minHeight =
        (isProminent
            ? AppSpacing.prominentActionMinHeight
            : AppSpacing.secondaryActionMinHeight) *
        cardScale;

    final iconBoxSize = (isProminent ? 60.0 : 48.0) * iconScale;
    final iconSize = (isProminent ? 32.0 : 26.0) * iconScale;

    return FocusTraversalOrder(
      order: NumericFocusOrder(widget.metadata.scanOrder),
      child: SpeakOnFocusOrHover(
        elementId: widget.metadata.actionId,
        spokenLabel: widget.title,
        child: Semantics(
          button: true,
          enabled: true,
          label: widget.metadata.semanticLabel,
          hint: widget.metadata.semanticHint,
          excludeSemantics: true,
          child: AnimatedContainer(
            duration: animDuration,
            constraints: BoxConstraints(minHeight: minHeight),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.fromBorderSide(borderSide),
              boxShadow: (highContrast || enhanced || reducedDistractions)
                  ? null
                  : [
                      BoxShadow(
                        color: isProminent
                            ? AppColors.deepGold.withValues(alpha: 0.20)
                            : Colors.black.withValues(alpha: 0.05),
                        blurRadius: isProminent ? 16 : 8,
                        offset: Offset(0, isProminent ? 6 : 3),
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
                  padding: EdgeInsets.symmetric(
                    horizontal:
                        (isProminent ? AppSpacing.lg : AppSpacing.md + 4) *
                        cardScale,
                    vertical:
                        (isProminent ? AppSpacing.lg : AppSpacing.md) *
                        cardScale,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: iconBoxSize,
                        height: iconBoxSize,
                        decoration: BoxDecoration(
                          color: iconTileColor,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusMd,
                          ),
                          border: (highContrast || enhanced)
                              ? Border.all(
                                  color: colorScheme.outline,
                                  width: 1.5,
                                )
                              : null,
                        ),
                        child: Icon(
                          widget.icon,
                          size: iconSize,
                          color: iconColor,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              widget.title,
                              style:
                                  (isProminent
                                          ? theme.textTheme.headlineSmall
                                          : theme.textTheme.titleLarge)
                                      ?.copyWith(
                                        color: foregroundColor,
                                        fontWeight: FontWeight.w800,
                                      ),
                            ),
                            if (!simplified) ...[
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                widget.subtitle,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: subtitleColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Icon(
                        widget.trailingIcon,
                        size: (isProminent ? 28 : 24) * iconScale,
                        color: foregroundColor,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
