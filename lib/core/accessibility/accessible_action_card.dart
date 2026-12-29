import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'accessibility_controller.dart';
import 'audio_feedback.dart';

/// Visual prominence level for discrete accessible actions.
enum AccessibleActionEmphasis {
  prominent,
  secondary,
}

/// Extensible assistive-interaction metadata attached to primary UI choices.
///
/// Keeping discrete action IDs, deterministic [scanOrder] values, and
/// [aacSymbolKey] identifiers on interactive controls prepares the UI tree for
/// future single-switch scanning, eye-pointer dwell selection, and AAC picture
/// symbol overlays without overengineering Task 01.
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
/// screen readers, and future switch / eye-pointer / AAC inputs.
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
              Colors.white.withValues(alpha: 0.08),
              colorScheme.primary,
            )
          : colorScheme.primary;
      foregroundColor = colorScheme.onPrimary;
      subtitleColor = colorScheme.onPrimary.withValues(
        alpha: highContrast ? 1.0 : 0.92,
      );
      iconTileColor = highContrast
          ? colorScheme.tertiaryContainer
          : Colors.white.withValues(alpha: 0.2);
      iconColor = highContrast
          ? colorScheme.onTertiaryContainer
          : colorScheme.onPrimary;
      restingBorderColor = highContrast
          ? colorScheme.outline
          : colorScheme.primary;
    } else {
      backgroundColor = _hovered
          ? colorScheme.secondaryContainer.withValues(alpha: 0.45)
          : colorScheme.surfaceContainerLowest;
      foregroundColor = colorScheme.onSurface;
      subtitleColor = colorScheme.onSurfaceVariant;
      iconTileColor = colorScheme.secondaryContainer;
      iconColor = colorScheme.onSecondaryContainer;
      restingBorderColor = highContrast
          ? colorScheme.outline
          : colorScheme.outline;
    }

    final focusRingColor = highContrast
        ? AppColors.hcFocusRing
        : AppColors.focusRingStandard;

    final borderSide = BorderSide(
      color: _focused ? focusRingColor : restingBorderColor,
      width: _focused ? 3.5 : (highContrast ? 2.5 : 1.5),
    );

    final minHeight = isProminent
        ? AppSpacing.prominentActionMinHeight
        : AppSpacing.secondaryActionMinHeight;

    final iconBoxSize = isProminent ? 60.0 : 48.0;
    final iconSize = isProminent ? 32.0 : 26.0;

    return FocusTraversalOrder(
      order: NumericFocusOrder(widget.metadata.scanOrder),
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
            boxShadow: highContrast
                ? null
                : [
                    BoxShadow(
                      color: isProminent
                          ? colorScheme.primary.withValues(alpha: 0.22)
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
                  horizontal: isProminent ? AppSpacing.lg : AppSpacing.md + 4,
                  vertical: isProminent ? AppSpacing.lg : AppSpacing.md,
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
                        border: highContrast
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
                            style: (isProminent
                                    ? theme.textTheme.headlineSmall
                                    : theme.textTheme.titleLarge)
                                ?.copyWith(
                              color: foregroundColor,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            widget.subtitle,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Icon(
                      widget.trailingIcon,
                      size: isProminent ? 28 : 24,
                      color: foregroundColor,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
