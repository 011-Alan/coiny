import 'package:material_ui/material_ui.dart';

import '../../../core/accessibility/accessibility_controller.dart';
import '../../../core/accessibility/accessible_interactive.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

/// Clearly identifiable section header banner inside Accessibility Settings.
class AccessibilitySectionHeader extends StatelessWidget {
  const AccessibilitySectionHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.swatch,
  });

  final IconData icon;
  final String title;
  final AppPastelSwatch swatch;

  @override
  Widget build(BuildContext context) {
    final settings = AccessibilityScope.of(context).settings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final highContrast = settings.highContrast;
    final reducedDistractions = settings.reduceVisualDistractions;

    return Semantics(
      header: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: highContrast
              ? colorScheme.primaryContainer
              : (reducedDistractions
                    ? colorScheme.surfaceContainer
                    : swatch.cardFill),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(
            color: (highContrast || settings.enhancedContrast)
                ? colorScheme.outline
                : swatch.border,
            width: highContrast ? 2.5 : 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40 * settings.iconSizeScale,
              height: 40 * settings.iconSizeScale,
              decoration: BoxDecoration(
                color: highContrast
                    ? colorScheme.surface
                    : (reducedDistractions
                          ? colorScheme.surfaceContainerLowest
                          : swatch.accentFill),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(
                  color: highContrast ? colorScheme.outline : swatch.border,
                  width: highContrast ? 2.0 : 1.25,
                ),
              ),
              child: Icon(
                icon,
                size: 22 * settings.iconSizeScale,
                color: highContrast
                    ? colorScheme.onSurface
                    : (reducedDistractions
                          ? colorScheme.onSurface
                          : swatch.iconColor),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: highContrast
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Option descriptor for discrete, non-dragging multi-choice accessibility cards.
class ChoiceOption<T> {
  const ChoiceOption({
    required this.value,
    required this.label,
    this.buttonKey,
  });

  final T value;
  final String label;
  final Key? buttonKey;
}

/// Rounded card hosting discrete, large, keyboard-accessible choice buttons
/// (avoiding drag sliders or precision controls).
class AccessibilityChoiceCard<T> extends StatelessWidget {
  const AccessibilityChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.selectedValue,
    required this.options,
    required this.onSelected,
    this.footerNote,
    this.trailingAction,
  });

  final IconData icon;
  final String title;
  final String description;
  final T selectedValue;
  final List<ChoiceOption<T>> options;
  final ValueChanged<T> onSelected;
  final String? footerNote;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    final controller = AccessibilityScope.of(context);
    final settings = controller.settings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final highContrast = settings.highContrast;
    final isDark = settings.isDarkHighContrast;
    final focusColor = isDark
        ? AppColors.hcDarkFocusRing
        : (highContrast ? AppColors.hcFocusRing : AppColors.focusRingStandard);
    final spacing = AppSpacing.sm * settings.effectiveSpacingScale;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: colorScheme.tertiary,
                  size: 26 * settings.iconSizeScale,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: AppSpacing.md * settings.effectiveSpacingScale),
            Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final option in options)
                  _ChoicePillButton(
                    buttonKey: option.buttonKey,
                    label: option.label,
                    selected: option.value == selectedValue,
                    focusColor: focusColor,
                    speechId: 'a11y_choice.$title.${option.label}',
                    onTap: () {
                      controller.playClickSound();
                      onSelected(option.value);
                    },
                  ),
              ],
            ),
            if (trailingAction != null) ...[
              const SizedBox(height: AppSpacing.md),
              trailingAction!,
            ],
            if (footerNote != null) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  border: Border.all(
                    color: colorScheme.outline,
                    width: highContrast ? 2.0 : 1.0,
                  ),
                ),
                child: Text(
                  footerNote!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChoicePillButton extends StatelessWidget {
  const _ChoicePillButton({
    required this.label,
    required this.selected,
    required this.focusColor,
    required this.speechId,
    required this.onTap,
    this.buttonKey,
  });

  final Key? buttonKey;
  final String label;
  final bool selected;
  final Color focusColor;
  final String speechId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final settings = AccessibilityScope.of(context).settings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final highContrast = settings.highContrast;

    return SpeakOnFocusOrHover(
      elementId: speechId,
      spokenLabel: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: OutlinedButton(
          key: buttonKey,
          onPressed: onTap,
          style: ButtonStyle(
            backgroundColor: WidgetStatePropertyAll<Color>(
              selected
                  ? colorScheme.primary
                  : colorScheme.surfaceContainerLowest,
            ),
            foregroundColor: WidgetStatePropertyAll<Color>(
              selected ? colorScheme.onPrimary : colorScheme.onSurface,
            ),
            side: WidgetStateProperty.resolveWith<BorderSide>((states) {
              if (states.contains(WidgetState.focused)) {
                return BorderSide(color: focusColor, width: 3.5);
              }
              return BorderSide(
                color: selected && !highContrast
                    ? AppColors.deepGold
                    : colorScheme.outline,
                width: highContrast ? 2.5 : (settings.enhancedContrast ? 2.2 : 1.5),
              );
            }),
            splashFactory: settings.reducedMotion
                ? NoSplash.splashFactory
                : InkRipple.splashFactory,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(
                  Icons.check_rounded,
                  size: 20 * settings.iconSizeScale,
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: selected
                        ? colorScheme.onPrimary
                        : colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-card tappable accessibility switch with non-color-only On/Off badge,
/// keyboard focus highlight, and hover/focus speech support.
class AccessibilityToggleCard extends StatefulWidget {
  const AccessibilityToggleCard({
    super.key,
    required this.tileKey,
    required this.icon,
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final Key tileKey;
  final IconData icon;
  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  State<AccessibilityToggleCard> createState() =>
      _AccessibilityToggleCardState();
}

class _AccessibilityToggleCardState extends State<AccessibilityToggleCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final controller = AccessibilityScope.of(context);
    final settings = controller.settings;
    final strings = controller.strings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final highContrast = settings.highContrast;
    final isDark = settings.isDarkHighContrast;
    final focusColor = isDark
        ? AppColors.hcDarkFocusRing
        : (highContrast ? AppColors.hcFocusRing : AppColors.focusRingStandard);
    final statusLabel = widget.value ? strings.onLabel : strings.offLabel;

    return SpeakOnFocusOrHover(
      elementId: 'a11y_toggle.${widget.tileKey}',
      spokenLabel: '${widget.title}, $statusLabel',
      child: Semantics(
        toggled: widget.value,
        label: '${widget.title}, $statusLabel. ${widget.description}',
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: settings.animationDuration,
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(
              color: _focused ? focusColor : colorScheme.outline,
              width: _focused
                  ? 3.5
                  : (highContrast ? 2.5 : (settings.enhancedContrast ? 2.2 : 1.5)),
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: widget.tileKey,
              onTap: () => widget.onChanged(!widget.value),
              onFocusChange: (focused) => setState(() => _focused = focused),
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              splashFactory: settings.reducedMotion
                  ? NoSplash.splashFactory
                  : InkRipple.splashFactory,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 48 * settings.iconSizeScale,
                      height: 48 * settings.iconSizeScale,
                      decoration: BoxDecoration(
                        color: widget.value
                            ? colorScheme.primaryContainer
                            : colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                        border: (highContrast || settings.enhancedContrast)
                            ? Border.all(
                                color: colorScheme.outline,
                                width: 1.5,
                              )
                            : null,
                      ),
                      child: Icon(
                        widget.icon,
                        size: 26 * settings.iconSizeScale,
                        color: widget.value
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xxs,
                            children: [
                              Text(
                                widget.title,
                                style: theme.textTheme.titleMedium,
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: widget.value
                                      ? colorScheme.primaryContainer
                                      : colorScheme.surfaceContainer,
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusPill,
                                  ),
                                  border: Border.all(
                                    color: highContrast
                                        ? colorScheme.outline
                                        : colorScheme.outlineVariant,
                                    width: highContrast ? 1.5 : 1.0,
                                  ),
                                ),
                                child: Text(
                                  statusLabel,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: widget.value
                                        ? colorScheme.onPrimaryContainer
                                        : colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            widget.description,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    ExcludeFocus(
                      child: IgnorePointer(
                        child: Switch(
                          value: widget.value,
                          onChanged: (_) {},
                        ),
                      ),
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
