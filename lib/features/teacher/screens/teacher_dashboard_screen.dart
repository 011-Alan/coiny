import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../dashboard/widgets/dashboard_shell.dart';
import 'student_detail_screen.dart';

/// Dedicated Teacher Dashboard backed by Coiny's RBAC-enforced FastAPI endpoints.
class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  static const List<DashboardNavItem> _navItems = <DashboardNavItem>[
    DashboardNavItem(
      keyName: 'teacher_dashboard',
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
    ),
    DashboardNavItem(
      keyName: 'teacher_students',
      label: 'My Students',
      icon: Icons.people_outline_rounded,
      selectedIcon: Icons.people_rounded,
    ),
    DashboardNavItem(
      keyName: 'teacher_clusters',
      label: 'Clusters',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded,
    ),
    DashboardNavItem(
      keyName: 'teacher_progress',
      label: 'Learning Progress',
      icon: Icons.insights_outlined,
      selectedIcon: Icons.insights_rounded,
    ),
    DashboardNavItem(
      keyName: 'teacher_practice',
      label: 'Practice Assignments',
      icon: Icons.assignment_outlined,
      selectedIcon: Icons.assignment_rounded,
    ),
    DashboardNavItem(
      keyName: 'teacher_accessibility',
      label: 'Accessibility Settings',
      icon: Icons.accessibility_new_outlined,
      selectedIcon: Icons.accessibility_new_rounded,
    ),
    DashboardNavItem(
      keyName: 'teacher_account',
      label: 'Account Settings',
      icon: Icons.manage_accounts_outlined,
      selectedIcon: Icons.manage_accounts_rounded,
    ),
  ];

  int _selectedIndex = 0;
  bool _loading = false;
  String? _error;

  String? _activeInstitutionId;
  InstitutionSummary? _institution;
  List<ClusterSummary> _clusters = const <ClusterSummary>[];
  List<BackendStudent> _students = const <BackendStudent>[];
  List<PracticeAssignmentItem> _practiceAssignments =
      const <PracticeAssignmentItem>[];
  String? _selectedClusterFilterId;

  // Practice Assignments state (backed by institution-scoped FastAPI endpoints)
  String? _draftStudentId;
  String _draftGrade = 'kg';
  String _draftTopic = 'Counting Coins';
  String _draftActivity = 'Match Coin Values';
  bool _savingPractice = false;
  String? _practiceFeedback;

  // Student-level Accessibility Preferences editor state
  String? _a11yStudentId;
  String _prefTextSize = 'medium';
  String _prefButtonSize = 'standard';
  String _prefContrast = 'standard';
  String _prefLanguage = 'en';
  String _prefInteraction = 'touch';
  int _prefAnswerChoices = 3;
  bool _prefShowHints = true;
  bool _savingA11y = false;
  String? _a11yFeedback;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadData();
      }
    });
  }

  String? _resolveInstitutionId(AuthController auth) {
    final perms = auth.permissions;
    if (perms == null) return null;
    if (perms.teacherScopes.isNotEmpty) {
      return perms.teacherScopes.first.institutionId;
    }
    if (perms.institutionAdminIds.isNotEmpty) {
      return perms.institutionAdminIds.first;
    }
    return null;
  }

  bool _canManageStudent(AuthController auth, BackendStudent student) {
    final perms = auth.permissions;
    if (perms == null || _activeInstitutionId == null) return false;
    if (perms.institutionAdminIds.contains(_activeInstitutionId)) return true;
    for (final scope in perms.teacherScopes) {
      if (scope.institutionId == _activeInstitutionId) {
        for (final cid in student.clusterIds) {
          if (scope.canManageCluster(cid)) return true;
        }
      }
    }
    return false;
  }

  Future<void> _loadData() async {
    final auth = AuthScope.of(context);
    if (!auth.canAccessTeacherPortal) return;
    final institutionId = _resolveInstitutionId(auth);
    if (institutionId == null) return;

    setState(() {
      _loading = true;
      _error = null;
      _activeInstitutionId = institutionId;
    });
    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        auth.apiClient.getInstitution(institutionId),
        auth.apiClient.listClusters(institutionId),
        auth.apiClient.listInstitutionStudents(institutionId),
      ]);
      List<PracticeAssignmentItem> assignments = const <PracticeAssignmentItem>[];
      try {
        assignments = await auth.apiClient.listPracticeAssignments(institutionId);
      } on ApiException {
        assignments = const <PracticeAssignmentItem>[];
      }
      if (!mounted) return;
      final students = results[2] as List<BackendStudent>;
      setState(() {
        _institution = results[0] as InstitutionSummary;
        _clusters = results[1] as List<ClusterSummary>;
        _students = students;
        _practiceAssignments = assignments;
        if (students.isNotEmpty) {
          _draftStudentId ??= students.first.id;
          if (_a11yStudentId == null ||
              !students.any((s) => s.id == _a11yStudentId)) {
            _loadStudentA11yPrefs(students.first);
          }
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isSessionExpired || e.isUnauthorized) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.teacherLogin,
          (_) => false,
        );
        return;
      }
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _loadStudentA11yPrefs(BackendStudent student) {
    final prefs = student.accessibilityPreferences;
    _a11yStudentId = student.id;
    _prefTextSize = (prefs['text_size'] as String?) ?? 'medium';
    _prefButtonSize = (prefs['button_size'] as String?) ?? 'standard';
    _prefContrast = (prefs['colour_contrast'] as String?) ?? 'standard';
    _prefLanguage = (prefs['preferred_language'] as String?) ?? 'en';
    _prefInteraction = (prefs['interaction_mode'] as String?) ?? 'touch';
    final choices = prefs['answer_choices'];
    _prefAnswerChoices = choices is int ? choices.clamp(2, 4) : 3;
    _prefShowHints = (prefs['show_hints'] as bool?) ?? true;
    _a11yFeedback = null;
  }

  Future<void> _saveStudentA11yPrefs(BackendStudent student) async {
    final auth = AuthScope.of(context);
    if (_activeInstitutionId == null || _savingA11y) return;
    setState(() {
      _savingA11y = true;
      _a11yFeedback = null;
    });
    try {
      final updated = await auth.apiClient.updateStudent(
        institutionId: _activeInstitutionId!,
        studentId: student.id,
        accessibilityPreferences: <String, dynamic>{
          ...student.accessibilityPreferences,
          'text_size': _prefTextSize,
          'button_size': _prefButtonSize,
          'colour_contrast': _prefContrast,
          'preferred_language': _prefLanguage,
          'interaction_mode': _prefInteraction,
          'answer_choices': _prefAnswerChoices,
          'show_hints': _prefShowHints,
        },
      );
      if (!mounted) return;
      setState(() {
        _students = _students
            .map((s) => s.id == updated.id ? updated : s)
            .toList(growable: false);
        _a11yFeedback =
            'Saved student-level accessibility preferences for ${updated.displayName}.';
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _a11yFeedback = e.message);
    } finally {
      if (mounted) setState(() => _savingA11y = false);
    }
  }

  Map<String, String> get _clusterNamesById => <String, String>{
    for (final c in _clusters) c.id: c.name,
  };

  void _handleLogout() async {
    final auth = AuthScope.of(context);
    await auth.logout();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.welcome,
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    if (!auth.canAccessTeacherPortal) {
      return UnauthorizedPortalView(
        title: 'Teacher Dashboard',
        message: 'You must sign in with an authorised Teacher account to view this dashboard.',
        onReturn: () => Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.welcome,
          (_) => false,
        ),
      );
    }

    final user = auth.user!;
    final institutionName = _institution?.name ?? 'Loading institution...';
    final clusterSubtitle = _clusters.isEmpty
        ? 'No clusters assigned'
        : '${_clusters.length} assigned ${_clusters.length == 1 ? 'cluster' : 'clusters'}';

    return DashboardShell(
      portalTitle: 'Teacher Dashboard',
      userName: user.fullName,
      institutionName: institutionName,
      subtitle: clusterSubtitle,
      items: _navItems,
      selectedIndex: _selectedIndex,
      onSelectIndex: (index) => setState(() => _selectedIndex = index),
      onRefresh: _loadData,
      onOpenAccountSettings: () => setState(() => _selectedIndex = 6),
      onLogout: _handleLogout,
      isLoading: _loading,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          switch (_selectedIndex) {
            0 => _buildOverviewSection(context),
            1 => _buildStudentsSection(context),
            2 => _buildClustersSection(context),
            3 => _buildLearningProgressSection(context),
            4 => _buildPracticeAssignmentsSection(context),
            5 => _buildAccessibilitySettingsSection(context, auth),
            _ => AccountSettingsSection(onLoggedOut: _handleLogout),
          },
        ],
      ),
    );
  }

  Widget _buildOverviewSection(BuildContext context) {
    final theme = Theme.of(context);
    final studentsWithActivity = _students
        .where((s) => s.progressSummary.isNotEmpty)
        .length;
    final studentsNeedingAttention = _students
        .where((s) => s.topicsNeedingPractice.isNotEmpty)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Overview', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.md),
        DashboardMetricGrid(
          children: [
            DashboardMetricCard(
              key: const Key('teacher_metric_students'),
              label: 'Assigned Students',
              value: '${_students.length}',
              icon: Icons.people_rounded,
              swatch: AppColors.goldSwatch,
              caption: _students.isEmpty
                  ? 'No students assigned yet'
                  : 'Within your authorised clusters',
            ),
            DashboardMetricCard(
              key: const Key('teacher_metric_clusters'),
              label: 'Assigned Clusters',
              value: '${_clusters.length}',
              icon: Icons.groups_rounded,
              swatch: AppColors.mintSwatch,
              caption: _clusters.isEmpty
                  ? 'Awaiting cluster assignment'
                  : _clusters.map((c) => c.name).take(2).join(', '),
            ),
            DashboardMetricCard(
              key: const Key('teacher_metric_activity'),
              label: 'Recent Learning Activity',
              value: studentsWithActivity > 0
                  ? '$studentsWithActivity active'
                  : 'No data yet',
              icon: Icons.auto_stories_rounded,
              swatch: AppColors.periwinkleSwatch,
              caption: studentsWithActivity > 0
                  ? 'Students with synced progress'
                  : 'Appears once devices sync progress',
            ),
            DashboardMetricCard(
              key: const Key('teacher_metric_attention'),
              label: 'Needs Practice',
              value: studentsNeedingAttention > 0
                  ? '$studentsNeedingAttention'
                  : 'None flagged',
              icon: Icons.support_rounded,
              swatch: AppColors.peachSwatch,
              caption: 'Topics flagged for review',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_students.isEmpty)
          const DashboardEmptyState(
            icon: Icons.school_outlined,
            title: 'No Students Assigned Yet',
            message:
                'Once your Institution Administrator assigns students to your clusters, their profiles and progress will appear here.',
          )
        else ...[
          Text('Assigned Students', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final student in _students.take(5))
            _buildStudentTile(context, student),
        ],
      ],
    );
  }

  Widget _buildStudentsSection(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _selectedClusterFilterId == null
        ? _students
        : _students
            .where((s) => s.clusterIds.contains(_selectedClusterFilterId))
            .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            Text('My Students', style: theme.textTheme.headlineSmall),
            if (_clusters.isNotEmpty)
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  ChoiceChip(
                    label: const Text('All Clusters'),
                    selected: _selectedClusterFilterId == null,
                    onSelected: (_) =>
                        setState(() => _selectedClusterFilterId = null),
                  ),
                  for (final cluster in _clusters)
                    ChoiceChip(
                      label: Text(cluster.name),
                      selected: _selectedClusterFilterId == cluster.id,
                      onSelected: (_) =>
                          setState(() => _selectedClusterFilterId = cluster.id),
                    ),
                ],
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (filtered.isEmpty)
          const DashboardEmptyState(
            icon: Icons.people_outline_rounded,
            title: 'No Authorised Students Found',
            message:
                'No students are currently assigned to the selected cluster.',
          )
        else
          for (final student in filtered) _buildStudentTile(context, student),
      ],
    );
  }

  Widget _buildStudentTile(BuildContext context, BackendStudent student) {
    final clusterText = student.clusterIds
        .map((id) => _clusterNamesById[id] ?? id)
        .join(', ');
    final completed = student.completedActivitiesCount;
    final progressText = completed != null
        ? '$completed activities completed'
        : student.progressSummary.isEmpty
        ? 'No progress synced yet'
        : 'Progress synced';
    final lastActivity = student.lastActivityLabel ?? 'No recent activity';

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: ListTile(
        key: Key('teacher_student_tile_${student.id}'),
        leading: CircleAvatar(
          child: Text(
            student.displayName.isNotEmpty
                ? student.displayName[0].toUpperCase()
                : 'S',
          ),
        ),
        title: Text(student.displayName),
        subtitle: Text(
          'Cluster: ${clusterText.isEmpty ? 'Unassigned' : clusterText}  •  '
          'Grade: ${student.learningGrade}\n'
          '$progressText  •  Last activity: $lastActivity',
        ),
        isThreeLine: true,
        trailing: OutlinedButton(
          key: Key('view_student_${student.id}'),
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => StudentDetailScreen(
                  student: student,
                  clusterNamesById: _clusterNamesById,
                ),
              ),
            );
          },
          child: const Text('View Profile'),
        ),
      ),
    );
  }

  Widget _buildClustersSection(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Assigned Clusters', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.md),
        if (_clusters.isEmpty)
          const DashboardEmptyState(
            icon: Icons.groups_outlined,
            title: 'No Assigned Clusters',
            message:
                'Ask your Institution Administrator to assign your account to one or more classroom clusters.',
          )
        else
          for (final cluster in _clusters)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ListTile(
                leading: const Icon(Icons.groups_rounded),
                title: Text(cluster.name),
                subtitle: Text(
                  '${cluster.description ?? 'Classroom cluster'}  •  '
                  '${_students.where((s) => s.clusterIds.contains(cluster.id)).length} students',
                ),
                trailing: TextButton(
                  onPressed: () {
                    setState(() {
                      _selectedClusterFilterId = cluster.id;
                      _selectedIndex = 1;
                    });
                  },
                  child: const Text('View Students'),
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildLearningProgressSection(BuildContext context) {
    final theme = Theme.of(context);
    final gradeCounts = <String, int>{};
    for (final s in _students) {
      gradeCounts[s.learningGrade] = (gradeCounts[s.learningGrade] ?? 0) + 1;
    }
    final allPracticeTopics = <String>{
      for (final s in _students) ...s.topicsNeedingPractice,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Learning Progress', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Supportive, non-competitive overview of learning grades, completed activities, and areas needing gentle reinforcement.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_students.isEmpty)
          const DashboardEmptyState(
            icon: Icons.insights_outlined,
            title: 'No Learning Data Available',
            message: 'Assigned student progress will appear here once synced.',
          )
        else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Grade-Wise Distribution', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final entry in gradeCounts.entries)
                        Chip(
                          label: Text(
                            '${entry.key}: ${entry.value} ${entry.value == 1 ? 'student' : 'students'}',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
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
                  if (allPracticeTopics.isEmpty)
                    const Text(
                      'No topics have been flagged for extra practice yet. Detailed topic-level analytics will populate once learning activity sync APIs are connected.',
                    )
                  else
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final topic in allPracticeTopics)
                          Chip(label: Text(topic)),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _submitPracticeAssignment() async {
    final auth = AuthScope.of(context);
    if (_activeInstitutionId == null ||
        _draftStudentId == null ||
        _savingPractice) {
      return;
    }
    setState(() {
      _savingPractice = true;
      _practiceFeedback = null;
    });
    try {
      final created = await auth.apiClient.createPracticeAssignment(
        institutionId: _activeInstitutionId!,
        studentProfileId: _draftStudentId!,
        learningGrade: _draftGrade,
        topic: _draftTopic,
        activityTitle: _draftActivity,
      );
      if (!mounted) return;
      setState(() {
        _practiceAssignments = <PracticeAssignmentItem>[
          created,
          ..._practiceAssignments,
        ];
        _practiceFeedback =
            'Assigned "${created.activityTitle}" (${created.topic}).';
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _practiceFeedback = e.message);
    } finally {
      if (mounted) setState(() => _savingPractice = false);
    }
  }

  Future<void> _completePracticeAssignment(PracticeAssignmentItem item) async {
    final auth = AuthScope.of(context);
    if (_activeInstitutionId == null) return;
    try {
      final updated = await auth.apiClient.updatePracticeAssignment(
        institutionId: _activeInstitutionId!,
        assignmentId: item.id,
        status: 'completed',
      );
      if (!mounted) return;
      setState(() {
        _practiceAssignments = _practiceAssignments
            .map((a) => a.id == updated.id ? updated : a)
            .toList(growable: false);
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _practiceFeedback = e.message);
    }
  }

  Widget _buildPracticeAssignmentsSection(BuildContext context) {
    final theme = Theme.of(context);
    final studentNamesById = <String, String>{
      for (final s in _students) s.id: s.displayName,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Practice Assignments', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Assign targeted practice activities to students within your authorised clusters.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _students.any((s) => s.id == _draftStudentId)
                      ? _draftStudentId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Authorised Student',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final s in _students)
                      DropdownMenuItem(value: s.id, child: Text(s.displayName)),
                  ],
                  onChanged: (value) => setState(() => _draftStudentId = value),
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _draftGrade,
                  decoration: const InputDecoration(
                    labelText: 'Learning Grade',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'kg', child: Text('Kindergarten (KG)')),
                    DropdownMenuItem(value: 'class_1', child: Text('Class 1')),
                    DropdownMenuItem(value: 'class_2', child: Text('Class 2')),
                    DropdownMenuItem(value: 'class_3', child: Text('Class 3')),
                    DropdownMenuItem(value: 'class_4', child: Text('Class 4')),
                    DropdownMenuItem(value: 'class_5', child: Text('Class 5')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _draftGrade = value);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _draftTopic,
                  decoration: const InputDecoration(
                    labelText: 'Topic',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Counting Coins',
                      child: Text('Counting Coins'),
                    ),
                    DropdownMenuItem(
                      value: 'Making Change',
                      child: Text('Making Change'),
                    ),
                    DropdownMenuItem(
                      value: 'Needs vs Wants',
                      child: Text('Needs vs Wants'),
                    ),
                    DropdownMenuItem(
                      value: 'Saving Goals',
                      child: Text('Saving Goals'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _draftTopic = value);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _draftActivity,
                  decoration: const InputDecoration(
                    labelText: 'Activity',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Match Coin Values',
                      child: Text('Match Coin Values'),
                    ),
                    DropdownMenuItem(
                      value: 'Shopkeeper Checkout',
                      child: Text('Shopkeeper Checkout'),
                    ),
                    DropdownMenuItem(
                      value: 'Piggy Bank Planner',
                      child: Text('Piggy Bank Planner'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _draftActivity = value);
                  },
                ),
                if (_practiceFeedback != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _practiceFeedback!,
                    style: TextStyle(color: theme.colorScheme.primary),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  key: const Key('teacher_assign_practice_button'),
                  onPressed: (_students.isEmpty || _savingPractice)
                      ? null
                      : _submitPracticeAssignment,
                  icon: const Icon(Icons.assignment_turned_in_outlined),
                  label: Text(
                    _savingPractice ? 'Assigning...' : 'Assign Practice Activity',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Assigned Practice Activities', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        if (_practiceAssignments.isEmpty)
          const Text('No practice activities assigned yet.')
        else
          for (final item in _practiceAssignments)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ListTile(
                leading: Icon(
                  item.isCompleted
                      ? Icons.check_circle_rounded
                      : Icons.assignment_outlined,
                ),
                title: Text('${item.activityTitle} — ${item.topic}'),
                subtitle: Text(
                  'Student: ${studentNamesById[item.studentProfileId] ?? item.studentProfileId}  •  '
                  'Grade: ${item.learningGrade}  •  Status: ${item.status}',
                ),
                trailing: item.isCompleted
                    ? const Chip(label: Text('Completed'))
                    : OutlinedButton(
                        key: Key('complete_practice_${item.id}'),
                        onPressed: () => _completePracticeAssignment(item),
                        child: const Text('Mark Completed'),
                      ),
              ),
            ),
      ],
    );
  }

  Widget _buildAccessibilitySettingsSection(
    BuildContext context,
    AuthController auth,
  ) {
    final theme = Theme.of(context);
    final selectedStudent = _students.cast<BackendStudent?>().firstWhere(
      (s) => s?.id == _a11yStudentId,
      orElse: () => _students.isNotEmpty ? _students.first : null,
    );
    final canManage =
        selectedStudent != null && _canManageStudent(auth, selectedStudent);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Student Accessibility Settings',
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.cyanSwatch.cardFill,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: AppColors.cyanSwatch.border),
          ),
          child: const Text(
            'Student-level preferences (text size, button size, contrast, language, answer choices, and hints) follow the student profile across sessions. Physical device hardware properties such as screen brightness or OS volume remain device-local and cannot be altered remotely.',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (selectedStudent == null)
          const DashboardEmptyState(
            icon: Icons.accessibility_new_outlined,
            title: 'No Students Available',
            message: 'Assign students to your cluster to configure student-level accessibility preferences.',
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: selectedStudent.id,
                    decoration: const InputDecoration(
                      labelText: 'Select Student',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final s in _students)
                        DropdownMenuItem(value: s.id, child: Text(s.displayName)),
                    ],
                    onChanged: (id) {
                      final match = _students.firstWhere((s) => s.id == id);
                      setState(() => _loadStudentA11yPrefs(match));
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md,
                    children: [
                      SizedBox(
                        width: 260,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _prefTextSize,
                          decoration: const InputDecoration(
                            labelText: 'Text Size',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'medium', child: Text('Standard (100%)')),
                            DropdownMenuItem(value: 'large', child: Text('Large (125%)')),
                            DropdownMenuItem(value: 'extraLarge', child: Text('Extra Large (150%)')),
                          ],
                          onChanged: canManage
                              ? (v) => setState(() => _prefTextSize = v ?? 'medium')
                              : null,
                        ),
                      ),
                      SizedBox(
                        width: 260,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _prefButtonSize,
                          decoration: const InputDecoration(
                            labelText: 'Button Size',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'standard', child: Text('Standard')),
                            DropdownMenuItem(value: 'large', child: Text('Large')),
                            DropdownMenuItem(value: 'extraLarge', child: Text('Extra Large')),
                          ],
                          onChanged: canManage
                              ? (v) => setState(() => _prefButtonSize = v ?? 'standard')
                              : null,
                        ),
                      ),
                      SizedBox(
                        width: 260,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _prefContrast,
                          decoration: const InputDecoration(
                            labelText: 'Colour Contrast',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'standard', child: Text('Standard Warm Cream')),
                            DropdownMenuItem(value: 'highContrastLight', child: Text('High-Contrast Light')),
                            DropdownMenuItem(value: 'highContrastDark', child: Text('High-Contrast Dark')),
                          ],
                          onChanged: canManage
                              ? (v) => setState(() => _prefContrast = v ?? 'standard')
                              : null,
                        ),
                      ),
                      SizedBox(
                        width: 260,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _prefLanguage,
                          decoration: const InputDecoration(
                            labelText: 'Preferred Language',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'en', child: Text('English')),
                            DropdownMenuItem(value: 'ta', child: Text('Tamil (தமிழ்)')),
                          ],
                          onChanged: canManage
                              ? (v) => setState(() => _prefLanguage = v ?? 'en')
                              : null,
                        ),
                      ),
                      SizedBox(
                        width: 260,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _prefInteraction,
                          decoration: const InputDecoration(
                            labelText: 'Interaction Preference',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'touch', child: Text('Touch / Mouse')),
                            DropdownMenuItem(value: 'keyboard', child: Text('Keyboard Navigation')),
                            DropdownMenuItem(value: 'switch_scan', child: Text('Single-Switch Scanning')),
                          ],
                          onChanged: canManage
                              ? (v) => setState(() => _prefInteraction = v ?? 'touch')
                              : null,
                        ),
                      ),
                      SizedBox(
                        width: 260,
                        child: DropdownButtonFormField<int>(
                          isExpanded: true,
                          initialValue: _prefAnswerChoices,
                          decoration: const InputDecoration(
                            labelText: 'Number of Answer Choices',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: 2, child: Text('2 Choices (Simplified)')),
                            DropdownMenuItem(value: 3, child: Text('3 Choices')),
                            DropdownMenuItem(value: 4, child: Text('4 Choices')),
                          ],
                          onChanged: canManage
                              ? (v) => setState(() => _prefAnswerChoices = v ?? 3)
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show Hints & Step-by-Step Guidance'),
                    subtitle: const Text(
                      'Provides gentle instructional prompts during learning activities.',
                    ),
                    value: _prefShowHints,
                    onChanged: canManage
                        ? (v) => setState(() => _prefShowHints = v)
                        : null,
                  ),
                  if (_a11yFeedback != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      _a11yFeedback!,
                      style: TextStyle(color: theme.colorScheme.primary),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      key: const Key('teacher_save_a11y_button'),
                      onPressed: (canManage && !_savingA11y)
                          ? () => _saveStudentA11yPrefs(selectedStudent)
                          : null,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(
                        canManage
                            ? (_savingA11y ? 'Saving...' : 'Save Student Preferences')
                            : 'View Only (Cluster Management Permission Required)',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
