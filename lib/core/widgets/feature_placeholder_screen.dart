import 'package:material_ui/material_ui.dart';

import '../accessibility/accessibility_controller.dart';
import '../accessibility/accessible_interactive.dart';
import '../constants/app_constants.dart';
import '../layout/responsive_scaffold.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'coiny_mascot.dart';

/// Consistent, accessible placeholder screen for features scheduled for
/// upcoming milestones (Add Account, Practice, Virtual Wallet, My Market,
/// and individual Grade spaces).
class FeaturePlaceholderScreen extends StatelessWidget {
  const FeaturePlaceholderScreen({
    super.key,
    required this.appBarTitle,
    required this.heading,
    required this.message,
    required this.icon,
    required this.swatch,
    this.badgeLabel,
    this.studentName,
    this.backButtonKey,
  });

  final String appBarTitle;
  final String heading;
  final String message;
  final IconData icon;
  final AppPastelSwatch swatch;
  final String? badgeLabel;
  final String? studentName;
  final Key? backButtonKey;

  void _handleBack(BuildContext context) {
    AccessibilityScope.of(context).playClickSound();
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AccessibilityScope.of(context);
    final settings = controller.settings;
    final strings = controller.strings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final highContrast = settings.highContrast;

    return ResponsiveScaffold(
      maxContentWidth: AppConstants.narrowContentMaxWidth,
      centerVertically: true,
      enableEscapeToPop: true,
      pageReadAloudText: '$heading. $message ${strings.featureUnderDevelopmentNote}',
      appBar: AppBar(
        leading: Semantics(
          button: true,
          label: strings.backButtonLabel,
          hint: strings.genericBackButtonHint,
          excludeSemantics: true,
          child: IconButton(
            tooltip: strings.backButtonLabel,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => _handleBack(context),
          ),
        ),
        title: Semantics(
          header: true,
          child: Text(appBarTitle),
        ),
      ),
      body: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const CoinyMascot(
                size: CoinyMascotSize.medium,
                showFrame: false,
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: highContrast
                      ? colorScheme.primaryContainer
                      : swatch.accentFill,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  border: Border.all(
                    color: highContrast ? colorScheme.outline : swatch.border,
                    width: highContrast ? 2.0 : 1.25,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 20,
                      color: highContrast
                          ? colorScheme.onPrimaryContainer
                          : swatch.iconColor,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      badgeLabel ?? appBarTitle,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: highContrast
                            ? colorScheme.onPrimaryContainer
                            : swatch.iconColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (studentName != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  strings.activeLearnerLabel(studentName!),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Semantics(
                header: true,
                child: Text(
                  heading,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: highContrast
                      ? colorScheme.surfaceContainer
                      : swatch.cardFill,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(
                    color: highContrast ? colorScheme.outline : swatch.border,
                    width: highContrast ? 2.0 : 1.25,
                  ),
                ),
                child: Text(
                  strings.featureUnderDevelopmentNote,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              FocusTraversalOrder(
                order: const NumericFocusOrder(1.0),
                child: SpeakOnFocusOrHover(
                  elementId: 'placeholder.back.$appBarTitle',
                  spokenLabel: strings.backButtonLabel,
                  child: Semantics(
                    button: true,
                    label: strings.backButtonLabel,
                    hint: strings.genericBackButtonHint,
                    excludeSemantics: true,
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key:
                            backButtonKey ??
                            const Key('placeholder_back_button'),
                        onPressed: () => _handleBack(context),
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: Text(strings.backButtonLabel),
                      ),
                    ),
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
