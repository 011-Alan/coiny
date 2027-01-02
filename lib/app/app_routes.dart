import 'package:material_ui/material_ui.dart';

import '../core/accessibility/accessibility_controller.dart';
import '../core/auth/auth_controller.dart';
import '../core/theme/app_colors.dart';
import '../core/widgets/feature_placeholder_screen.dart';
import '../features/admin/screens/admin_dashboard_screen.dart';
import '../features/admin/screens/admin_login_screen.dart';
import '../features/admin/screens/platform_admin_login_screen.dart';
import '../features/admin/screens/platform_admin_screen.dart';
import '../features/settings/accessibility_settings_screen.dart';
import '../features/student/models/learning_grade.dart';
import '../features/student/screens/learning_grade_selection_screen.dart';
import '../features/student/screens/student_home_screen.dart';
import '../features/student/screens/student_profile_selection_screen.dart';
import '../features/student/state/student_session_controller.dart';
import '../features/teacher/screens/teacher_dashboard_screen.dart';
import '../features/teacher/screens/teacher_login_screen.dart';
import '../features/welcome/welcome_screen.dart';

/// Built-in route table and reduced-motion-aware route generator for Coiny.
class AppRoutes {
  const AppRoutes._();

  static const String welcome = '/';
  static const String student = '/student';
  static const String studentHome = '/student/home';
  static const String addAccount = '/student/add-account';
  static const String learningGrades = '/student/learning';
  static const String gradeDetail = '/student/learning/grade';
  static const String studentPractice = '/student/practice';
  static const String studentMarket = '/student/market';
  static const String studentWallet = '/student/wallet';
  static const String teacher = '/teacher';
  static const String teacherLogin = '/teacher';
  static const String teacherDashboard = '/teacher/dashboard';
  static const String adminLogin = '/admin/login';
  static const String adminDashboard = '/admin/dashboard';
  static const String platformAdmin = '/platform/admin';
  static const String acceptInvitation = '/invitations/accept';
  static const String resetPassword = '/reset-password';
  static const String accessibility = '/accessibility';

  static Route<dynamic> onGenerateRoute(
    RouteSettings routeSettings,
    AccessibilityController accessibilityController, {
    AuthController? authController,
  }) {
    final parsedUri = Uri.tryParse(routeSettings.name ?? '');
    final routePath = parsedUri?.path ?? routeSettings.name;
    final inviteToken = parsedUri?.queryParameters['token'];
    final resetEmail = parsedUri?.queryParameters['email'];

    final Widget page = switch (routePath) {
      student => const StudentProfileSelectionScreen(),
      studentHome => const StudentHomeScreen(),
      addAccount => const _AddAccountPlaceholderRoute(),
      learningGrades => const LearningGradeSelectionScreen(),
      gradeDetail => _GradePlaceholderRoute(
        grade: routeSettings.arguments is LearningGrade
            ? routeSettings.arguments! as LearningGrade
            : LearningGrade.kindergarten,
      ),
      studentPractice => const _PracticePlaceholderRoute(),
      studentMarket => const _MyMarketPlaceholderRoute(),
      studentWallet => const _VirtualWalletPlaceholderRoute(),
      acceptInvitation => AdminLoginScreen(initialInvitationToken: inviteToken),
      resetPassword => AdminLoginScreen(initialResetEmail: resetEmail),
      teacher => TeacherLoginScreen(initialInvitationToken: inviteToken),
      teacherDashboard =>
        (authController == null || authController.canAccessTeacherPortal)
            ? const TeacherDashboardScreen()
            : const TeacherLoginScreen(),
      adminLogin => AdminLoginScreen(
        initialInvitationToken: inviteToken,
        initialResetEmail: resetEmail,
      ),
      adminDashboard =>
        (authController == null ||
                authController.canAccessInstitutionAdminPortal)
            ? const AdminDashboardScreen()
            : const AdminLoginScreen(),
      platformAdmin =>
        (authController == null || authController.canAccessPlatformAdminPortal)
            ? const PlatformAdminScreen()
            : const PlatformAdminLoginScreen(),
      accessibility => const AccessibilitySettingsScreen(),
      welcome || _ => const WelcomeScreen(),
    };

    final transitionDuration =
        accessibilityController.settings.pageTransitionDuration;

    return PageRouteBuilder<void>(
      settings: routeSettings,
      transitionDuration: transitionDuration,
      reverseTransitionDuration: transitionDuration,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (accessibilityController.settings.reducedMotion) {
          return child;
        }
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOut,
          ),
          child: child,
        );
      },
    );
  }
}

