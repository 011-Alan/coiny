import 'package:material_ui/material_ui.dart';

import '../../../core/accessibility/accessibility_controller.dart';
import '../../../core/accessibility/accessible_interactive.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

/// Accessible English / Tamil language toggle using large, discrete buttons.
class LanguageSelector extends StatelessWidget {
  const LanguageSelector({
    super.key,
    required this.scanOrderStart,
  });

  final double scanOrderStart;

  @override
  Widget build(BuildContext context) {
    final controller = AccessibilityScope.of(context);
    final settings = controller.settings;
    final strings = controller.strings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final highContrast = settings.highContrast;

    return Semantics(
      container: true,
      label: strings.languageSelectorLabel,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xxs),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(
            color: colorScheme.outline,
            width: highContrast ? 2.5 : 1.5,
          ),
        ),
        child: Wrap(
          spacing: AppSpacing.xxs,
          runSpacing: AppSpacing.xxs,
          children: [
            for (int index = 0; index < AppLanguage.values.length; index++)
              _LanguageChoiceButton(
                language: AppLanguage.values[index],
                selected: settings.language == AppLanguage.values[index],
                scanOrder: scanOrderStart + index * 0.1,
                semanticHint: strings.languageOptionHint(
                  AppLanguage.values[index],
                ),
                onSelected: () {
                  controller.playClickSound();
                  controller.setLanguage(AppLanguage.values[index]);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _LanguageChoiceButton extends StatelessWidget {
  const _LanguageChoiceButton({
    required this.language,
    required this.selected,
    required this.scanOrder,
    required this.semanticHint,
    required this.onSelected,
  });

  final AppLanguage language;
  final bool selected;
  final double scanOrder;
  final String semanticHint;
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
      child: SpeakOnFocusOrHover(
        elementId: 'language_selector.${language.code}',
        spokenLabel: language.nativeLabel,
        child: Semantics(
          button: true,
          selected: selected,
          label: language.nativeLabel,
          hint: semanticHint,
          excludeSemantics: true,
          child: TextButton(
          key: Key('language_${language.code}'),
          onPressed: onSelected,
          style: ButtonStyle(
            minimumSize: const WidgetStatePropertyAll<Size>(
              Size(88, 48),
            ),
            padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
              EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
            ),
            backgroundColor: WidgetStatePropertyAll<Color>(
              selected ? colorScheme.primary : Colors.transparent,
            ),
            foregroundColor: WidgetStatePropertyAll<Color>(
              selected ? colorScheme.onPrimary : colorScheme.onSurface,
            ),
            shape: WidgetStatePropertyAll<OutlinedBorder>(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
            ),
            side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
              if (states.contains(WidgetState.focused)) {
                return BorderSide(color: focusColor, width: 3.0);
              }
              if (selected && highContrast) {
                return BorderSide(color: colorScheme.outline, width: 2.0);
              }
              return BorderSide.none;
            }),
            splashFactory: settings.reducedMotion
                ? NoSplash.splashFactory
                : InkRipple.splashFactory,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(Icons.check_rounded, size: 18),
                const SizedBox(width: AppSpacing.xs),
              ],
              Flexible(
                child: Text(
                  language.nativeLabel,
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
      ),
    );
  }
}
