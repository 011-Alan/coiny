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

/// Dedicated Platform Administration Login screen served at `/platform/admin`
/// when unauthenticated or lacking Platform Administrator privileges.
///
/// Strictly enforces [PortalLoginScope.platformAdmin]: Institution Admins and
/// Teachers are rejected with a clear message and never granted Platform Admin
/// access.
class PlatformAdminLoginScreen extends StatelessWidget {
  const PlatformAdminLoginScreen({super.key});

  void _openDashboard(BuildContext context) {
    Navigator.of(context).pushReplacementNamed(AppRoutes.platformAdmin);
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
          'Platform Administration. Access is restricted to authorised Coiny Platform Administrators.',
      appBar: AppBar(
        leading: Semantics(
          button: true,
          label: strings.backButtonLabel,
          hint: strings.backButtonHint,
          excludeSemantics: true,
          child: IconButton(
            key: const Key('platform_login_back_button'),
            tooltip: strings.backButtonLabel,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              accessibility.playClickSound();
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).maybePop();
              } else {
                Navigator.of(context).pushReplacementNamed(AppRoutes.welcome);
              }
            },
          ),
        ),
        title: Semantics(
          header: true,
          child: const Text('Platform Administration'),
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
                    key: Key('platform_login_coiny_mascot'),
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
                            color: colorScheme.tertiaryContainer,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusPill,
                            ),
                          ),
                          child: Text(
                            'Restricted • Platform Admins Only',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onTertiaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Semantics(
                          header: true,
                          child: Text(
                            'Platform Administration',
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
                'Access is restricted to authorised Coiny Platform Administrators for institution onboarding, verification, and platform governance.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (auth.canAccessPlatformAdminPortal) ...[
                FilledButton.icon(
                  key: const Key('platform_continue_session_button'),
                  onPressed: () => _openDashboard(context),
                  icon: const Icon(Icons.shield_outlined),
                  label: Text('Continue as ${auth.user!.fullName}'),
                ),
                const SizedBox(height: AppSpacing.md),
              ] else if (auth.isAuthenticated) ...[
                Container(
                  key: const Key('platform_wrong_role_banner'),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: colorScheme.error),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Access Restricted',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onErrorContainer,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Signed in as ${auth.user!.fullName}, which does not have Platform Administrator permissions. Sign in below with an authorised Platform Administrator account.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onErrorContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              PortalAuthForm(
                adminPortal: true,
                loginScope: PortalLoginScope.platformAdmin,
                showPhoneOtp: false,
                showInvitationFlow: false,
                onAuthenticated: (_) => _openDashboard(context),
              ),
              const SizedBox(height: AppSpacing.md),
              const Divider(),
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: Alignment.center,
                child: TextButton.icon(
                  key: const Key('platform_goto_institution_login_button'),
                  onPressed: () {
                    Navigator.of(context).pushReplacementNamed(
                      AppRoutes.adminLogin,
                    );
                  },
                  icon: const Icon(Icons.apartment_outlined, size: 18),
                  label: const Text('Looking for Institution Administration?'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
