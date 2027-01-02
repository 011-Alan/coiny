import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/accessibility/accessibility_controller.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_models.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/layout/responsive_scaffold.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/coiny_mascot.dart';
import '../../auth/widgets/portal_auth_form.dart';

/// Dedicated Institution Administration Login page.
///
/// Routes verified Institution Administrators to [AppRoutes.adminDashboard]
/// and Platform Administrators separately to [AppRoutes.platformAdmin].
class AdminLoginScreen extends StatelessWidget {
  const AdminLoginScreen({
    super.key,
    this.initialInvitationToken,
    this.initialResetEmail,
  });

  final String? initialInvitationToken;
  final String? initialResetEmail;

  void _navigateForRole(BuildContext context, PortalRole role) {
    final targetRoute = switch (role) {
      PortalRole.institutionAdmin => AppRoutes.adminDashboard,
      PortalRole.platformAdmin => AppRoutes.platformAdmin,
      PortalRole.teacher => AppRoutes.teacherDashboard,
    };
    Navigator.of(context).pushReplacementNamed(targetRoute);
  }

  @override
  Widget build(BuildContext context) {
    final accessibility = AccessibilityScope.of(context);
    final strings = accessibility.strings;
    final auth = AuthScope.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ResponsiveScaffold(
      maxContentWidth: AppConstants.narrowContentMaxWidth,
      centerVertically: true,
      enableEscapeToPop: true,
      pageReadAloudText:
          'Institution Administration. Manage your institution, teachers, students and learning environment.',
      appBar: AppBar(
        leading: Semantics(
          button: true,
          label: strings.backButtonLabel,
          hint: strings.backButtonHint,
          excludeSemantics: true,
          child: IconButton(
            key: const Key('admin_login_back_button'),
            tooltip: strings.backButtonLabel,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              accessibility.playClickSound();
              Navigator.of(context).maybePop();
            },
          ),
        ),
        title: Semantics(
          header: true,
          child: const Text('Institution Administration'),
        ),
      ),
      body: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CoinyMascot(
                    key: Key('admin_login_coiny_mascot'),
                    size: CoinyMascotSize.small,
                    showFrame: false,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusPill,
                            ),
                          ),
                          child: Text(
                            'Authorised Administrators Only',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Semantics(
                          header: true,
                          child: Text(
                            'Institution Administration',
                            style: theme.textTheme.headlineSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Manage your institution, teachers, students and learning environment.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (auth.canAccessInstitutionAdminPortal ||
                  auth.canAccessPlatformAdminPortal) ...[
                FilledButton.icon(
                  key: const Key('admin_continue_session_button'),
                  onPressed: () {
                    _navigateForRole(
                      context,
                      auth.canAccessInstitutionAdminPortal
                          ? PortalRole.institutionAdmin
                          : PortalRole.platformAdmin,
                    );
                  },
                  icon: const Icon(Icons.admin_panel_settings_rounded),
                  label: Text('Continue as ${auth.user!.fullName}'),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              PortalAuthForm(
                adminPortal: true,
                showPhoneOtp: false,
                showInvitationFlow: true,
                initialInvitationToken: initialInvitationToken,
                initialResetEmail: initialResetEmail,
                onAuthenticated: (PortalRole role) =>
                    _navigateForRole(context, role),
              ),
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: Alignment.center,
                child: TextButton.icon(
                  key: const Key('request_institution_registration_button'),
                  onPressed: () async {
                    final message = await showDialog<String>(
                      context: context,
                      builder: (_) => _InstitutionRegistrationRequestDialog(
                        apiClient: auth.apiClient,
                      ),
                    );
                    if (context.mounted && message != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(message)),
                      );
                    }
                  },
                  icon: const Icon(Icons.apartment_outlined, size: 18),
                  label: const Text('New institution? Request onboarding'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InstitutionRegistrationRequestDialog extends StatefulWidget {
  const _InstitutionRegistrationRequestDialog({required this.apiClient});

  final CoinyApiClient apiClient;

  @override
  State<_InstitutionRegistrationRequestDialog> createState() =>
      _InstitutionRegistrationRequestDialogState();
}

class _InstitutionRegistrationRequestDialogState
    extends State<_InstitutionRegistrationRequestDialog> {
  final _instNameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _contactEmailCtrl = TextEditingController();
  final _contactPhoneCtrl = TextEditingController();
  final _adminNameCtrl = TextEditingController();
  final _adminEmailCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _instNameCtrl.dispose();
    _addressCtrl.dispose();
    _contactEmailCtrl.dispose();
    _contactPhoneCtrl.dispose();
    _adminNameCtrl.dispose();
    _adminEmailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_instNameCtrl.text.trim().length < 2 ||
        _contactEmailCtrl.text.trim().isEmpty ||
        _adminNameCtrl.text.trim().length < 2 ||
        _adminEmailCtrl.text.trim().isEmpty) {
      setState(
        () => _error =
            'Please fill in institution name, contact email, administrator name, and administrator email.',
      );
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.apiClient.submitInstitutionRegistration(
        institutionName: _instNameCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        contactEmail: _contactEmailCtrl.text.trim(),
        contactPhone: _contactPhoneCtrl.text.trim(),
        adminName: _adminNameCtrl.text.trim(),
        adminEmail: _adminEmailCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        'Registration request submitted for "${_instNameCtrl.text.trim()}". A Platform Administrator will review and email your invitation once approved.',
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
      title: const Text('Request Institution Onboarding'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Submit your institution details for Platform Administrator approval. Once approved, your administrator will receive an invitation email to activate their account.',
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const Key('reg_req_inst_name_field'),
                controller: _instNameCtrl,
                enabled: !_submitting,
                decoration: const InputDecoration(
                  labelText: 'Institution Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('reg_req_address_field'),
                controller: _addressCtrl,
                enabled: !_submitting,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Institution Address (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('reg_req_contact_email_field'),
                controller: _contactEmailCtrl,
                enabled: !_submitting,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Institution Contact Email',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('reg_req_contact_phone_field'),
                controller: _contactPhoneCtrl,
                enabled: !_submitting,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Contact Phone (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('reg_req_admin_name_field'),
                controller: _adminNameCtrl,
                enabled: !_submitting,
                decoration: const InputDecoration(
                  labelText: 'Primary Administrator Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('reg_req_admin_email_field'),
                controller: _adminEmailCtrl,
                enabled: !_submitting,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Primary Administrator Email',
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
          key: const Key('reg_req_submit_button'),
          onPressed: _submitting ? null : _submit,
          child: const Text('Submit Request'),
        ),
      ],
    );
  }
}
