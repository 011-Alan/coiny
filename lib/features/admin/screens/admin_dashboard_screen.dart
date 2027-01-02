import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../dashboard/widgets/dashboard_shell.dart';
import '../../teacher/screens/student_detail_screen.dart';

/// Dedicated Institution Administrator Dashboard scoped strictly to the
/// administrator's authorised institution(s).
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  static const List<DashboardNavItem> _navItems = <DashboardNavItem>[
    DashboardNavItem(
      keyName: 'admin_dashboard',
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
    ),
    DashboardNavItem(
      keyName: 'admin_students',
      label: 'Students',
      icon: Icons.school_outlined,
      selectedIcon: Icons.school_rounded,
    ),
    DashboardNavItem(
      keyName: 'admin_teachers',
      label: 'Teachers',
      icon: Icons.badge_outlined,
      selectedIcon: Icons.badge_rounded,
    ),
    DashboardNavItem(
      keyName: 'admin_clusters',
      label: 'Clusters',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded,
    ),
    DashboardNavItem(
      keyName: 'admin_learning',
      label: 'Learning Overview',
      icon: Icons.insights_outlined,
      selectedIcon: Icons.insights_rounded,
    ),
    DashboardNavItem(
      keyName: 'admin_devices',
      label: 'Device Management',
      icon: Icons.devices_outlined,
      selectedIcon: Icons.devices_rounded,
    ),
    DashboardNavItem(
      keyName: 'admin_settings',
      label: 'Institution Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
    ),
    DashboardNavItem(
      keyName: 'admin_account',
      label: 'Account Settings',
      icon: Icons.manage_accounts_outlined,
      selectedIcon: Icons.manage_accounts_rounded,
    ),
  ];

  int _selectedIndex = 0;
  bool _loading = false;
  String? _error;
  String? _notice;

  String? _institutionId;
  InstitutionSummary? _institution;
  List<ClusterSummary> _clusters = const <ClusterSummary>[];
  List<BackendStudent> _students = const <BackendStudent>[];
  List<TeacherSummary> _teachers = const <TeacherSummary>[];
  List<DeviceSummary> _devices = const <DeviceSummary>[];
  List<InstitutionInvitation> _invitations = const <InstitutionInvitation>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadAll();
      }
    });
  }

  Future<void> _loadAll() async {
    final auth = AuthScope.of(context);
    if (!auth.canAccessInstitutionAdminPortal) return;
    final instId = auth.permissions!.institutionAdminIds.first;

    setState(() {
      _loading = true;
      _error = null;
      _institutionId = instId;
    });
    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        auth.apiClient.getInstitution(instId),
        auth.apiClient.listClusters(instId),
        auth.apiClient.listInstitutionStudents(instId),
        auth.apiClient.listTeachers(instId),
        auth.apiClient.listDevices(instId),
        auth.apiClient.listInstitutionInvitations(instId),
      ]);
      if (!mounted) return;
      setState(() {
        _institution = results[0] as InstitutionSummary;
        _clusters = results[1] as List<ClusterSummary>;
        _students = results[2] as List<BackendStudent>;
        _teachers = results[3] as List<TeacherSummary>;
        _devices = results[4] as List<DeviceSummary>;
        _invitations = results[5] as List<InstitutionInvitation>;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isUnauthorized || e.isSessionExpired) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.adminLogin,
          (_) => false,
        );
        return;
      }
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, String> get _clusterNamesById => <String, String>{
    for (final c in _clusters) c.id: c.name,
  };

  Map<String, String> get _studentNamesById => <String, String>{
    for (final s in _students) s.id: s.displayName,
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

  Future<void> _openClusterDialog({ClusterSummary? existing}) async {
    if (_institutionId == null) return;
    final auth = AuthScope.of(context);
    final notice = await showDialog<String>(
      context: context,
      builder: (_) => _ClusterFormDialog(
        apiClient: auth.apiClient,
        institutionId: _institutionId!,
        existing: existing,
      ),
    );
    if (!mounted || notice == null) return;
    setState(() => _notice = notice);
    await _loadAll();
  }

  Future<void> _openCreateOrEditStudentDialog({BackendStudent? existing}) async {
    if (_institutionId == null) return;
    if (existing == null && _clusters.isEmpty) {
      setState(() => _error = 'Create a cluster first before adding a student.');
      return;
    }
    final auth = AuthScope.of(context);
    final notice = await showDialog<String>(
      context: context,
      builder: (_) => _StudentFormDialog(
        apiClient: auth.apiClient,
        institutionId: _institutionId!,
        clusters: _clusters,
        existing: existing,
      ),
    );
    if (!mounted || notice == null) return;
    setState(() => _notice = notice);
    await _loadAll();
  }

  Future<void> _openTransferStudentDialog(BackendStudent student) async {
    if (_institutionId == null) return;
    final activeClusters = _clusters.where((c) => c.isActive).toList();
    if (activeClusters.isEmpty) {
      setState(() => _error = 'No active clusters are available for transfer.');
      return;
    }
    final auth = AuthScope.of(context);
    final notice = await showDialog<String>(
      context: context,
      builder: (_) => _TransferStudentClusterDialog(
        apiClient: auth.apiClient,
        institutionId: _institutionId!,
        student: student,
        activeClusters: activeClusters,
      ),
    );
    if (!mounted || notice == null) return;
    setState(() => _notice = notice);
    await _loadAll();
  }

  Future<void> _openInviteTeacherDialog() async {
    if (_institutionId == null) return;
    final auth = AuthScope.of(context);
    final notice = await showDialog<String>(
      context: context,
      builder: (_) => _InviteTeacherDialog(
        apiClient: auth.apiClient,
        institutionId: _institutionId!,
        clusters: _clusters,
      ),
    );
    if (!mounted || notice == null) return;
    setState(() => _notice = notice);
    await _loadAll();
  }

  Future<void> _removeTeacherFromCluster(
    TeacherSummary teacher,
    String clusterId,
  ) async {
    if (_institutionId == null) return;
    final auth = AuthScope.of(context);
    try {
      await auth.apiClient.removeTeacherFromCluster(
        institutionId: _institutionId!,
        clusterId: clusterId,
        teacherProfileId: teacher.teacherProfileId,
      );
      if (!mounted) return;
      final clusterName = _clusterNamesById[clusterId] ?? clusterId;
      setState(
        () => _notice =
            'Removed ${teacher.displayName} from "$clusterName".',
      );
      await _loadAll();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Future<void> _openAssignToClusterDialog({
    required bool isTeacher,
    required String targetId,
    required String targetName,
  }) async {
    if (_institutionId == null || _clusters.isEmpty) return;
    final auth = AuthScope.of(context);
    var selectedClusterId = _clusters.first.id;
    var canManage = false;
    var submitting = false;
    String? dialogError;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Assign $targetName to Cluster'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: selectedClusterId,
                  decoration: const InputDecoration(
                    labelText: 'Cluster',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final c in _clusters)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedClusterId = v);
                  },
                ),
                if (isTeacher)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Can manage students'),
                    value: canManage,
                    onChanged: (v) =>
                        setDialogState(() => canManage = v ?? false),
                  ),
                if (dialogError != null)
                  Text(
                    dialogError!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: submitting
                  ? null
                  : () async {
                      setDialogState(() {
                        submitting = true;
                        dialogError = null;
                      });
                      try {
                        if (isTeacher) {
                          await auth.apiClient.assignTeacherToCluster(
                            institutionId: _institutionId!,
                            teacherProfileId: targetId,
                            clusterId: selectedClusterId,
                            canManageStudents: canManage,
                          );
                        } else {
                          await auth.apiClient.assignStudentToCluster(
                            institutionId: _institutionId!,
                            studentProfileId: targetId,
                            clusterId: selectedClusterId,
                          );
                        }
                        if (!dialogContext.mounted) return;
                        Navigator.of(dialogContext).pop();
                        setState(() => _notice = 'Cluster assignment updated.');
                        await _loadAll();
                      } on ApiException catch (e) {
                        if (!dialogContext.mounted) return;
                        setDialogState(() {
                          submitting = false;
                          dialogError = e.message;
                        });
                      }
                    },
              child: const Text('Assign'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPairDeviceDialog() async {
    if (_institutionId == null || _clusters.isEmpty || _students.isEmpty) {
      setState(
        () => _error = 'At least one cluster and one student are required to pair a device.',
      );
      return;
    }
    final auth = AuthScope.of(context);
    final paired = await showDialog<bool>(
      context: context,
      builder: (_) => _PairDeviceDialog(
        apiClient: auth.apiClient,
        institutionId: _institutionId!,
        clusters: _clusters,
        students: _students,
      ),
    );
    if (!mounted || paired != true) return;
    setState(() => _notice = 'Student device paired.');
    await _loadAll();
  }

  Future<void> _revokeDevice(DeviceSummary device) async {
    if (_institutionId == null) return;
    final auth = AuthScope.of(context);
    try {
      await auth.apiClient.revokeDevice(
        institutionId: _institutionId!,
        deviceId: device.deviceId,
      );
      if (!mounted) return;
      setState(() => _notice = 'Revoked device "${device.deviceName}".');
      await _loadAll();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Future<void> _resendInvitation(InstitutionInvitation inv) async {
    if (_institutionId == null) return;
    final auth = AuthScope.of(context);
    try {
      await auth.apiClient.resendInstitutionInvitation(
        institutionId: _institutionId!,
        invitationId: inv.id,
      );
      if (!mounted) return;
      setState(() => _notice = 'Resent invitation to ${inv.targetName}.');
      await _loadAll();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Future<void> _revokeInvitation(InstitutionInvitation inv) async {
    if (_institutionId == null) return;
    final auth = AuthScope.of(context);
    try {
      await auth.apiClient.revokeInstitutionInvitation(
        institutionId: _institutionId!,
        invitationId: inv.id,
      );
      if (!mounted) return;
      setState(() => _notice = 'Revoked invitation for ${inv.targetName}.');
      await _loadAll();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Future<void> _toggleTeacherStatus(TeacherSummary teacher) async {
    if (_institutionId == null) return;
    final auth = AuthScope.of(context);
    try {
      await auth.apiClient.updateTeacherStatus(
        institutionId: _institutionId!,
        teacherProfileId: teacher.teacherProfileId,
        isActive: !teacher.isActive,
      );
      if (!mounted) return;
      setState(
        () => _notice = teacher.isActive
            ? 'Deactivated ${teacher.displayName}.'
            : 'Activated ${teacher.displayName}.',
      );
      await _loadAll();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Future<void> _toggleStudentStatus(BackendStudent student) async {
    if (_institutionId == null) return;
    final auth = AuthScope.of(context);
    final nextStatus = student.status == 'active' ? 'inactive' : 'active';
    try {
      await auth.apiClient.updateStudentStatus(
        institutionId: _institutionId!,
        studentId: student.id,
        status: nextStatus,
      );
      if (!mounted) return;
      setState(
        () => _notice = 'Updated ${student.displayName} status to $nextStatus.',
      );
      await _loadAll();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    if (!auth.canAccessInstitutionAdminPortal) {
      return UnauthorizedPortalView(
        title: 'Institution Administration',
        message:
            'Institution Administrator privileges are required to view this dashboard.',
        onReturn: () => Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.welcome,
          (_) => false,
        ),
      );
    }

    final user = auth.user!;
    final institutionName = _institution?.name ?? 'Loading institution...';

    return DashboardShell(
      portalTitle: 'Institution Admin',
      userName: user.fullName,
      institutionName: institutionName,
      subtitle: _institution != null ? 'Code: ${_institution!.code}' : null,
      items: _navItems,
      selectedIndex: _selectedIndex,
      onSelectIndex: (index) => setState(() => _selectedIndex = index),
      onRefresh: _loadAll,
      onOpenAccountSettings: () => setState(() => _selectedIndex = 7),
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
          if (_notice != null) ...[
            Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Text(
                  _notice!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          switch (_selectedIndex) {
            0 => _buildOverviewSection(context),
            1 => _buildStudentsSection(context),
            2 => _buildTeachersSection(context),
            3 => _buildClustersSection(context),
            4 => _buildLearningOverviewSection(context),
            5 => _buildDevicesSection(context),
            6 => _buildInstitutionSettingsSection(context),
            _ => AccountSettingsSection(onLoggedOut: _handleLogout),
          },
        ],
      ),
    );
  }

  Widget _buildOverviewSection(BuildContext context) {
    final theme = Theme.of(context);
    final activeProgressCount = _students
        .where((s) => s.progressSummary.isNotEmpty)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Institutional Overview', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.md),
        DashboardMetricGrid(
          children: [
            DashboardMetricCard(
              key: const Key('admin_metric_students'),
              label: 'Total Students',
              value: '${_students.length}',
              icon: Icons.school_rounded,
              swatch: AppColors.goldSwatch,
            ),
            DashboardMetricCard(
              key: const Key('admin_metric_teachers'),
              label: 'Total Teachers',
              value: '${_teachers.length}',
              icon: Icons.badge_rounded,
              swatch: AppColors.mintSwatch,
            ),
            DashboardMetricCard(
              key: const Key('admin_metric_clusters'),
              label: 'Total Clusters',
              value: '${_clusters.length}',
              icon: Icons.groups_rounded,
              swatch: AppColors.periwinkleSwatch,
            ),
            DashboardMetricCard(
              key: const Key('admin_metric_activity'),
              label: 'Recent Activity',
              value: activeProgressCount > 0
                  ? '$activeProgressCount active'
                  : 'No data yet',
              icon: Icons.auto_stories_rounded,
              swatch: AppColors.peachSwatch,
              caption: '${_devices.where((d) => d.isActive).length} active paired devices',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStudentsSection(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            Text('Student Management', style: theme.textTheme.headlineSmall),
            FilledButton.icon(
              key: const Key('admin_add_student_button'),
              onPressed: () => _openCreateOrEditStudentDialog(),
              icon: const Icon(Icons.person_add_outlined),
              label: const Text('Add Student'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (_students.isEmpty)
          const DashboardEmptyState(
            icon: Icons.school_outlined,
            title: 'No Students Yet',
            message: 'Create your first student profile and assign them to a cluster.',
          )
        else
          for (final student in _students)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(
                    student.displayName.isNotEmpty
                        ? student.displayName[0].toUpperCase()
                        : 'S',
                  ),
                ),
                title: Text(student.displayName),
                subtitle: Text(
                  'Grade: ${student.learningGrade}  •  Status: ${student.status}\n'
                  'Clusters: ${student.clusterIds.map((id) => _clusterNamesById[id] ?? id).join(', ')}',
                ),
                isThreeLine: true,
                trailing: Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    IconButton(
                      tooltip: 'View student details',
                      icon: const Icon(Icons.visibility_outlined),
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
                    ),
                    IconButton(
                      tooltip: 'Edit student',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () =>
                          _openCreateOrEditStudentDialog(existing: student),
                    ),
                    IconButton(
                      tooltip: 'Assign to cluster',
                      icon: const Icon(Icons.group_add_outlined),
                      onPressed: () => _openAssignToClusterDialog(
                        isTeacher: false,
                        targetId: student.id,
                        targetName: student.displayName,
                      ),
                    ),
                    IconButton(
                      key: Key('transfer_student_${student.id}'),
                      tooltip: 'Transfer to another cluster',
                      icon: const Icon(Icons.swap_horiz_rounded),
                      onPressed: () => _openTransferStudentDialog(student),
                    ),
                    IconButton(
                      tooltip: student.status == 'active'
                          ? 'Deactivate student'
                          : 'Activate student',
                      icon: Icon(
                        student.status == 'active'
                            ? Icons.person_off_outlined
                            : Icons.person_outline_rounded,
                      ),
                      onPressed: () => _toggleStudentStatus(student),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildTeachersSection(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            Text('Teacher Management', style: theme.textTheme.headlineSmall),
            FilledButton.icon(
              key: const Key('admin_invite_teacher_button'),
              onPressed: _openInviteTeacherDialog,
              icon: const Icon(Icons.mail_outline_rounded),
              label: const Text('Invite Teacher'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (_teachers.isEmpty)
          const DashboardEmptyState(
            icon: Icons.badge_outlined,
            title: 'No Teachers Assigned Yet',
            message: 'Use "Invite Teacher" to onboard educators into your institution.',
          )
        else
          for (final teacher in _teachers)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        child: Icon(Icons.person_outline),
                      ),
                      title: Text(teacher.displayName),
                      subtitle: Text(
                        '${teacher.primaryEmail ?? teacher.primaryPhone ?? 'No contact listed'}  •  '
                        '${teacher.isActive ? 'Active' : 'Inactive'}',
                      ),
                      trailing: Wrap(
                        spacing: AppSpacing.xs,
                        children: [
                          OutlinedButton(
                            onPressed: () => _openAssignToClusterDialog(
                              isTeacher: true,
                              targetId: teacher.teacherProfileId,
                              targetName: teacher.displayName,
                            ),
                            child: const Text('Assign Cluster'),
                          ),
                          OutlinedButton(
                            key: Key('toggle_teacher_${teacher.teacherProfileId}'),
                            onPressed: () => _toggleTeacherStatus(teacher),
                            child: Text(
                              teacher.isActive ? 'Deactivate' : 'Activate',
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (teacher.clusterIds.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final cid in teacher.clusterIds)
                            InputChip(
                              key: Key(
                                'remove_teacher_${teacher.teacherProfileId}_cluster_$cid',
                              ),
                              label: Text(_clusterNamesById[cid] ?? cid),
                              deleteButtonTooltipMessage:
                                  'Remove cluster assignment',
                              onDeleted: () =>
                                  _removeTeacherFromCluster(teacher, cid),
                            ),
                        ],
                      ),
                    ] else
                      Text(
                        'Assigned Clusters: None',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        const SizedBox(height: AppSpacing.lg),
        Text('Pending & Recent Invitations', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        if (_invitations.isEmpty)
          const Text('No invitations issued yet.')
        else
          for (final inv in _invitations)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ListTile(
                leading: const Icon(Icons.mail_outline_rounded),
                title: Text('${inv.targetName} (${inv.invitedRole})'),
                subtitle: Text(
                  '${inv.targetEmail ?? inv.targetPhone ?? 'No contact'}  •  Status: ${inv.status}',
                ),
                trailing: Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    if (inv.canResend)
                      OutlinedButton(
                        key: Key('resend_inv_${inv.id}'),
                        onPressed: () => _resendInvitation(inv),
                        child: const Text('Resend'),
                      ),
                    if (inv.canRevoke)
                      OutlinedButton(
                        key: Key('revoke_inv_${inv.id}'),
                        onPressed: () => _revokeInvitation(inv),
                        child: const Text('Revoke'),
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildClustersSection(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            Text('Cluster Management', style: theme.textTheme.headlineSmall),
            FilledButton.icon(
              key: const Key('admin_create_cluster_button'),
              onPressed: () => _openClusterDialog(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create Cluster'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (_clusters.isEmpty)
          const DashboardEmptyState(
            icon: Icons.groups_outlined,
            title: 'No Clusters Created Yet',
            message: 'Create classroom clusters to organize teachers and students.',
          )
        else
          for (final cluster in _clusters)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ListTile(
                leading: const Icon(Icons.groups_rounded),
                title: Text(
                  cluster.isActive
                      ? cluster.name
                      : '${cluster.name} (Inactive)',
                ),
                subtitle: Text(
                  '${cluster.description ?? (cluster.isActive ? 'Active classroom cluster' : 'Inactive classroom cluster')}\n'
                  'Teachers: ${_teachers.where((t) => t.clusterIds.contains(cluster.id)).length}  •  '
                  'Students: ${_students.where((s) => s.clusterIds.contains(cluster.id)).length}',
                ),
                isThreeLine: true,
                trailing: OutlinedButton.icon(
                  key: Key('edit_cluster_${cluster.id}'),
                  onPressed: () => _openClusterDialog(existing: cluster),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit'),
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildLearningOverviewSection(BuildContext context) {
    final theme = Theme.of(context);
    final byGrade = <String, int>{};
    for (final s in _students) {
      byGrade[s.learningGrade] = (byGrade[s.learningGrade] ?? 0) + 1;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Institutional Learning Overview', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.md),
        if (_students.isEmpty)
          const DashboardEmptyState(
            icon: Icons.insights_outlined,
            title: 'No Learning Activity Yet',
            message: 'Institutional learning summaries will appear here once student profiles sync progress.',
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Students by Learning Grade', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final entry in byGrade.entries)
                        Chip(label: Text('${entry.key}: ${entry.value}')),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDevicesSection(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            Text('Device Management', style: theme.textTheme.headlineSmall),
            FilledButton.icon(
              key: const Key('admin_pair_device_button'),
              onPressed: _openPairDeviceDialog,
              icon: const Icon(Icons.add_link_rounded),
              label: const Text('Pair Student Device'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Manage paired student app registrations and revoke lost or retired credentials. Coiny does not perform remote hardware device control.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_devices.isEmpty)
          const DashboardEmptyState(
            icon: Icons.devices_outlined,
            title: 'No Paired Student Devices',
            message: 'Pair a student device to allow passwordless student sync without exposing account credentials.',
          )
        else
          for (final device in _devices)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ListTile(
                leading: Icon(
                  device.devicePlatform == 'windows'
                      ? Icons.laptop_windows_outlined
                      : Icons.tablet_android_outlined,
                ),
                title: Text(device.deviceName),
                subtitle: Text(
                  'Platform: ${device.devicePlatform}  •  Status: ${device.status}\n'
                  'Student: ${_studentNamesById[device.studentProfileId] ?? device.studentProfileId}  •  '
                  'Cluster: ${_clusterNamesById[device.clusterId] ?? device.clusterId}',
                ),
                isThreeLine: true,
                trailing: device.isActive
                    ? OutlinedButton(
                        key: Key('revoke_device_${device.deviceId}'),
                        onPressed: () => _revokeDevice(device),
                        child: const Text('Revoke'),
                      )
                    : const Chip(label: Text('Revoked')),
              ),
            ),
      ],
    );
  }

  Widget _buildInstitutionSettingsSection(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Institution Settings', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        const PendingBackendBanner(
          title: 'Institution Configuration Persistence Pending Backend API',
          details:
              'Institution metadata is read from GET /api/v1/institutions/{id}. Dedicated institution-wide preference update endpoints are planned for a future milestone.',
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _institution?.name ?? 'Institution',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text('Institution Code: ${_institution?.code ?? '-'}'),
                Text('Verification Status: ${_institution?.status ?? '-'}'),
                if (_institution?.contactEmail != null)
                  Text('Contact Email: ${_institution!.contactEmail}'),
                if (_institution?.contactPhone != null)
                  Text('Contact Phone: ${_institution!.contactPhone}'),
                if (_institution?.address != null)
                  Text('Address: ${_institution!.address}'),
                const SizedBox(height: AppSpacing.md),
                const Divider(),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Setting Scope Boundaries',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  '• Institution-wide defaults: default curriculum language and baseline onboarding policies.\n'
                  '• Student-specific settings: individualized text scale, contrast, answer choices, and hints configured per student.\n'
                  '• Device-specific settings: physical screen brightness, OS volume, and local TTS voices remain controlled locally on each device.',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ClusterFormDialog extends StatefulWidget {
  const _ClusterFormDialog({
    required this.apiClient,
    required this.institutionId,
    this.existing,
  });

  final CoinyApiClient apiClient;
  final String institutionId;
  final ClusterSummary? existing;

  @override
  State<_ClusterFormDialog> createState() => _ClusterFormDialogState();
}

class _ClusterFormDialogState extends State<_ClusterFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late bool _isActive;
  bool _submitting = false;
  String? _error;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _descCtrl = TextEditingController(text: widget.existing?.description ?? '');
    _isActive = widget.existing?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Cluster name is required.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      if (_isEdit) {
        await widget.apiClient.updateCluster(
          institutionId: widget.institutionId,
          clusterId: widget.existing!.id,
          name: _nameCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          isActive: _isActive,
        );
        if (!mounted) return;
        Navigator.of(context).pop('Cluster updated.');
      } else {
        await widget.apiClient.createCluster(
          institutionId: widget.institutionId,
          name: _nameCtrl.text.trim(),
          description: _descCtrl.text.trim(),
        );
        if (!mounted) return;
        Navigator.of(context).pop('Cluster created.');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEdit ? 'Edit Cluster' : 'Create Cluster'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('create_cluster_name_field'),
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Cluster Name (e.g. Grade 1 - A)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              key: const Key('create_cluster_description_field'),
              controller: _descCtrl,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_isEdit) ...[
              const SizedBox(height: AppSpacing.xs),
              SwitchListTile(
                key: const Key('edit_cluster_active_switch'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Cluster Active'),
                value: _isActive,
                onChanged: _submitting
                    ? null
                    : (v) => setState(() => _isActive = v),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('create_cluster_submit_button'),
          onPressed: _submitting ? null : _submit,
          child: Text(_isEdit ? 'Save Changes' : 'Create'),
        ),
      ],
    );
  }
}

class _StudentFormDialog extends StatefulWidget {
  const _StudentFormDialog({
    required this.apiClient,
    required this.institutionId,
    required this.clusters,
    this.existing,
  });

  final CoinyApiClient apiClient;
  final String institutionId;
  final List<ClusterSummary> clusters;
  final BackendStudent? existing;

  @override
  State<_StudentFormDialog> createState() => _StudentFormDialogState();
}

class _StudentFormDialogState extends State<_StudentFormDialog> {
  late final TextEditingController _nameCtrl;
  late String _grade;
  late String _clusterId;
  bool _submitting = false;
  String? _error;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.displayName ?? '');
    _grade = widget.existing?.learningGrade ?? 'kg';
    _clusterId = _isEdit ? '' : widget.clusters.first.id;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Student name is required.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      if (!_isEdit) {
        await widget.apiClient.createStudent(
          institutionId: widget.institutionId,
          displayName: _nameCtrl.text.trim(),
          learningGrade: _grade,
          clusterId: _clusterId,
        );
      } else {
        await widget.apiClient.updateStudent(
          institutionId: widget.institutionId,
          studentId: widget.existing!.id,
          displayName: _nameCtrl.text.trim(),
          learningGrade: _grade,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(
        _isEdit ? 'Student profile updated.' : 'Student profile created.',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEdit ? 'Edit Student' : 'Create Student Profile'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('student_form_name_field'),
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Student Display Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _grade,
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
              onChanged: (v) {
                if (v != null) setState(() => _grade = v);
              },
            ),
            if (!_isEdit) ...[
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _clusterId,
                decoration: const InputDecoration(
                  labelText: 'Assign to Cluster',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final c in widget.clusters)
                    DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _clusterId = v);
                },
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('student_form_submit_button'),
          onPressed: _submitting ? null : _submit,
          child: Text(_isEdit ? 'Save Changes' : 'Create Student'),
        ),
      ],
    );
  }
}

class _TransferStudentClusterDialog extends StatefulWidget {
  const _TransferStudentClusterDialog({
    required this.apiClient,
    required this.institutionId,
    required this.student,
    required this.activeClusters,
  });

  final CoinyApiClient apiClient;
  final String institutionId;
  final BackendStudent student;
  final List<ClusterSummary> activeClusters;

  @override
  State<_TransferStudentClusterDialog> createState() =>
      _TransferStudentClusterDialogState();
}

class _TransferStudentClusterDialogState
    extends State<_TransferStudentClusterDialog> {
  late String _targetClusterId;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final other = widget.activeClusters
        .where((c) => !widget.student.clusterIds.contains(c.id))
        .toList();
    _targetClusterId = other.isNotEmpty
        ? other.first.id
        : widget.activeClusters.first.id;
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.apiClient.transferStudentCluster(
        institutionId: widget.institutionId,
        studentId: widget.student.id,
        toClusterId: _targetClusterId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        'Transferred ${widget.student.displayName} to the selected cluster while preserving learning progress.',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Transfer ${widget.student.displayName}'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Move this student to a different cluster. All existing learning progress and accessibility preferences will be preserved.',
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              key: const Key('transfer_student_cluster_dropdown'),
              isExpanded: true,
              initialValue: _targetClusterId,
              decoration: const InputDecoration(
                labelText: 'Destination Cluster',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final c in widget.activeClusters)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _targetClusterId = v);
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('transfer_student_submit_button'),
          onPressed: _submitting ? null : _submit,
          child: const Text('Transfer'),
        ),
      ],
    );
  }
}

class _InviteTeacherDialog extends StatefulWidget {
  const _InviteTeacherDialog({
    required this.apiClient,
    required this.institutionId,
    required this.clusters,
  });

  final CoinyApiClient apiClient;
  final String institutionId;
  final List<ClusterSummary> clusters;

  @override
  State<_InviteTeacherDialog> createState() => _InviteTeacherDialogState();
}

class _InviteTeacherDialogState extends State<_InviteTeacherDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final Set<String> _selectedClusters = <String>{};
  bool _canManageStudents = false;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Teacher name is required.');
      return;
    }
    if (_emailCtrl.text.trim().isEmpty && _phoneCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Enter an email address or phone number.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.apiClient.createInvitation(
        institutionId: widget.institutionId,
        invitedRole: 'teacher',
        targetName: _nameCtrl.text.trim(),
        targetEmail: _emailCtrl.text.trim(),
        targetPhone: _phoneCtrl.text.trim(),
        assignedClusterIds: _selectedClusters.toList(),
        canManageStudents: _canManageStudents,
      );
      if (!mounted) return;
      Navigator.of(context).pop('Teacher invitation sent.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Invite Teacher'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('invite_teacher_name_field'),
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Teacher Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('invite_teacher_email_field'),
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Registered Email (or provide phone below)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Registered Phone (+countrycode..., optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (widget.clusters.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                const Text('Assign Authorised Clusters:'),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    for (final c in widget.clusters)
                      FilterChip(
                        label: Text(c.name),
                        selected: _selectedClusters.contains(c.id),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedClusters.add(c.id);
                            } else {
                              _selectedClusters.remove(c.id);
                            }
                          });
                        },
                      ),
                  ],
                ),
              ],
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Allow managing student records in assigned clusters',
                ),
                value: _canManageStudents,
                onChanged: (v) =>
                    setState(() => _canManageStudents = v ?? false),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('invite_teacher_submit_button'),
          onPressed: _submitting ? null : _submit,
          child: const Text('Send Invitation'),
        ),
      ],
    );
  }
}

class _PairDeviceDialog extends StatefulWidget {
  const _PairDeviceDialog({
    required this.apiClient,
    required this.institutionId,
    required this.clusters,
    required this.students,
  });

  final CoinyApiClient apiClient;
  final String institutionId;
  final List<ClusterSummary> clusters;
  final List<BackendStudent> students;

  @override
  State<_PairDeviceDialog> createState() => _PairDeviceDialogState();
}

class _PairDeviceDialogState extends State<_PairDeviceDialog> {
  final TextEditingController _deviceNameCtrl = TextEditingController();
  late String _studentId;
  late String _clusterId;
  String _platform = 'android';
  bool _submitting = false;
  String? _error;
  DevicePairResult? _pairResult;

  @override
  void initState() {
    super.initState();
    _studentId = widget.students.first.id;
    _clusterId = widget.students.first.clusterIds.isNotEmpty
        ? widget.students.first.clusterIds.first
        : widget.clusters.first.id;
  }

  @override
  void dispose() {
    _deviceNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_deviceNameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Device name is required.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await widget.apiClient.pairStudentDevice(
        institutionId: widget.institutionId,
        clusterId: _clusterId,
        studentProfileId: _studentId,
        deviceName: _deviceNameCtrl.text.trim(),
        devicePlatform: _platform,
      );
      if (!mounted) return;
      setState(() {
        _pairResult = res;
        _submitting = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Pair Student Device'),
      content: SizedBox(
        width: 440,
        child: _pairResult != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Device paired successfully. Copy this one-time device credential into the student app secure storage — it will not be displayed again:',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SelectableText(
                    _pairResult!.deviceToken,
                    key: const Key('paired_device_token_text'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    key: const Key('pair_device_name_field'),
                    controller: _deviceNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Device Name (e.g. Classroom Tablet 1)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _platform,
                    decoration: const InputDecoration(
                      labelText: 'Platform',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'android', child: Text('Android')),
                      DropdownMenuItem(value: 'windows', child: Text('Windows')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _platform = v);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _studentId,
                    decoration: const InputDecoration(
                      labelText: 'Student Profile',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final s in widget.students)
                        DropdownMenuItem(
                          value: s.id,
                          child: Text(s.displayName),
                        ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      final s = widget.students.firstWhere((e) => e.id == v);
                      setState(() {
                        _studentId = v;
                        if (s.clusterIds.isNotEmpty) {
                          _clusterId = s.clusterIds.first;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _clusterId,
                    decoration: const InputDecoration(
                      labelText: 'Cluster',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final c in widget.clusters)
                        DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _clusterId = v);
                    },
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
      ),
      actions: [
        if (_pairResult != null)
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Done'),
          )
        else ...[
          TextButton(
            onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('pair_device_submit_button'),
            onPressed: _submitting ? null : _submit,
            child: const Text('Pair Device'),
          ),
        ],
      ],
    );
  }
}
