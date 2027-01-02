import 'package:material_ui/material_ui.dart';

import '../../../core/auth/auth_models.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/layout/responsive_scaffold.dart';
import '../../../core/theme/app_spacing.dart';
import '../../dashboard/widgets/dashboard_shell.dart';

/// Detailed profile view for an authorised student.
///
/// Displays only verified backend fields and honest empty states — never
/// fabricates progress data or unsupported backend attributes.
class StudentDetailScreen extends StatelessWidget {
  const StudentDetailScreen({
    super.key,
    required this.student,
    required this.clusterNamesById,
  });

  final BackendStudent student;
  final Map<String, String> clusterNamesById;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clusterNames = student.clusterIds
        .map((id) => clusterNamesById[id] ?? id)
        .toList(growable: false);
    final completedRaw = student.progressSummary['completed_activities'];
    final topicsNeedingPractice = student.topicsNeedingPractice;

    return ResponsiveScaffold(
      maxContentWidth: AppConstants.wideContentMaxWidth,
      enableEscapeToPop: true,
      appBar: AppBar(
        title: Text(student.displayName),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Basic student information
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    child: Text(
                      student.displayName.isNotEmpty
                          ? student.displayName[0].toUpperCase()
                          : 'S',
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          student.displayName,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text('Grade: ${student.learningGrade}  •  Status: ${student.status}'),
                        Text(
                          clusterNames.isEmpty
                              ? 'Clusters: None assigned'
                              : 'Clusters: ${clusterNames.join(', ')}',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 2. Learning progress
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Learning Progress', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  if (student.progressSummary.isEmpty)
                    const Text(
                      'No learning progress has been synced from the student device yet.',
                    )
                  else
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final entry in student.progressSummary.entries)
                          Chip(label: Text('${entry.key}: ${entry.value}')),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 3. Completed activities
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Completed Activities',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (completedRaw is List && completedRaw.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final item in completedRaw)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_outline, size: 18),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(child: Text(item.toString())),
                              ],
                            ),
                          ),
                      ],
                    )
                  else if (completedRaw is int && completedRaw > 0)
                    Text('$completedRaw completed activities recorded.')
                  else
                    const Text('No completed activities recorded yet.'),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 4. Topics requiring additional practice
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Topics Requiring Additional Practice',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (topicsNeedingPractice.isEmpty)
                    const Text(
                      'No topics flagged for additional practice yet.',
                    )
                  else
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final topic in topicsNeedingPractice)
                          Chip(label: Text(topic)),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 5. Student-level accessibility preferences
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Student-Level Accessibility Preferences',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'These preferences follow the student profile and are separate from physical device OS settings.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (student.accessibilityPreferences.isEmpty)
                    const Text('Using standard student accessibility defaults.')
                  else
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final entry
                            in student.accessibilityPreferences.entries)
                          Chip(label: Text('${entry.key}: ${entry.value}')),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 6. Assigned practice activities
          const PendingBackendBanner(
            title: 'Assigned Practice Activities — Pending Backend Integration',
            details:
                'Practice assignment APIs are scheduled for a future backend milestone. Once implemented, teacher-assigned practice tasks will appear here.',
          ),
        ],
      ),
    );
  }
}
