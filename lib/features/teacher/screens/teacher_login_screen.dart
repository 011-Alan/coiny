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

/// Dedicated Teacher Login page using Coiny's warm golden & cream identity.
class TeacherLoginScreen extends StatelessWidget {
  const TeacherLoginScreen({
    super.key,
    this.initialInvitationToken,
  });

  final String? initialInvitationToken;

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
          'Teacher Login. Sign in to access your students, assigned clusters, and learning progress.',
      appBar: AppBar(
        leading: Semantics(
          button: true,
          label: strings.backButtonLabel,
          hint: strings.backButtonHint,
          excludeSemantics: true,
          child: IconButton(
            key: const Key('teacher_login_back_button'),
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
          child: const Text('Teacher Login'),
        ),
      ),
      body: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                child: CoinyMascot(
                  key: Key('teacher_login_coiny_mascot'),
                  size: CoinyMascotSize.small,
                  showFrame: false,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Semantics(
                header: true,
                child: Text(
                  'Teacher Login',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Sign in to access your assigned students, clusters, and learning progress.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (auth.canAccessTeacherPortal) ...[
                FilledButton.icon(
                  key: const Key('teacher_continue_session_button'),
                  onPressed: () {
                    Navigator.of(context).pushReplacementNamed(
                      AppRoutes.teacherDashboard,
                    );
                  },
                  icon: const Icon(Icons.dashboard_rounded),
                  label: Text('Continue as ${auth.user!.fullName}'),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              PortalAuthForm(
                adminPortal: false,
                showInvitationFlow: true,
                initialInvitationToken: initialInvitationToken,
                onAuthenticated: (PortalRole role) {
                  Navigator.of(context).pushReplacementNamed(
                    AppRoutes.teacherDashboard,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
