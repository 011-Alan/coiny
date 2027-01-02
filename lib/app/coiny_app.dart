import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/accessibility/accessibility_controller.dart';
import '../core/auth/auth_controller.dart';
import '../core/constants/app_constants.dart';
import '../core/constants/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../features/student/state/student_session_controller.dart';
import 'app_routes.dart';

/// Root widget for Coiny.
///
/// Connects centralized per-student accessibility preferences (themes, text &
/// interface scaling, in-app brightness comfort, reduced motion, speech, sound,
/// and simplified interface) with local student session state and built-in
/// Navigator routing.
class CoinyApp extends StatefulWidget {
  const CoinyApp({
    super.key,
    this.controller,
    this.studentSessionController,
    this.authController,
    this.autoInitialize = true,
  });

  /// Optional external accessibility controller for testing or customization.
  final AccessibilityController? controller;

  /// Optional external student session controller for testing or customization.
  final StudentSessionController? studentSessionController;

  /// Optional external authentication controller for testing or customization.
  final AuthController? authController;

  /// Whether to load persisted storage & device voices on startup.
  final bool autoInitialize;

  @override
  State<CoinyApp> createState() => _CoinyAppState();
}

class _CoinyAppState extends State<CoinyApp> {
  late final AccessibilityController _controller;
  late final bool _ownsController;
  late final StudentSessionController _studentSessionController;
  late final bool _ownsStudentSessionController;
  late final AuthController _authController;
  late final bool _ownsAuthController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? AccessibilityController();
    _ownsStudentSessionController = widget.studentSessionController == null;
    _studentSessionController =
        widget.studentSessionController ?? StudentSessionController();
    _ownsAuthController = widget.authController == null;
    _authController = widget.authController ?? AuthController();

    _studentSessionController.addListener(_syncActiveStudentProfile);
    _syncActiveStudentProfile();

    if (widget.autoInitialize && !_controller.isInitialized) {
      unawaited(_controller.initialize());
    }
    if (widget.autoInitialize) {
      unawaited(_authController.restoreSession());
    }
  }

  void _syncActiveStudentProfile() {
    final student = _studentSessionController.selectedStudent;
    _controller.activateProfile(
      studentId: student?.id,
      studentName: student?.name,
    );
  }

  @override
  void dispose() {
    _studentSessionController.removeListener(_syncActiveStudentProfile);
    if (_ownsController) {
      _controller.dispose();
    }
    if (_ownsStudentSessionController) {
      _studentSessionController.dispose();
    }
    if (_ownsAuthController) {
      _authController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AccessibilityScope(
      controller: _controller,
      child: AuthScope(
        controller: _authController,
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
              theme: AppTheme.fromSettings(settings),
              themeAnimationDuration: settings.animationDuration,
              initialRoute: AppRoutes.welcome,
              onGenerateRoute: (routeSettings) => AppRoutes.onGenerateRoute(
                routeSettings,
                _controller,
                authController: _authController,
              ),
              builder: (context, child) {
                final mediaQuery = MediaQuery.of(context);
                final systemScale = mediaQuery.textScaler.scale(1.0);
                final effectiveScale =
                    (systemScale * settings.textScaleFactor).clamp(0.85, 2.0);
                final dimOpacity =
                    ((1.0 - settings.brightnessLevel) * 0.72).clamp(0.0, 0.55);

                Widget content = child ?? const SizedBox.shrink();
                if (dimOpacity > 0.001) {
                  content = Stack(
                    fit: StackFit.expand,
                    children: [
                      content,
                      IgnorePointer(
                        child: ColoredBox(
                          key: const Key('in_app_brightness_overlay'),
                          color: Colors.black.withValues(alpha: dimOpacity),
                        ),
                      ),
                    ],
                  );
                }

                return MediaQuery(
                  data: mediaQuery.copyWith(
                    textScaler: TextScaler.linear(effectiveScale),
                    disableAnimations: settings.reducedMotion,
                    highContrast: settings.highContrast,
                  ),
                  child: content,
                );
              },
            );
          },
        ),
      ),
    ),
    );
  }
}
