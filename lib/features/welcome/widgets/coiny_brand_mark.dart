import 'package:material_ui/material_ui.dart';

import '../../../core/accessibility/accessibility_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

/// Friendly, scalable Coiny brand emblem and wordmark with tagline.
class CoinyBrandMark extends StatelessWidget {
  const CoinyBrandMark({
    super.key,
    required this.centered,
  });

  final bool centered;

  @override
  Widget build(BuildContext context) {
    final controller = AccessibilityScope.of(context);
    final settings = controller.settings;
    final strings = controller.strings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final highContrast = settings.highContrast;

    final coinOuterColor =
        highContrast ? AppColors.hcCoinGoldSurface : AppColors.coinGoldLight;
    final coinInnerColor =
        highContrast ? AppColors.hcCoinGold : AppColors.coinGold;
    final coinBorderColor =
        highContrast ? AppColors.hcBorder : AppColors.coinGold;
    final emblemIconColor =
        highContrast ? Colors.white : AppColors.coinGoldDeep;

    return Semantics(
      header: true,
      label: '${strings.appName}. ${strings.tagline}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment:
            centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: coinOuterColor,
              shape: BoxShape.circle,
              border: Border.all(
                color: coinBorderColor,
                width: highContrast ? 3 : 2.5,
              ),
              boxShadow: highContrast
                  ? null
                  : [
                      BoxShadow(
                        color: AppColors.coinGold.withValues(alpha: 0.22),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: coinInnerColor,
                  shape: BoxShape.circle,
                  border: highContrast
                      ? Border.all(color: AppColors.hcBorder, width: 2)
                      : Border.all(
                          color: Colors.white.withValues(alpha: 0.55),
                          width: 2,
                        ),
                ),
                child: Icon(
                  Icons.savings_rounded,
                  size: 36,
                  color: emblemIconColor,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            strings.appBrandWordmark,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: theme.textTheme.displaySmall?.copyWith(
              color: colorScheme.primary,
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
