import 'package:material_ui/material_ui.dart';

import '../core/accessibility/accessibility_controller.dart';
import '../features/settings/accessibility_settings_screen.dart';
import '../features/student/student_placeholder_screen.dart';
import '../features/teacher/teacher_placeholder_screen.dart';
import '../features/welcome/welcome_screen.dart';

/// Built-in route table and reduced-motion-aware route generator for Coiny.
class AppRoutes {
  const AppRoutes._();

  static const String welcome = '/';
  static const String student = '/student';
  static const String teacher = '/teacher';
  static const String accessibility = '/accessibility';

  static Route<dynamic> onGenerateRoute(
    RouteSettings routeSettings,
    AccessibilityController accessibilityController,
  ) {
    final Widget page = switch (routeSettings.name) {
      student => const StudentPlaceholderScreen(),
      teacher => const TeacherPlaceholderScreen(),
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
