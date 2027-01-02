import 'package:material_ui/material_ui.dart';

import '../../app/app_routes.dart';
import '../../core/accessibility/accessibility_controller.dart';
import '../../core/accessibility/accessible_action_card.dart';
import '../../core/accessibility/accessible_interactive.dart';
import '../../core/constants/app_constants.dart';
import '../../core/layout/responsive_scaffold.dart';
import '../../core/theme/app_spacing.dart';
import 'widgets/coiny_brand_mark.dart';
import 'widgets/language_selector.dart';

/// Coiny's welcoming entry screen.
///
/// Displays branding, tagline, prominent Student entry, secondary Teacher
/// entry, English/Tamil language selector, and Accessibility shortcut.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AccessibilityScope.of(context);
    final settings = controller.settings;
    final strings = controller.strings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final gapMd = AppSpacing.md * settings.effectiveSpacingScale;

    return ResponsiveScaffold(
      maxContentWidth: AppConstants.wideContentMaxWidth,
      centerVertically: true,
      pageReadAloudText:
          '${strings.appName}. ${strings.tagline}. ${strings.welcomeGreeting}',
      body: LayoutBuilder(
        builder: (context, constraints) {
          final sizeClass = viewportSizeClassForWidth(constraints.maxWidth);
          final useTwoColumnLayout =
              !settings.simplifiedInterface &&
              (sizeClass == ViewportSizeClass.expanded ||
                  constraints.maxWidth >= 700);

          final utilityBar = Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: gapMd,
            runSpacing: AppSpacing.sm * settings.effectiveSpacingScale,
            children: [
              const LanguageSelector(scanOrderStart: 3.0),
              FocusTraversalOrder(
                order: const NumericFocusOrder(4.0),
                child: SpeakOnFocusOrHover(
                  elementId: 'welcome.accessibility',
                  spokenLabel: strings.accessibilityButtonLabel,
                  child: Semantics(
                    button: true,
                    label: strings.accessibilityButtonLabel,
                    hint: strings.accessibilityButtonHint,
                    excludeSemantics: true,
                    child: OutlinedButton.icon(
                      key: const Key('welcome_accessibility_button'),
                      onPressed: () {
                        controller.playClickSound();
                        Navigator.of(context).pushNamed(
                          AppRoutes.accessibility,
                        );
                      },
                      icon: Icon(
                        Icons.accessibility_new_rounded,
                        size: 22 * settings.iconSizeScale,
                      ),
                      label: Text(strings.accessibilityButtonLabel),
                    ),
                  ),
                ),
              ),
            ],
          );

          final roleActions = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AccessibleActionCard(
                key: const Key('welcome_student_button'),
                title: strings.studentButtonTitle,
                subtitle: strings.studentButtonSubtitle,
                icon: Icons.school_rounded,
                emphasis: AccessibleActionEmphasis.prominent,
                metadata: AssistiveActionMetadata(
                  actionId: 'welcome.enter_student',
                  semanticLabel:
                      '${strings.studentButtonTitle}. ${strings.studentButtonSubtitle}',
                  semanticHint: strings.studentButtonSemanticHint,
                  scanOrder: 1.0,
                  aacSymbolKey: 'aac_role_student',
                ),
                onPressed: () {
                  Navigator.of(context).pushNamed(AppRoutes.student);
                },
              ),
              SizedBox(height: gapMd),
              AccessibleActionCard(
                key: const Key('welcome_teacher_button'),
                title: strings.teacherButtonTitle,
                subtitle: strings.teacherButtonSubtitle,
                icon: Icons.menu_book_rounded,
                emphasis: AccessibleActionEmphasis.secondary,
                metadata: AssistiveActionMetadata(
                  actionId: 'welcome.enter_teacher',
                  semanticLabel:
                      '${strings.teacherButtonTitle}. ${strings.teacherButtonSubtitle}',
                  semanticHint: strings.teacherButtonSemanticHint,
                  scanOrder: 2.0,
                  aacSymbolKey: 'aac_role_teacher',
                ),
                onPressed: () {
                  Navigator.of(context).pushNamed(AppRoutes.teacher);
                },
              ),
            ],
          );

          final adminEntryButton = Align(
            alignment: Alignment.center,
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(5.0),
              child: SpeakOnFocusOrHover(
                elementId: 'welcome.admin',
                spokenLabel: strings.adminButtonLabel,
                child: Semantics(
                  button: true,
                  label: strings.adminButtonLabel,
                  hint: strings.adminButtonSemanticHint,
                  excludeSemantics: true,
                  child: TextButton.icon(
                    key: const Key('welcome_admin_button'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(120, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      foregroundColor: colorScheme.onSurfaceVariant,
                      side: settings.highContrast
                          ? BorderSide(color: colorScheme.outline, width: 2)
                          : BorderSide(
                              color: colorScheme.outlineVariant.withValues(
                                alpha: 0.7,
                              ),
                            ),
                    ),
                    onPressed: () {
                      controller.playClickSound();
                      Navigator.of(context).pushNamed(AppRoutes.adminLogin);
                    },
                    icon: Icon(
                      Icons.admin_panel_settings_outlined,
                      size: 18 * settings.iconSizeScale,
                    ),
                    label: Text(
                      strings.adminButtonLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          if (useTwoColumnLayout) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                utilityBar,
                const SizedBox(height: AppSpacing.xl),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: 5,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const CoinyBrandMark(
                                centered: false,
                                showMascotFrame: false,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              Text(
                                strings.welcomeGreeting,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xl),
                        Expanded(
                          flex: 6,
                          child: roleActions,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                adminEntryButton,
              ],
            );
          }

          return ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppConstants.narrowContentMaxWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                utilityBar,
                const SizedBox(height: AppSpacing.xl),
                const CoinyBrandMark(centered: true),
                const SizedBox(height: AppSpacing.md),
                Text(
                  strings.welcomeGreeting,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                roleActions,
                const SizedBox(height: AppSpacing.lg),
                adminEntryButton,
              ],
            ),
          );
        },
      ),
    );
  }
}
