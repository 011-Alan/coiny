import 'package:material_ui/material_ui.dart';

import '../core/accessibility/accessibility_controller.dart';
import '../core/constants/app_constants.dart';
import '../core/constants/app_strings.dart';
import '../core/theme/app_theme.dart';
import 'app_routes.dart';

/// Root widget for Coiny.
///
/// Wires together theme switching (standard vs. high-contrast), responsive
/// global text scaling, reduced motion propagation, English/Tamil localization,
/// and Flutter's built-in Navigator routing.
class CoinyApp extends StatefulWidget {
  const CoinyApp({
    super.key,
    this.controller,
  });

  /// Optional external controller for testing or custom initialization.
  final AccessibilityController? controller;

  @override
  State<CoinyApp> createState() => _CoinyAppState();
}

class _CoinyAppState extends State<CoinyApp> {
  late final AccessibilityController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? AccessibilityController();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AccessibilityScope(
      controller: _controller,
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
    );
  }
}
