import 'package:material_ui/material_ui.dart';

import '../../core/accessibility/accessibility_controller.dart';
import '../../core/accessibility/audio_feedback.dart';
import '../../core/constants/app_constants.dart';
import '../../core/layout/responsive_scaffold.dart';
import '../../core/theme/app_spacing.dart';

/// Placeholder screen for the Teacher experience (Task 01 milestone).
class TeacherPlaceholderScreen extends StatelessWidget {
  const TeacherPlaceholderScreen({super.key});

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
      centerVertically: true,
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
          child: Text(strings.teacherScreenTitle),
        ),
      ),
      body: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  border: settings.highContrast
                      ? Border.all(color: colorScheme.outline, width: 2)
                      : null,
                ),
                child: Icon(
                  Icons.menu_book_rounded,
                  size: 42,
                  color: colorScheme.onSecondaryContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Semantics(
                header: true,
                child: Text(
                  strings.teacherPlaceholderHeading,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                strings.teacherPlaceholderDescription,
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
                  color: colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: settings.highContrast
                      ? Border.all(color: colorScheme.outline, width: 2)
                      : null,
                ),
                child: Text(
                  strings.placeholderMilestoneNote,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              FocusTraversalOrder(
                order: const NumericFocusOrder(1.0),
                child: Semantics(
                  button: true,
                  label: strings.backButtonLabel,
                  hint: strings.backButtonHint,
                  excludeSemantics: true,
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('teacher_back_button'),
                      onPressed: () => _handleBack(context),
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: Text(strings.backButtonLabel),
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
