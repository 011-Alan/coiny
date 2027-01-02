import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_models.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/layout/responsive_scaffold.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_spacing.dart';
import '../../dashboard/widgets/dashboard_shell.dart';

/// Restricted Platform Administrator interface, strictly separated from
/// Institution Administrator dashboards and children's routine learning data.
class PlatformAdminScreen extends StatefulWidget {
  const PlatformAdminScreen({super.key});

  @override
  State<PlatformAdminScreen> createState() => _PlatformAdminScreenState();
}

class _PlatformAdminScreenState extends State<PlatformAdminScreen> {
  List<InstitutionSummary> _institutions = const <InstitutionSummary>[];
  List<InstitutionRegistrationSummary> _registrations =
      const <InstitutionRegistrationSummary>[];
  Map<String, List<InstitutionInvitation>> _invitationsByInstitution =
      const <String, List<InstitutionInvitation>>{};
  bool _loading = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadInstitutions();
      }
    });
  }

  Future<void> _loadInstitutions() async {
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
    await _loadInstitutions();
  }

  Future<void> _approveRegistration(
    InstitutionRegistrationSummary reg,
  ) async {
    final auth = AuthScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await auth.apiClient.approvePlatformInstitutionRegistration(reg.id);
      if (!mounted) return;
      setState(
        () => _notice =
            'Approved "${reg.institutionName}" and sent an Institution Admin invitation to ${reg.adminEmail}.',
      );
      await _loadInstitutions();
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
      builder: (_) => _RejectRegistrationDialog(institutionName: reg.institutionName),
    );
    if (!mounted || reason == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await auth.apiClient.rejectPlatformInstitutionRegistration(
        registrationId: reg.id,
        reason: reason,
      );
      if (!mounted) return;
      setState(
        () => _notice = 'Rejected registration request for "${reg.institutionName}".',
      );
      await _loadInstitutions();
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
      await _loadInstitutions();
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
            ? '"${inst.name}" has been suspended.'
            : '"${inst.name}" has been reactivated.',
      );
      await _loadInstitutions();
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
    await _loadInstitutions();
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
            'Reissued invitation for ${inv.targetName} (${inst.name}). $statusNote',
      );
      await _loadInstitutions();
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
      await _loadInstitutions();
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
      'failed' => detail ?? 'Delivery failed — check SMTP/SMS configuration and resend.',
      'partial_failure' => detail ?? 'One delivery channel failed.',
      _ => '',
    };
  }

  String _formatStatus(String status) {
    return switch (status) {
      'verified' => 'Verified',
      'pending_verification' => 'Pending Verification',
      'suspended' => 'Suspended',
      _ => status,
    };
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    if (!auth.canAccessPlatformAdminPortal) {
      return UnauthorizedPortalView(
        title: 'Platform Administration',
        message:
            'Platform Administrator privileges are required to view this area.',
        onReturn: () => Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.welcome,
          (_) => false,
        ),
      );
    }

    final theme = Theme.of(context);

    return ResponsiveScaffold(
      maxContentWidth: AppConstants.wideContentMaxWidth,
      appBar: AppBar(
        title: const Text('Platform Administration'),
        actions: [
          IconButton(
            tooltip: 'Refresh institutions',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : _loadInstitutions,
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: OutlinedButton.icon(
              key: const Key('platform_admin_logout_button'),
              onPressed: () async {
                await auth.logout();
                if (!context.mounted) return;
                Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRoutes.welcome,
                  (_) => false,
                );
              },
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Logout'),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Signed in as ${auth.user!.fullName} (Platform Administrator)',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Platform Administration is strictly separated from Institution Administrator dashboards and does not expose routine access to children\'s learning data.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const PendingBackendBanner(
            title: 'Restricted Platform Operations Console',
            details:
                'Register institutions, verify them before onboarding, update institutional contact details, suspend/reactivate institutions, and invite each institution\'s primary administrator below.',
          ),
          const SizedBox(height: AppSpacing.md),
          if (_registrations.where((r) => r.isPending).isNotEmpty) ...[
            Text(
              'Pending Institution Registration Requests (${_registrations.where((r) => r.isPending).length})',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final reg in _registrations.where((r) => r.isPending))
              Card(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reg.institutionName,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Admin: ${reg.adminName} (${reg.adminEmail})  •  Contact: ${reg.contactEmail}'
                        '${reg.contactPhone != null ? '  •  ${reg.contactPhone}' : ''}',
                        style: theme.textTheme.bodySmall,
                      ),
                      if (reg.address != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Address: ${reg.address}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          FilledButton.icon(
                            key: Key('platform_approve_reg_${reg.id}'),
                            onPressed: _loading
                                ? null
                                : () => _approveRegistration(reg),
                            icon: const Icon(Icons.check_circle_outline, size: 18),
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
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.md),
          ],
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                'Registered Institutions (${_institutions.length})',
                style: theme.textTheme.titleLarge,
              ),
              FilledButton.icon(
                key: const Key('platform_create_institution_button'),
                onPressed: _loading ? null : () => _openInstitutionDialog(),
                icon: const Icon(Icons.add_business_outlined),
                label: const Text('Register Institution'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Card(
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.onErrorContainer),
                ),
              ),
            ),
          ],
          if (_notice != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Card(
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
          ],
          const SizedBox(height: AppSpacing.sm),
          if (!_loading && _institutions.isEmpty && _error == null)
            const DashboardEmptyState(
              icon: Icons.apartment_rounded,
              title: 'No Institutions Registered',
              message:
                  'Select "Register Institution" above to onboard the first school or centre.',
            )
          else
            for (final inst in _institutions)
              Card(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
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
                                  'Code: ${inst.code}  •  Status: ${_formatStatus(inst.status)}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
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
                                        : () =>
                                            _resendAdminInvitation(inst, inv),
                                    child: const Text('Resend'),
                                  ),
                                if (inv.canRevoke)
                                  TextButton(
                                    key: Key('platform_revoke_inv_${inv.id}'),
                                    onPressed: _loading
                                        ? null
                                        : () =>
                                            _revokeAdminInvitation(inst, inv),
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
          ' Warning: ${deliveryDetail ?? 'delivery failed — verify SMTP/SMS settings and use Resend.'}',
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
  const _RejectRegistrationDialog({required this.institutionName});

  final String institutionName;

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
      title: Text('Reject "${widget.institutionName}"'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
          child: const Text('Reject Request'),
        ),
      ],
    );
  }
}
