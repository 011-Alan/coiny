import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/accessibility/accessibility_controller.dart';
import '../../../core/accessibility/accessible_interactive.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/layout/responsive_scaffold.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/coiny_mascot.dart';
import '../../../core/widgets/pastel_tile_card.dart';
import '../state/student_session_controller.dart';
import '../widgets/student_avatar.dart';

/// Main dashboard for the selected student featuring Learning, Practice,
/// My Market, and Virtual Wallet sections.
class StudentHomeScreen extends StatelessWidget {
  const StudentHomeScreen({super.key});

  void _navigateTo(BuildContext context, String routeName) {
    Navigator.of(context).pushNamed(routeName);
  }

  void _openAccessibility(BuildContext context) {
    AccessibilityScope.of(context).playClickSound();
    Navigator.of(context).pushNamed(AppRoutes.accessibility);
  }

  void _switchProfile(BuildContext context) {
    AccessibilityScope.of(context).playClickSound();
    StudentSessionScope.of(context).clearSelection();
    Navigator.of(context).maybePop();
  }

  void _returnToWelcome(BuildContext context) {
    AccessibilityScope.of(context).playClickSound();
    StudentSessionScope.of(context).clearSelection();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final accessibility = AccessibilityScope.of(context);
    final settings = accessibility.settings;
    final strings = accessibility.strings;
    final session = StudentSessionScope.of(context);
    final student = session.selectedStudent ?? session.profiles.first;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final highContrast = settings.highContrast;

    final sectionCards = <Widget>[
      PastelTileCard(
        key: const Key('student_home_learning'),
        title: strings.learningSectionTitle,
        subtitle: strings.learningSectionSubtitle,
        icon: Icons.menu_book_rounded,
        swatch: AppColors.goldSwatch,
        minHeight: 132,
        semanticLabel:
            '${strings.learningSectionTitle}. ${strings.learningSectionSubtitle}',
        semanticHint: strings.learningSectionHint,
        scanOrder: 1.0,
        onPressed: () => _navigateTo(context, AppRoutes.learningGrades),
      ),
      PastelTileCard(
        key: const Key('student_home_practice'),
        title: strings.practiceSectionTitle,
        subtitle: strings.practiceSectionSubtitle,
        icon: Icons.extension_rounded,
        swatch: AppColors.mintSwatch,
        minHeight: 132,
        semanticLabel:
            '${strings.practiceSectionTitle}. ${strings.practiceSectionSubtitle}',
        semanticHint: strings.practiceSectionHint,
        scanOrder: 2.0,
        onPressed: () => _navigateTo(context, AppRoutes.studentPractice),
      ),
      PastelTileCard(
        key: const Key('student_home_market'),
        title: strings.myMarketSectionTitle,
        subtitle: strings.myMarketSectionSubtitle,
        icon: Icons.storefront_rounded,
        swatch: AppColors.coralSwatch,
        minHeight: 132,
        semanticLabel:
            '${strings.myMarketSectionTitle}. ${strings.myMarketSectionSubtitle}',
        semanticHint: strings.myMarketSectionHint,
        scanOrder: 3.0,
        onPressed: () => _navigateTo(context, AppRoutes.studentMarket),
      ),
      PastelTileCard(
        key: const Key('student_home_wallet'),
        title: strings.virtualWalletSectionTitle,
        subtitle: strings.virtualWalletSectionSubtitle,
        icon: Icons.account_balance_wallet_rounded,
        swatch: AppColors.periwinkleSwatch,
        minHeight: 132,
        semanticLabel:
            '${strings.virtualWalletSectionTitle}. ${strings.virtualWalletSectionSubtitle}',
        semanticHint: strings.virtualWalletSectionHint,
        scanOrder: 4.0,
        onPressed: () => _navigateTo(context, AppRoutes.studentWallet),
      ),
    ];

    final gapMd = AppSpacing.md * settings.effectiveSpacingScale;

    return ResponsiveScaffold(
      maxContentWidth: AppConstants.wideContentMaxWidth,
      enableEscapeToPop: true,
      pageReadAloudText:
          '${strings.studentGreeting(student.name)} ${strings.studentHomePrompt} ${strings.learningSectionTitle}, ${strings.practiceSectionTitle}, ${strings.myMarketSectionTitle}, ${strings.virtualWalletSectionTitle}.',
      appBar: AppBar(
        leading: Semantics(
          button: true,
          label: strings.backButtonLabel,
          hint: strings.switchProfileHint,
          excludeSemantics: true,
          child: IconButton(
            tooltip: strings.backButtonLabel,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => _switchProfile(context),
          ),
        ),
        title: Semantics(
          header: true,
          child: Text(strings.studentHomeTitle),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final useTwoColumns =
              !settings.simplifiedInterface && constraints.maxWidth >= 600;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Greeting card with Coiny mascot, student name, and profile/settings controls
              Card(
                color: highContrast
                    ? colorScheme.surfaceContainerLowest
                    : AppColors.surfaceWhite,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.md,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CoinyMascot(
                                key: Key('student_home_coiny_mascot'),
                                size: CoinyMascotSize.small,
                                showFrame: false,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              StudentAvatar(
                                profile: student,
                                size: 54,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Semantics(
                                      header: true,
                                      child: Text(
                                        strings.studentGreeting(student.name),
                                        key: const Key('student_home_greeting'),
                                        style: theme.textTheme.headlineSmall,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xxs),
                                    Text(
                                      strings.studentHomePrompt,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: AppSpacing.sm * settings.effectiveSpacingScale,
                            runSpacing: AppSpacing.sm * settings.effectiveSpacingScale,
                            children: [
                              FocusTraversalOrder(
                                order: const NumericFocusOrder(5.0),
                                child: SpeakOnFocusOrHover(
                                  elementId: 'student_home.switch_profile',
                                  spokenLabel: strings.switchProfileLabel,
                                  child: Semantics(
                                    button: true,
                                    label: strings.switchProfileLabel,
                                    hint: strings.switchProfileHint,
                                    excludeSemantics: true,
                                    child: OutlinedButton.icon(
                                      key: const Key(
                                        'student_home_switch_profile',
                                      ),
                                      onPressed: () => _switchProfile(context),
                                      icon: Icon(
                                        Icons.switch_account_rounded,
                                        size: 20 * settings.iconSizeScale,
                                      ),
                                      label: Text(strings.switchProfileLabel),
                                    ),
                                  ),
                                ),
                              ),
                              FocusTraversalOrder(
                                order: const NumericFocusOrder(6.0),
                                child: SpeakOnFocusOrHover(
                                  elementId: 'student_home.accessibility',
                                  spokenLabel: strings.accessibilityButtonLabel,
                                  child: Semantics(
                                    button: true,
                                    label: strings.accessibilityButtonLabel,
                                    hint: strings.accessibilityButtonHint,
                                    excludeSemantics: true,
                                    child: OutlinedButton.icon(
                                      key: const Key(
                                        'student_home_accessibility',
                                      ),
                                      onPressed: () =>
                                          _openAccessibility(context),
                                      icon: Icon(
                                        Icons.accessibility_new_rounded,
                                        size: 20 * settings.iconSizeScale,
                                      ),
                                      label: Text(
                                        strings.accessibilityButtonLabel,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              FocusTraversalOrder(
                                order: const NumericFocusOrder(7.0),
                                child: SpeakOnFocusOrHover(
                                  elementId: 'student_home.welcome',
                                  spokenLabel: strings.homeButtonLabel,
                                  child: Semantics(
                                    button: true,
                                    label: strings.homeButtonLabel,
                                    hint: strings.homeButtonHint,
                                    excludeSemantics: true,
                                    child: OutlinedButton.icon(
                                      key: const Key('student_home_welcome'),
                                      onPressed: () =>
                                          _returnToWelcome(context),
                                      icon: Icon(
                                        Icons.home_rounded,
                                        size: 20 * settings.iconSizeScale,
                                      ),
                                      label: Text(strings.homeButtonLabel),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              SizedBox(height: gapMd * 1.25),

              // Four primary student sections (2x2 on tablet/desktop, 1-col on phones or simplified view)
              if (useTwoColumns) ...[
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: sectionCards[0]),
                      SizedBox(width: gapMd),
                      Expanded(child: sectionCards[1]),
                    ],
                  ),
                ),
                SizedBox(height: gapMd),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: sectionCards[2]),
                      SizedBox(width: gapMd),
                      Expanded(child: sectionCards[3]),
                    ],
                  ),
                ),
              ] else ...[
                for (int i = 0; i < sectionCards.length; i++) ...[
                  if (i > 0) SizedBox(height: gapMd),
                  sectionCards[i],
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}