class _AddAccountPlaceholderRoute extends StatelessWidget {
  const _AddAccountPlaceholderRoute();

  @override
  Widget build(BuildContext context) {
    final strings = AccessibilityScope.of(context).strings;
    return FeaturePlaceholderScreen(
      appBarTitle: strings.addAnotherAccountLabel,
      heading: strings.addAccountHeading,
      message: strings.addAccountDescription,
      icon: Icons.person_add_alt_1_rounded,
      swatch: AppColors.peachSwatch,
      backButtonKey: const Key('add_account_back_button'),
    );
  }
}

class _PracticePlaceholderRoute extends StatelessWidget {
  const _PracticePlaceholderRoute();

  @override
  Widget build(BuildContext context) {
    final strings = AccessibilityScope.of(context).strings;
    final studentName = StudentSessionScope.maybeOf(
      context,
    )?.selectedStudent?.name;
    return FeaturePlaceholderScreen(
      appBarTitle: strings.practiceSectionTitle,
      heading: strings.practicePlaceholderHeading,
      message: strings.practicePlaceholderDescription,
      icon: Icons.extension_rounded,
      swatch: AppColors.mintSwatch,
      studentName: studentName,
      backButtonKey: const Key('practice_back_button'),
    );
  }
}

class _MyMarketPlaceholderRoute extends StatelessWidget {
  const _MyMarketPlaceholderRoute();

  @override
  Widget build(BuildContext context) {
    final strings = AccessibilityScope.of(context).strings;
    final studentName = StudentSessionScope.maybeOf(
      context,
    )?.selectedStudent?.name;
    return FeaturePlaceholderScreen(
      appBarTitle: strings.myMarketSectionTitle,
      heading: strings.myMarketPlaceholderHeading,
      message: strings.myMarketPlaceholderDescription,
      icon: Icons.storefront_rounded,
      swatch: AppColors.coralSwatch,
      studentName: studentName,
      backButtonKey: const Key('market_back_button'),
    );
  }
}

class _VirtualWalletPlaceholderRoute extends StatelessWidget {
  const _VirtualWalletPlaceholderRoute();

  @override
  Widget build(BuildContext context) {
    final strings = AccessibilityScope.of(context).strings;
    final studentName = StudentSessionScope.maybeOf(
      context,
    )?.selectedStudent?.name;
    return FeaturePlaceholderScreen(
      appBarTitle: strings.virtualWalletSectionTitle,
      heading: strings.virtualWalletPlaceholderHeading,
      message: strings.virtualWalletPlaceholderDescription,
      icon: Icons.account_balance_wallet_rounded,
      swatch: AppColors.periwinkleSwatch,
      studentName: studentName,
      backButtonKey: const Key('wallet_back_button'),
    );
  }
}

class _GradePlaceholderRoute extends StatelessWidget {
  const _GradePlaceholderRoute({required this.grade});

  final LearningGrade grade;

  @override
  Widget build(BuildContext context) {
    final strings = AccessibilityScope.of(context).strings;
    final studentName = StudentSessionScope.maybeOf(
      context,
    )?.selectedStudent?.name;
    final title = strings.gradeName(grade);
    return FeaturePlaceholderScreen(
      appBarTitle: title,
      heading: strings.gradePlaceholderHeading(grade),
      message: strings.gradePlaceholderDescription(grade),
      icon: grade.icon,
      swatch: grade.swatch,
      badgeLabel: grade.badge,
      studentName: studentName,
      backButtonKey: const Key('grade_back_button'),
    );
  }
}
