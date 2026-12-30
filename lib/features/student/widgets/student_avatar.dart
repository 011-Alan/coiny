import 'package:material_ui/material_ui.dart';

import '../../../core/accessibility/accessibility_controller.dart';
import '../models/student_profile.dart';

/// Friendly placeholder avatar for a student profile combining a distinct
/// pastel circle, friendly icon, and subtle ring (avoiding colour-only cues).
class StudentAvatar extends StatelessWidget {
  const StudentAvatar({
    super.key,
    required this.profile,
    this.size = 76.0,
  });

  final StudentProfile profile;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final highContrast =
        AccessibilityScope.maybeOf(context)?.settings.highContrast ?? false;

    final fillColor = highContrast
        ? colorScheme.primaryContainer
        : profile.swatch.accentFill;
    final borderColor = highContrast
        ? colorScheme.outline
        : profile.swatch.border;
    final iconColor = highContrast
        ? colorScheme.onPrimaryContainer
        : profile.swatch.iconColor;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fillColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: borderColor,
          width: highContrast ? 2.5 : 2.0,
        ),
      ),
      child: Center(
        child: Icon(
          profile.avatarIcon,
          size: size * 0.48,
          color: iconColor,
        ),
      ),
    );
  }
}
