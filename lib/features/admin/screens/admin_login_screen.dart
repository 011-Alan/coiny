import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/accessibility/accessibility_controller.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_models.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/layout/responsive_scaffold.dart';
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
  });

  final String? initialInvitationToken;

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
                showInvitationFlow: true,
                initialInvitationToken: initialInvitationToken,
                onAuthenticated: (PortalRole role) =>
                    _navigateForRole(context, role),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
