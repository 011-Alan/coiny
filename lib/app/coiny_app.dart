import 'package:material_ui/material_ui.dart';

import '../core/accessibility/accessibility_controller.dart';
import '../core/constants/app_constants.dart';
import '../core/constants/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../features/student/state/student_session_controller.dart';
import 'app_routes.dart';

/// Root widget for Coiny.
///
/// Wires together theme switching (warm golden pastel vs. high-contrast),
/// responsive global text scaling, reduced motion propagation, English/Tamil
/// localization, local student session state, and built-in Navigator routing.
class CoinyApp extends StatefulWidget {
  const CoinyApp({
    super.key,
    this.controller,
    this.studentSessionController,
  });

  /// Optional external accessibility controller for testing or customization.
  final AccessibilityController? controller;

  /// Optional external student session controller for testing or customization.
  final StudentSessionController? studentSessionController;

  @override
  State<CoinyApp> createState() => _CoinyAppState();
}

class _CoinyAppState extends State<CoinyApp> {
  late final AccessibilityController _controller;
  late final bool _ownsController;
  late final StudentSessionController _studentSessionController;
  late final bool _ownsStudentSessionController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? AccessibilityController();
    _ownsStudentSessionController = widget.studentSessionController == null;
    _studentSessionController =
        widget.studentSessionController ?? StudentSessionController();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    if (_ownsStudentSessionController) {
      _studentSessionController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AccessibilityScope(
      controller: _controller,
      child: StudentSessionScope(
        controller: _studentSessionController,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final settings = _controller.settings;

            return MaterialApp(
              title: AppConstants.appName,
              debugShowCheckedModeBanner: false,
              locale: settings.language.locale,
              supportedLocales: [
                for (final language in AppLanguage.values) language.locale,
              ],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: settings.highContrast
                  ? AppTheme.highContrast()
                  : AppTheme.standard(),
              themeAnimationDuration: settings.animationDuration,
              initialRoute: AppRoutes.welcome,
              onGenerateRoute: (routeSettings) =>
                  AppRoutes.onGenerateRoute(routeSettings, _controller),
              builder: (context, child) {
                final mediaQuery = MediaQuery.of(context);
                final systemScale = mediaQuery.textScaler.scale(1.0);
                final effectiveScale =
                    (systemScale * settings.textScaleFactor).clamp(1.0, 2.0);

                return MediaQuery(
                  data: mediaQuery.copyWith(
                    textScaler: TextScaler.linear(effectiveScale),
                    disableAnimations: settings.reducedMotion,
                    highContrast: settings.highContrast,
                  ),
                  child: child ?? const SizedBox.shrink(),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
