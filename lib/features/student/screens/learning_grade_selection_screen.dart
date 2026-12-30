import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/accessibility/accessibility_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/layout/responsive_scaffold.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/coiny_mascot.dart';
import '../../../core/widgets/pastel_tile_card.dart';
import '../models/learning_grade.dart';
import '../state/student_session_controller.dart';

/// Displays all six immediately accessible learning grades (KG through Class 5)
/// in a 3×2 grid on wide screens, adapting smoothly to fewer columns on phones.
class LearningGradeSelectionScreen extends StatelessWidget {
  const LearningGradeSelectionScreen({super.key});

  void _handleBack(BuildContext context) {
    AccessibilityScope.of(context).playClickSound();
    Navigator.of(context).maybePop();
  }

  void _openGrade(BuildContext context, LearningGrade grade) {
    Navigator.of(context).pushNamed(
      AppRoutes.gradeDetail,
      arguments: grade,
    );
  }

  int _columnsForWidth(double maxWidth, {required bool simplified}) {
    if (simplified) {
      return maxWidth >= 600 ? 2 : 1;
    }
    if (maxWidth >= 640) return 3;
    if (maxWidth >= 380) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final accessibility = AccessibilityScope.of(context);
    final settings = accessibility.settings;
    final strings = accessibility.strings;
    final selectedStudent = StudentSessionScope.maybeOf(
      context,
    )?.selectedStudent;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final grades = LearningGrade.values;
    final gapMd = AppSpacing.md * settings.effectiveSpacingScale;

    return ResponsiveScaffold(
      maxContentWidth: AppConstants.wideContentMaxWidth,
      enableEscapeToPop: true,
      pageReadAloudText:
          '${strings.gradeSelectionHeading}. ${strings.gradeSelectionSubtitle}',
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
          child: Text(strings.gradeSelectionTitle),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final columns = _columnsForWidth(
            constraints.maxWidth,
            simplified: settings.simplifiedInterface,
          );
          final rows = <List<LearningGrade>>[];
          for (int i = 0; i < grades.length; i += columns) {
            rows.add(
              grades.sublist(
                i,
                (i + columns).clamp(0, grades.length),
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Mascot + heading + subtitle
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const CoinyMascot(
                    key: Key('grades_coiny_mascot'),
                    size: CoinyMascotSize.small,
                    showFrame: true,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            strings.gradeSelectionHeading,
                            style: theme.textTheme.headlineSmall,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          selectedStudent == null
                              ? strings.gradeSelectionSubtitle
                              : '${strings.activeLearnerLabel(selectedStudent.name)} • ${strings.gradeSelectionSubtitle}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.lg),

              // 3x2 responsive grade grid (all six grades immediately accessible)
              for (int rowIndex = 0; rowIndex < rows.length; rowIndex++) ...[
                if (rowIndex > 0) SizedBox(height: gapMd),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (
                        int colIndex = 0;
                        colIndex < rows[rowIndex].length;
                        colIndex++
                      ) ...[
                        if (colIndex > 0) SizedBox(width: gapMd),
                        Expanded(
                          child: _buildGradeCard(
                            context,
                            rows[rowIndex][colIndex],
                            scanOrder: (rowIndex * columns + colIndex + 1)
                                .toDouble(),
                          ),
                        ),
                      ],
                      for (
                        int pad = rows[rowIndex].length;
                        pad < columns;
                        pad++
                      ) ...[
                        SizedBox(width: gapMd),
                        const Expanded(child: SizedBox.shrink()),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildGradeCard(
    BuildContext context,
    LearningGrade grade, {
    required double scanOrder,
  }) {
    final strings = AccessibilityScope.of(context).strings;
    final name = strings.gradeName(grade);
    final subtitle = strings.gradeSubtitle(grade);

    return PastelTileCard(
      key: Key('grade_card_${grade.id}'),
      centered: true,
      minHeight: 184,
      title: name,
      subtitle: subtitle,
      badgeText: grade.badge,
      icon: grade.icon,
      swatch: grade.swatch,
      semanticLabel: '$name. $subtitle',
      semanticHint: strings.openGradeHint(grade),
      scanOrder: scanOrder,
      onPressed: () => _openGrade(context, grade),
    );
  }
}
