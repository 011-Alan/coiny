import 'package:material_ui/material_ui.dart';

import '../../core/accessibility/accessibility_controller.dart';
import '../../core/accessibility/audio_feedback.dart';
import '../../core/constants/app_constants.dart';
import '../../core/layout/responsive_scaffold.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/coiny_mascot.dart';

/// Accessibility settings screen controlling text scaling, high contrast,
/// reduced motion, and audio preference with discrete non-dragging controls.
class AccessibilitySettingsScreen extends StatelessWidget {
  const AccessibilitySettingsScreen({super.key});

  void _handleBack(BuildContext context) {
    final settings = AccessibilityScope.of(context).settings;
    AudioFeedback.onPrimaryAction(settings);
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AccessibilityScope.of(context);
    final settings = controller.settings;
    final strings = controller.strings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ResponsiveScaffold(
      maxContentWidth: AppConstants.narrowContentMaxWidth,
      enableEscapeToPop: true,
      appBar: AppBar(
        leading: Semantics(
          button: true,
          label: strings.backButtonLabel,
          hint: strings.backButtonHint,
          excludeSemantics: true,
          child: IconButton(
            tooltip: strings.backButtonLabel,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => _handleBack(context),
          ),
        ),
        title: Semantics(
          header: true,
          child: Text(strings.accessibilityScreenTitle),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const CoinyMascot(
                key: Key('accessibility_coiny_mascot'),
                size: CoinyMascotSize.small,
                showFrame: true,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  strings.accessibilityIntro,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Text scaling selector (discrete buttons, no drag slider)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.text_fields_rounded,
                        color: colorScheme.tertiary,
                        size: 28,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            strings.textSizeTitle,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    strings.textSizeDescription,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (int i = 0;
                          i < AppConstants.textScaleOptions.length;
                          i++)
                        _TextScaleOptionButton(
                          scale: AppConstants.textScaleOptions[i],
                          label: strings.textScaleLabel(
                            AppConstants.textScaleOptions[i],
                          ),
                          selected: settings.textScaleFactor ==
                              AppConstants.textScaleOptions[i],
                          scanOrder: 1.0 + i * 0.1,
                          onSelected: () {
                            AudioFeedback.onPrimaryAction(settings);
                            controller.setTextScaleFactor(
                              AppConstants.textScaleOptions[i],
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          // High-contrast mode toggle
          _AccessibilityToggleCard(
            tileKey: const Key('setting_high_contrast'),
            icon: Icons.contrast_rounded,
            title: strings.highContrastTitle,
            description: strings.highContrastDescription,
            value: settings.highContrast,
            statusLabel: settings.highContrast
                ? strings.onLabel
                : strings.offLabel,
            scanOrder: 2.0,
            onChanged: (value) {
              AudioFeedback.onPrimaryAction(settings);
              controller.setHighContrast(value);
            },
          ),

          const SizedBox(height: AppSpacing.md),

          // Reduced motion toggle
          _AccessibilityToggleCard(
            tileKey: const Key('setting_reduced_motion'),
            icon: Icons.motion_photos_off_rounded,
            title: strings.reducedMotionTitle,
            description: strings.reducedMotionDescription,
            value: settings.reducedMotion,
            statusLabel: settings.reducedMotion
                ? strings.onLabel
                : strings.offLabel,
            scanOrder: 3.0,
            onChanged: (value) {
              AudioFeedback.onPrimaryAction(settings);
              controller.setReducedMotion(value);
            },
          ),

          const SizedBox(height: AppSpacing.md),

          // Audio preference toggle
          _AccessibilityToggleCard(
            tileKey: const Key('setting_audio'),
            icon: settings.audioEnabled
                ? Icons.volume_up_rounded
                : Icons.volume_off_rounded,
            title: strings.audioPreferenceTitle,
            description: strings.audioPreferenceDescription,
            value: settings.audioEnabled,
            statusLabel: settings.audioEnabled
                ? strings.onLabel
                : strings.offLabel,
            scanOrder: 4.0,
            onChanged: (value) {
              controller.setAudioEnabled(value);
              if (value) {
                AudioFeedback.onPrimaryAction(
                  settings.copyWith(audioEnabled: true),
                );
              }
            },
          ),

          const SizedBox(height: AppSpacing.lg),

          // Assistive-readiness note
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(
                color: colorScheme.outline,
                width: settings.highContrast ? 2 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 22,
                  color: colorScheme.tertiary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    strings.assistiveReadyNote,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            alignment: WrapAlignment.spaceBetween,
            children: [
              FocusTraversalOrder(
                order: const NumericFocusOrder(5.0),
                child: Semantics(
                  button: true,
                  label: strings.resetDefaultsLabel,
                  hint: strings.resetDefaultsHint,
                  excludeSemantics: true,
                  child: OutlinedButton.icon(
                    key: const Key('accessibility_reset_button'),
                    onPressed: () {
                      AudioFeedback.onPrimaryAction(settings);
                      controller.resetAccessibilityDefaults();
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(strings.resetDefaultsLabel),
                  ),
                ),
              ),
              FocusTraversalOrder(
                order: const NumericFocusOrder(6.0),
                child: Semantics(
                  button: true,
                  label: strings.backButtonLabel,
                  hint: strings.backButtonHint,
                  excludeSemantics: true,
                  child: FilledButton.icon(
                    key: const Key('accessibility_back_button'),
                    onPressed: () => _handleBack(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: Text(strings.backButtonLabel),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TextScaleOptionButton extends StatelessWidget {
  const _TextScaleOptionButton({
    required this.scale,
    required this.label,
    required this.selected,
    required this.scanOrder,
    required this.onSelected,
  });

  final double scale;
  final String label;
  final bool selected;
  final double scanOrder;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final settings = AccessibilityScope.of(context).settings;
    final highContrast = settings.highContrast;
    final focusColor = highContrast
        ? AppColors.hcFocusRing
        : AppColors.focusRingStandard;

    return FocusTraversalOrder(
      order: NumericFocusOrder(scanOrder),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: OutlinedButton(
          key: Key('text_scale_${(scale * 100).round()}'),
          onPressed: onSelected,
          style: ButtonStyle(
            minimumSize: const WidgetStatePropertyAll<Size>(
              Size(120, AppSpacing.minTouchTarget),
            ),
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
                width: highContrast ? 2.5 : 1.5,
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
                const Icon(Icons.check_rounded, size: 20),
                const SizedBox(width: AppSpacing.xs),
              ],
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color:
                      selected ? colorScheme.onPrimary : colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccessibilityToggleCard extends StatefulWidget {
  const _AccessibilityToggleCard({
    required this.tileKey,
    required this.icon,
    required this.title,
    required this.description,
    required this.value,
    required this.statusLabel,
    required this.scanOrder,
    required this.onChanged,
  });

  final Key tileKey;
  final IconData icon;
  final String title;
  final String description;
  final bool value;
  final String statusLabel;
  final double scanOrder;
  final ValueChanged<bool> onChanged;

  @override
  State<_AccessibilityToggleCard> createState() =>
      _AccessibilityToggleCardState();
}

class _AccessibilityToggleCardState extends State<_AccessibilityToggleCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final settings = AccessibilityScope.of(context).settings;
    final highContrast = settings.highContrast;
    final focusColor = highContrast
        ? AppColors.hcFocusRing
        : AppColors.focusRingStandard;

    return FocusTraversalOrder(
      order: NumericFocusOrder(widget.scanOrder),
      child: Semantics(
        toggled: widget.value,
        label: '${widget.title}, ${widget.statusLabel}. ${widget.description}',
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: settings.animationDuration,
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(
              color: _focused ? focusColor : colorScheme.outline,
              width: _focused ? 3.5 : (highContrast ? 2.5 : 1.5),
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
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: widget.value
                            ? colorScheme.primaryContainer
                            : colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                        border: highContrast
                            ? Border.all(color: colorScheme.outline, width: 1.5)
                            : null,
                      ),
                      child: Icon(
                        widget.icon,
                        size: 26,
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
                                  border: highContrast
                                      ? Border.all(
                                          color: colorScheme.outline,
                                          width: 1.5,
                                        )
                                      : null,
                                ),
                                child: Text(
                                  widget.statusLabel,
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
