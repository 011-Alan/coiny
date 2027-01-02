import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../dashboard/widgets/dashboard_shell.dart';
import 'platform_admin_login_screen.dart';

/// Restricted Platform Administrator Dashboard built on Coiny's shared
/// responsive [DashboardShell].
///
/// Strictly separated from Institution Administrator dashboards and routine
/// access to children's learning data.
class PlatformAdminScreen extends StatefulWidget {
  const PlatformAdminScreen({super.key});

  @override
  State<PlatformAdminScreen> createState() => _PlatformAdminScreenState();
}

class _PlatformAdminScreenState extends State<PlatformAdminScreen> {
  static const List<DashboardNavItem> _navItems = <DashboardNavItem>[
    DashboardNavItem(
      keyName: 'platform_overview',
      label: 'Overview',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
    ),
    DashboardNavItem(
      keyName: 'platform_requests',
      label: 'Institution Requests',
      icon: Icons.inbox_outlined,
      selectedIcon: Icons.inbox_rounded,
    ),
    DashboardNavItem(
      keyName: 'platform_institutions',
      label: 'Approved Institutions',
      icon: Icons.apartment_outlined,
      selectedIcon: Icons.apartment_rounded,
    ),
    DashboardNavItem(
      keyName: 'platform_administration',
      label: 'Administration',
      icon: Icons.admin_panel_settings_outlined,
      selectedIcon: Icons.admin_panel_settings_rounded,
    ),
  ];

  int _selectedIndex = 0;
  List<InstitutionSummary> _institutions = const <InstitutionSummary>[];
  List<InstitutionRegistrationSummary> _registrations =
      const <InstitutionRegistrationSummary>[];
  Map<String, List<InstitutionInvitation>> _invitationsByInstitution =
      const <String, List<InstitutionInvitation>>{};

  final TextEditingController _requestSearchCtrl = TextEditingController();
  final TextEditingController _institutionSearchCtrl = TextEditingController();
  String _requestStatusFilter = 'all';

