import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';

/// All six immediately accessible learning grades in Coiny.
enum LearningGrade {
  kindergarten(
    id: 'kg',
    badge: 'KG',
    icon: Icons.child_care_rounded,
    swatch: AppColors.peachSwatch,
  ),
  class1(
    id: 'class_1',
    badge: '1',
    icon: Icons.wb_sunny_rounded,
    swatch: AppColors.yellowSwatch,
  ),
  class2(
    id: 'class_2',
    badge: '2',
    icon: Icons.eco_rounded,
    swatch: AppColors.limeSwatch,
  ),
  class3(
    id: 'class_3',
    badge: '3',
    icon: Icons.explore_rounded,
    swatch: AppColors.mintSwatch,
  ),
  class4(
    id: 'class_4',
    badge: '4',
    icon: Icons.lightbulb_rounded,
    swatch: AppColors.cyanSwatch,
  ),
  class5(
    id: 'class_5',
    badge: '5',
    icon: Icons.emoji_events_rounded,
    swatch: AppColors.lavenderSwatch,
  );

  const LearningGrade({
    required this.id,
    required this.badge,
    required this.icon,
    required this.swatch,
  });

  final String id;
  final String badge;
  final IconData icon;
  final AppPastelSwatch swatch;
}
