import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';

/// Represents a local student profile stored on the device (placeholder data).
class StudentProfile {
  const StudentProfile({
    required this.id,
    required this.name,
    required this.initials,
    required this.avatarIcon,
    required this.swatch,
  });

  final String id;
  final String name;
  final String initials;
  final IconData avatarIcon;
  final AppPastelSwatch swatch;

  /// Placeholder local student profiles demonstrating multi-page horizontal
  /// selection on phones, tablets, and Windows desktop.
  static const List<StudentProfile> mockProfiles = <StudentProfile>[
    StudentProfile(
      id: 'student_1',
      name: 'Student 1',
      initials: 'S1',
      avatarIcon: Icons.star_rounded,
      swatch: AppColors.goldSwatch,
    ),
    StudentProfile(
      id: 'student_2',
      name: 'Student 2',
      initials: 'S2',
      avatarIcon: Icons.pets_rounded,
      swatch: AppColors.coralSwatch,
    ),
    StudentProfile(
      id: 'student_3',
      name: 'Student 3',
      initials: 'S3',
      avatarIcon: Icons.rocket_launch_rounded,
      swatch: AppColors.mintSwatch,
    ),
    StudentProfile(
      id: 'student_4',
      name: 'Student 4',
      initials: 'S4',
      avatarIcon: Icons.palette_rounded,
      swatch: AppColors.periwinkleSwatch,
    ),
    StudentProfile(
      id: 'student_5',
      name: 'Student 5',
      initials: 'S5',
      avatarIcon: Icons.music_note_rounded,
      swatch: AppColors.peachSwatch,
    ),
    StudentProfile(
      id: 'student_6',
      name: 'Student 6',
      initials: 'S6',
      avatarIcon: Icons.eco_rounded,
      swatch: AppColors.lavenderSwatch,
    ),
    StudentProfile(
      id: 'student_7',
      name: 'Student 7',
      initials: 'S7',
      avatarIcon: Icons.wb_sunny_rounded,
      swatch: AppColors.limeSwatch,
    ),
    StudentProfile(
      id: 'student_8',
      name: 'Student 8',
      initials: 'S8',
      avatarIcon: Icons.sports_soccer_rounded,
      swatch: AppColors.cyanSwatch,
    ),
    StudentProfile(
      id: 'student_9',
      name: 'Student 9',
      initials: 'S9',
      avatarIcon: Icons.auto_stories_rounded,
      swatch: AppColors.greenSwatch,
    ),
  ];
}