  bool _loading = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadPlatformData();
      }
    });
  }

  @override
  void dispose() {
    _requestSearchCtrl.dispose();
    _institutionSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPlatformData() async {
    final auth = AuthScope.of(context);
    if (!auth.canAccessPlatformAdminPortal) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await auth.apiClient.listPlatformInstitutions();
      List<InstitutionRegistrationSummary> regs =
          const <InstitutionRegistrationSummary>[];
      try {
        regs = await auth.apiClient.listPlatformInstitutionRegistrations();
      } on ApiException {
        regs = const <InstitutionRegistrationSummary>[];
      }
      final invMap = <String, List<InstitutionInvitation>>{};
      for (final inst in list) {
        try {
          invMap[inst.id] = await auth.apiClient
              .listPlatformInstitutionInvitations(inst.id);
        } on ApiException {
          invMap[inst.id] = const <InstitutionInvitation>[];
        }
      }
      if (!mounted) return;
      setState(() {
        _institutions = list;
        _registrations = regs;
        _invitationsByInstitution = invMap;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleLogout() async {
    final auth = AuthScope.of(context);
    await auth.logout();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.welcome,
      (_) => false,
    );
  }

  Future<void> _openInstitutionDialog({InstitutionSummary? existing}) async {
    final auth = AuthScope.of(context);
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _PlatformInstitutionFormDialog(
        apiClient: auth.apiClient,
        existing: existing,
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _notice = result;
      _error = null;
    });
    await _loadPlatformData();
  }

  Future<void> _openRequestDetails(InstitutionRegistrationSummary reg) async {
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(reg.institutionName),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _DetailRow(label: 'Status', value: _formatRequestStatus(reg.status)),
                _DetailRow(label: 'Contact Email', value: reg.contactEmail),
                if (reg.contactPhone != null && reg.contactPhone!.isNotEmpty)
                  _DetailRow(label: 'Contact Phone', value: reg.contactPhone!),
                if (reg.address != null && reg.address!.isNotEmpty)
                  _DetailRow(label: 'Address', value: reg.address!),
                _DetailRow(label: 'Proposed Administrator', value: reg.adminName),
                _DetailRow(label: 'Administrator Email', value: reg.adminEmail),
                _DetailRow(
                  label: 'Submitted',
                  value: _formatDateTime(reg.createdAt),
                ),
                if (reg.reviewedAt != null)
                  _DetailRow(
                    label: 'Reviewed',
                    value: _formatDateTime(reg.reviewedAt!),
                  ),
                if (reg.rejectionReason != null &&
                    reg.rejectionReason!.isNotEmpty)
                  _DetailRow(
                    label: 'Rejection Reason',
                    value: reg.rejectionReason!,
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
          if (reg.isPending) ...[
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop('reject'),
              child: const Text('Reject'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('approve'),
              child: const Text('Approve & Invite Admin'),
            ),
          ],
        ],
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'approve') {
      await _approveRegistration(reg);
    } else if (action == 'reject') {
      await _rejectRegistration(reg);
    }
  }

  Future<void> _approveRegistration(
    InstitutionRegistrationSummary reg,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Approve "${reg.institutionName}"?'),
        content: SizedBox(
          width: 440,
          child: Text(
            'Approving this request will activate "${reg.institutionName}" and send a single-use Institution Administrator invitation to ${reg.adminName} (${reg.adminEmail}).\n\nThey must complete account activation before accessing Institution Administration.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('platform_confirm_approve_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirm Approval'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    final auth = AuthScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final updated =
          await auth.apiClient.approvePlatformInstitutionRegistration(reg.id);
      if (!mounted) return;
      final statusNote = _formatDeliveryStatus(
        updated.deliveryStatus,
        updated.deliveryDetail,
      );
      setState(
        () => _notice =
            'Approved "${reg.institutionName}" and created an Institution Admin invitation for ${reg.adminEmail}. $statusNote'
                .trim(),
      );
      await _loadPlatformData();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _rejectRegistration(
    InstitutionRegistrationSummary reg,
  ) async {
    final auth = AuthScope.of(context);
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _RejectRegistrationDialog(
        institutionName: reg.institutionName,
        adminEmail: reg.adminEmail,
      ),
    );
    if (!mounted || reason == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final updated =
          await auth.apiClient.rejectPlatformInstitutionRegistration(
            registrationId: reg.id,
            reason: reason,
          );
      if (!mounted) return;
      final statusNote = _formatDeliveryStatus(
        updated.deliveryStatus,
        updated.deliveryDetail,
      );
      setState(
        () => _notice =
            'Rejected registration request for "${reg.institutionName}". $statusNote'
                .trim(),
      );
      await _loadPlatformData();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyInstitution(InstitutionSummary inst) async {
    final auth = AuthScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await auth.apiClient.verifyPlatformInstitution(inst.id);
      if (!mounted) return;
      setState(
        () => _notice =
            '"${inst.name}" has been verified. You can now invite its Institution Administrator.',
      );
      await _loadPlatformData();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setInstitutionStatus(
    InstitutionSummary inst,
    String nextStatus,
  ) async {
    if (nextStatus == 'suspended') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Suspend "${inst.name}"?'),
          content: const SizedBox(
            width: 420,
            child: Text(
              'Suspending this institution temporarily pauses its administrative access. All institution, cluster, teacher, and student records are safely preserved and can be reactivated later.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('platform_confirm_suspend_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Suspend Institution'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }

    final auth = AuthScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await auth.apiClient.updatePlatformInstitutionStatus(
        institutionId: inst.id,
        status: nextStatus,
      );
      if (!mounted) return;
      setState(
        () => _notice = nextStatus == 'suspended'
            ? '"${inst.name}" has been suspended. All institution data remains preserved.'
            : '"${inst.name}" has been reactivated.',
      );
      await _loadPlatformData();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openInviteAdminDialog(InstitutionSummary inst) async {
    final auth = AuthScope.of(context);
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _InviteInstitutionAdminDialog(
        apiClient: auth.apiClient,
        institution: inst,
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _notice = result;
      _error = null;
    });
    await _loadPlatformData();
  }

  Future<void> _resendAdminInvitation(
    InstitutionSummary inst,
    InstitutionInvitation inv,
  ) async {
    final auth = AuthScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final updated = await auth.apiClient.resendPlatformInstitutionInvitation(
        institutionId: inst.id,
        invitationId: inv.id,
      );
      if (!mounted) return;
      final statusNote = _formatDeliveryStatus(
        updated.deliveryStatus,
        updated.deliveryDetail,
      );
      setState(
        () => _notice =
            'Reissued invitation for ${inv.targetName} (${inst.name}). $statusNote'
                .trim(),
      );
      await _loadPlatformData();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _revokeAdminInvitation(
    InstitutionSummary inst,
    InstitutionInvitation inv,
  ) async {
    final auth = AuthScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await auth.apiClient.revokePlatformInstitutionInvitation(
        institutionId: inst.id,
        invitationId: inv.id,
      );
      if (!mounted) return;
      setState(
        () => _notice =
            'Revoked invitation for ${inv.targetName} (${inst.name}).',
      );
      await _loadPlatformData();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _formatDeliveryStatus(String? status, String? detail) {
    return switch (status) {
      'sent' => 'Email delivered.',
      'queued' => 'Message queued with provider.',
      'mock_logged' => 'Saved in local dev_outbox.log (development mock mode).',
      'failed' =>
        detail ?? 'Email delivery failed — check email provider configuration.',
      'partial_failure' => detail ?? 'One delivery channel failed.',
      _ => '',
    };
  }

  String _formatInstitutionStatus(String status) {
    return switch (status) {
      'verified' => 'Approved / Active',
      'pending_verification' => 'Pending Verification',
      'suspended' => 'Suspended',
      _ => status,
    };
  }

  String _formatRequestStatus(String status) {
    return switch (status) {
      'pending' => 'Pending Review',
      'approved' => 'Approved',
      'rejected' => 'Rejected',
      _ => status,
    };
  }

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  Widget _buildFeedbackBanners(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[
          Card(
            key: const Key('platform_error_banner'),
            color: theme.colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (_notice != null) ...[
          Card(
            key: const Key('platform_notice_banner'),
            color: theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                _notice!,
                style: TextStyle(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }

  Widget _buildOverviewTab(ThemeData theme) {
    final totalInstitutions = _institutions.length;
    final pendingRequests = _registrations.where((r) => r.isPending).length;
    final approvedInstitutions =
        _institutions.where((i) => i.isVerified).length;
    final rejectedRequests =
        _registrations.where((r) => r.status == 'rejected').length;
    final suspendedInstitutions =
        _institutions.where((i) => i.isSuspended).length;

    final recentRequests = _registrations.take(5).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Platform Overview', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Review institution onboarding requests, approve or suspend institutions, and oversee administrator invitations. Children\'s routine learning data remains isolated inside each institution.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _buildFeedbackBanners(theme),
        DashboardMetricGrid(
          children: [
            DashboardMetricCard(
              key: const Key('platform_kpi_total'),
              label: 'Registered Institutions',
              value: '$totalInstitutions',
              icon: Icons.apartment_rounded,
              swatch: AppColors.periwinkleSwatch,
              caption: 'Total on Coiny platform',
            ),
            DashboardMetricCard(
              key: const Key('platform_kpi_pending'),
              label: 'Pending Requests',
              value: '$pendingRequests',
              icon: Icons.mark_email_unread_outlined,
              swatch: AppColors.peachSwatch,
              caption: 'Awaiting review',
            ),
            DashboardMetricCard(
              key: const Key('platform_kpi_approved'),
              label: 'Approved Institutions',
              value: '$approvedInstitutions',
              icon: Icons.verified_outlined,
              swatch: AppColors.mintSwatch,
              caption: 'Active & verified',
            ),
            DashboardMetricCard(
              key: const Key('platform_kpi_rejected'),
              label: 'Rejected Requests',
              value: '$rejectedRequests',
              icon: Icons.cancel_outlined,
              swatch: AppColors.coralSwatch,
              caption: 'Declined applications',
            ),
            DashboardMetricCard(
              key: const Key('platform_kpi_suspended'),
              label: 'Suspended Institutions',
              value: '$suspendedInstitutions',
              icon: Icons.pause_circle_outline_rounded,
              swatch: AppColors.peachSwatch,
              caption: 'Paused without deleting data',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            Text(
              'Recent Registration Requests',
              style: theme.textTheme.titleLarge,
            ),
            TextButton.icon(
              key: const Key('platform_overview_view_all_requests'),
              onPressed: () => setState(() => _selectedIndex = 1),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: const Text('Review All Requests'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (recentRequests.isEmpty)
          const DashboardEmptyState(
            icon: Icons.inbox_outlined,
            title: 'No Registration Requests Yet',
            message:
                'When a school or centre submits an onboarding request, it will appear here for review.',
          )
        else
          for (final reg in recentRequests)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ListTile(
                title: Text(reg.institutionName),
                subtitle: Text(
                  'Admin: ${reg.adminName} (${reg.adminEmail})  •  ${_formatDateTime(reg.createdAt)}',
                ),
                trailing: Chip(label: Text(_formatRequestStatus(reg.status))),
                onTap: () => _openRequestDetails(reg),
              ),
            ),
      ],
    );
  }

  Widget _buildRequestsTab(ThemeData theme) {
    final query = _requestSearchCtrl.text.trim().toLowerCase();
    final filtered = _registrations.where((reg) {
      if (_requestStatusFilter != 'all' && reg.status != _requestStatusFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      return reg.institutionName.toLowerCase().contains(query) ||
          reg.contactEmail.toLowerCase().contains(query) ||
          reg.adminName.toLowerCase().contains(query) ||
          reg.adminEmail.toLowerCase().contains(query);
    }).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Institution Requests', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Review submitted institution details before approving onboarding and issuing an Institution Administrator invitation.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _buildFeedbackBanners(theme),
        TextField(
          key: const Key('platform_requests_search_field'),
          controller: _requestSearchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Search requests by institution, contact, or admin email',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _requestSearchCtrl.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.clear_rounded),
                    onPressed: () {
                      _requestSearchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final filter in const <(String, String)>[
              ('all', 'All'),
              ('pending', 'Pending'),
              ('approved', 'Approved'),
              ('rejected', 'Rejected'),
            ])
              ChoiceChip(
                key: Key('platform_filter_${filter.$1}'),
                label: Text(filter.$2),
                selected: _requestStatusFilter == filter.$1,
                onSelected: (_) =>
                    setState(() => _requestStatusFilter = filter.$1),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (!_loading && filtered.isEmpty)
          DashboardEmptyState(
            icon: Icons.inbox_outlined,
            title: 'No Matching Registration Requests',
            message: _requestStatusFilter == 'all' && query.isEmpty
                ? 'No institution onboarding requests have been submitted yet.'
                : 'Try clearing the search query or switching the status filter.',
          )
        else
          for (final reg in filtered)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                reg.institutionName,
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Contact: ${reg.contactEmail}'
                                '${reg.contactPhone != null && reg.contactPhone!.isNotEmpty ? '  •  ${reg.contactPhone}' : ''}',
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Proposed Admin: ${reg.adminName} (${reg.adminEmail})',
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Submitted: ${_formatDateTime(reg.createdAt)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Chip(label: Text(_formatRequestStatus(reg.status))),
                      ],
                    ),
                    if (reg.rejectionReason != null &&
                        reg.rejectionReason!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Rejection Reason: ${reg.rejectionReason}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        OutlinedButton.icon(
                          key: Key('platform_view_reg_${reg.id}'),
                          onPressed: () => _openRequestDetails(reg),
                          icon: const Icon(Icons.visibility_outlined, size: 18),
                          label: const Text('View Details'),
                        ),
                        if (reg.isPending) ...[
                          FilledButton.icon(
                            key: Key('platform_approve_reg_${reg.id}'),
                            onPressed: _loading
                                ? null
                                : () => _approveRegistration(reg),
                            icon: const Icon(
                              Icons.check_circle_outline,
                              size: 18,
                            ),
                            label: const Text('Approve & Invite Admin'),
                          ),
                          OutlinedButton.icon(
                            key: Key('platform_reject_reg_${reg.id}'),
                            onPressed: _loading
                                ? null
                                : () => _rejectRegistration(reg),
                            icon: const Icon(Icons.cancel_outlined, size: 18),
                            label: const Text('Reject'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildInstitutionsTab(ThemeData theme) {
    final query = _institutionSearchCtrl.text.trim().toLowerCase();
    final filtered = _institutions.where((inst) {
      if (query.isEmpty) return true;
      return inst.name.toLowerCase().contains(query) ||
          inst.code.toLowerCase().contains(query) ||
          (inst.contactEmail ?? '').toLowerCase().contains(query);
    }).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            Text(
              'Approved & Registered Institutions (${_institutions.length})',
              style: theme.textTheme.headlineSmall,
            ),
            FilledButton.icon(
              key: const Key('platform_create_institution_button'),
              onPressed: _loading ? null : () => _openInstitutionDialog(),
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Register Institution'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _buildFeedbackBanners(theme),
        TextField(
          key: const Key('platform_insts_search_field'),
          controller: _institutionSearchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Search institutions by name, code, or contact email',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _institutionSearchCtrl.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.clear_rounded),
                    onPressed: () {
                      _institutionSearchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (!_loading && filtered.isEmpty && _error == null)
          const DashboardEmptyState(
            icon: Icons.apartment_rounded,
            title: 'No Institutions Found',
            message:
                'Approve an onboarding request or select "Register Institution" above to onboard a school or centre.',
          )
        else
          for (final inst in filtered)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.apartment_rounded),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                inst.name,
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                'Code: ${inst.code}  •  Status: ${_formatInstitutionStatus(inst.status)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Chip(label: Text(_formatInstitutionStatus(inst.status))),
                      ],
                    ),
                    if (inst.contactEmail != null ||
                        inst.contactPhone != null ||
                        inst.address != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        [
                          if (inst.contactEmail != null)
                            'Email: ${inst.contactEmail}',
                          if (inst.contactPhone != null)
                            'Phone: ${inst.contactPhone}',
                          if (inst.address != null) 'Address: ${inst.address}',
                        ].join('  •  '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Institution Administrators',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    if (inst.admins.isEmpty)
                      Text(
                        'No activated Institution Administrator yet.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      )
                    else
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final admin in inst.admins)
                            Chip(
                              avatar: const Icon(
                                Icons.person_outline_rounded,
                                size: 16,
                              ),
                              label: Text(
                                '${admin.fullName}${admin.email != null ? ' (${admin.email})' : ''}',
                              ),
                            ),
                        ],
                      ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        OutlinedButton.icon(
                          key: Key('platform_edit_inst_${inst.id}'),
                          onPressed: _loading
                              ? null
                              : () => _openInstitutionDialog(existing: inst),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Edit Details'),
                        ),
                        if (inst.isPendingVerification)
                          FilledButton.icon(
                            key: Key('platform_verify_inst_${inst.id}'),
                            onPressed: _loading
                                ? null
                                : () => _verifyInstitution(inst),
                            icon: const Icon(
                              Icons.verified_outlined,
                              size: 18,
                            ),
                            label: const Text('Verify Institution'),
                          ),
                        if (inst.isVerified) ...[
                          FilledButton.tonalIcon(
                            key: Key('platform_invite_admin_${inst.id}'),
                            onPressed: _loading
                                ? null
                                : () => _openInviteAdminDialog(inst),
                            icon: const Icon(
                              Icons.person_add_outlined,
                              size: 18,
                            ),
                            label: const Text('Invite Institution Admin'),
                          ),
                          OutlinedButton(
                            key: Key('platform_suspend_inst_${inst.id}'),
                            onPressed: _loading
                                ? null
                                : () => _setInstitutionStatus(
                                    inst,
                                    'suspended',
                                  ),
                            child: const Text('Suspend'),
                          ),
                        ],
                        if (inst.isSuspended)
                          FilledButton.tonal(
                            key: Key('platform_reactivate_inst_${inst.id}'),
                            onPressed: _loading
                                ? null
                                : () => _setInstitutionStatus(
                                    inst,
                                    'verified',
                                  ),
                            child: const Text('Reactivate'),
                          ),
                      ],
                    ),
                    if ((_invitationsByInstitution[inst.id] ?? const [])
                        .isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      const Divider(),
                      Text(
                        'Institution Admin Invitations',
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      for (final inv
                          in _invitationsByInstitution[inst.id] ?? const [])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              Text(
                                '${inv.targetName} (${inv.targetEmail ?? inv.targetPhone ?? 'no contact'}) • ${inv.status}',
                                style: theme.textTheme.bodySmall,
                              ),
                              if (inv.canResend)
                                TextButton(
                                  key: Key('platform_resend_inv_${inv.id}'),
                                  onPressed: _loading
                                      ? null
                                      : () => _resendAdminInvitation(inst, inv),
                                  child: const Text('Resend'),
                                ),
                              if (inv.canRevoke)
                                TextButton(
                                  key: Key('platform_revoke_inv_${inv.id}'),
                                  onPressed: _loading
                                      ? null
                                      : () => _revokeAdminInvitation(inst, inv),
                                  child: const Text('Revoke'),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    if (!auth.canAccessPlatformAdminPortal) {
      return const PlatformAdminLoginScreen();
    }

    final theme = Theme.of(context);

    final Widget body = switch (_selectedIndex) {
      0 => _buildOverviewTab(theme),
      1 => _buildRequestsTab(theme),
      2 => _buildInstitutionsTab(theme),
      _ => AccountSettingsSection(onLoggedOut: _handleLogout),
    };

    return DashboardShell(
      portalTitle: 'Platform Administration',
      userName: auth.user!.fullName,
      institutionName: 'Coiny Platform',
      subtitle: 'Platform Administrator',
      items: _navItems,
      selectedIndex: _selectedIndex,
      onSelectIndex: (index) => setState(() => _selectedIndex = index),
      onRefresh: _loadPlatformData,
      onOpenAccountSettings: () => setState(() => _selectedIndex = 3),
      onLogout: _handleLogout,
      isLoading: _loading,
      body: body,
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: RichText(
        text: TextSpan(
          style: theme.textTheme.bodyMedium,
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}

class _PlatformInstitutionFormDialog extends StatefulWidget {
  const _PlatformInstitutionFormDialog({
    required this.apiClient,
    this.existing,
  });

  final CoinyApiClient apiClient;
  final InstitutionSummary? existing;

  @override
  State<_PlatformInstitutionFormDialog> createState() =>
      _PlatformInstitutionFormDialogState();
}

class _PlatformInstitutionFormDialogState
    extends State<_PlatformInstitutionFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  bool _submitting = false;
  String? _error;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _codeCtrl = TextEditingController(text: widget.existing?.code ?? '');
    _emailCtrl = TextEditingController(
      text: widget.existing?.contactEmail ?? '',
    );
    _phoneCtrl = TextEditingController(
      text: widget.existing?.contactPhone ?? '',
    );
    _addressCtrl = TextEditingController(text: widget.existing?.address ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final code = _codeCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Institution name must be at least 2 characters.');
      return;
    }
    if (!_isEdit && code.length < 2) {
      setState(
        () => _error =
            'Institution code is required (letters, numbers, hyphens or underscores).',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      if (_isEdit) {
        await widget.apiClient.updatePlatformInstitution(
          institutionId: widget.existing!.id,
          name: name,
          contactEmail: _emailCtrl.text.trim(),
          contactPhone: _phoneCtrl.text.trim(),
          address: _addressCtrl.text.trim(),
        );
        if (!mounted) return;
        Navigator.of(context).pop('Updated "$name".');
      } else {
        await widget.apiClient.createPlatformInstitution(
          name: name,
          code: code,
          contactEmail: _emailCtrl.text.trim(),
          contactPhone: _phoneCtrl.text.trim(),
          address: _addressCtrl.text.trim(),
        );
        if (!mounted) return;
        Navigator.of(context).pop(
          'Registered "$name" (pending verification). Verify it before inviting an Institution Administrator.',
        );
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
      title: Text(_isEdit ? 'Edit Institution Details' : 'Register Institution'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('platform_inst_name_field'),
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Institution Name',
                  border: OutlineInputBorder(),
                ),
              ),
              if (!_isEdit) ...[
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  key: const Key('platform_inst_code_field'),
                  controller: _codeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Unique Institution Code (e.g. vidya-sagar)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('platform_inst_email_field'),
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Institution Contact Email (optional)',
                  helperText:
                      'Official office contact; separate from an administrator\'s personal login email.',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('platform_inst_phone_field'),
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Contact Phone (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('platform_inst_address_field'),
                controller: _addressCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Address (optional)',
                  border: OutlineInputBorder(),
                ),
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
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('platform_inst_submit_button'),
          onPressed: _submitting ? null : _submit,
          child: Text(_isEdit ? 'Save Changes' : 'Register'),
        ),
      ],
    );
  }
}

class _InviteInstitutionAdminDialog extends StatefulWidget {
  const _InviteInstitutionAdminDialog({
    required this.apiClient,
    required this.institution,
  });

  final CoinyApiClient apiClient;
  final InstitutionSummary institution;

  @override
  State<_InviteInstitutionAdminDialog> createState() =>
      _InviteInstitutionAdminDialogState();
}

class _InviteInstitutionAdminDialogState
    extends State<_InviteInstitutionAdminDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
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
      setState(() => _error = 'Administrator name is required.');
      return;
    }
    if (_emailCtrl.text.trim().isEmpty && _phoneCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Enter a login email address or phone number.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final created = await widget.apiClient.createInvitation(
        institutionId: widget.institution.id,
        invitedRole: 'institution_admin',
        targetName: _nameCtrl.text.trim(),
        targetEmail: _emailCtrl.text.trim(),
        targetPhone: _phoneCtrl.text.trim(),
      );
      if (!mounted) return;
      final deliveryStatus = created['delivery_status'] as String?;
      final deliveryDetail = created['delivery_detail'] as String?;
      final suffix = switch (deliveryStatus) {
        'sent' => ' Email sent.',
        'queued' => ' Message queued.',
        'mock_logged' => ' (Dev mock mode: check backend/dev_outbox.log.)',
        'failed' =>
          ' Warning: ${deliveryDetail ?? 'delivery failed — verify email configuration and use Resend.'}',
        _ => '',
      };
      Navigator.of(context).pop(
        'Invitation sent to ${_nameCtrl.text.trim()} for ${widget.institution.name}.$suffix',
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
      title: Text('Invite Admin for ${widget.institution.name}'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('platform_invite_admin_name_field'),
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Administrator Full Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('platform_invite_admin_email_field'),
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Administrator Login Email (or phone below)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('platform_invite_admin_phone_field'),
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Administrator Phone (+countrycode..., optional)',
                  border: OutlineInputBorder(),
                ),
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
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('platform_invite_admin_submit_button'),
          onPressed: _submitting ? null : _submit,
          child: const Text('Send Invitation'),
        ),
      ],
    );
  }
}

class _RejectRegistrationDialog extends StatefulWidget {
  const _RejectRegistrationDialog({
    required this.institutionName,
    required this.adminEmail,
  });

  final String institutionName;
  final String adminEmail;

  @override
  State<_RejectRegistrationDialog> createState() =>
      _RejectRegistrationDialogState();
}

class _RejectRegistrationDialogState extends State<_RejectRegistrationDialog> {
  final _reasonCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Reject "${widget.institutionName}"?'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Provide a clear rejection reason. An email notification will be sent to ${widget.adminEmail}, and the applicant will not receive Institution Administration access.',
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('platform_reject_reason_field'),
              controller: _reasonCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Rejection Reason',
                border: OutlineInputBorder(),
              ),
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('platform_reject_confirm_button'),
          onPressed: () {
            if (_reasonCtrl.text.trim().length < 3) {
              setState(
                () => _error = 'Please enter a brief rejection reason.',
              );
              return;
            }
            Navigator.of(context).pop(_reasonCtrl.text.trim());
          },
          child: const Text('Confirm Rejection'),
        ),
      ],
    );
  }
}
