import 'package:material_ui/material_ui.dart';

import '../../../core/accessibility/accessibility_controller.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/coiny_mascot.dart';

/// Official Coiny brand mark featuring the Coiny mascot, wordmark, and tagline.
class CoinyBrandMark extends StatelessWidget {
  const CoinyBrandMark({
    super.key,
    required this.centered,
    this.showMascotFrame = true,
  });

  final bool centered;
  final bool showMascotFrame;

  @override
  Widget build(BuildContext context) {
    final controller = AccessibilityScope.of(context);
    final strings = controller.strings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      header: true,
      label: '${strings.appName}. ${strings.tagline}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment:
            centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          CoinyMascot(
            key: const Key('welcome_coiny_mascot'),
            size: CoinyMascotSize.hero,
            showFrame: showMascotFrame,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            strings.appBrandWordmark,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: theme.textTheme.displaySmall?.copyWith(
              color: colorScheme.tertiary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            strings.tagline,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: theme.textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
