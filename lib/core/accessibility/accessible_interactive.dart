import 'package:material_ui/material_ui.dart';

import 'accessibility_controller.dart';

/// Wraps an interactive widget so hovering with a mouse OR receiving keyboard
/// focus announces [spokenLabel] when Hover-to-Speak is enabled.
///
/// Stationary pointer moves do not re-trigger speech, and leaving the widget
/// clears the hover latch so returning later speaks cleanly.
class SpeakOnFocusOrHover extends StatelessWidget {
  const SpeakOnFocusOrHover({
    super.key,
    required this.elementId,
    required this.spokenLabel,
    required this.child,
  });

  final String elementId;
  final String spokenLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        AccessibilityScope.maybeOf(context)?.announceInteractive(
          elementId: elementId,
          label: spokenLabel,
        );
      },
      onExit: (_) {
        AccessibilityScope.maybeOf(context)?.clearHoverTarget(elementId);
      },
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (hasFocus) {
          final controller = AccessibilityScope.maybeOf(context);
          if (controller == null) return;
          if (hasFocus) {
            controller.announceInteractive(
              elementId: elementId,
              label: spokenLabel,
            );
          } else {
            controller.clearHoverTarget(elementId);
          }
        },
        child: child,
      ),
    );
  }
}
