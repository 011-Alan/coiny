import 'package:coiny/app/coiny_app.dart';
import 'package:coiny/core/accessibility/accessibility_controller.dart';
import 'package:coiny/core/accessibility/accessibility_settings.dart';
import 'package:coiny/core/accessibility/accessibility_storage.dart';
import 'package:coiny/core/constants/app_assets.dart';
import 'package:coiny/core/constants/app_strings.dart';
import 'package:coiny/core/theme/app_colors.dart';
import 'package:coiny/core/widgets/coiny_mascot.dart';
import 'package:coiny/features/student/models/learning_grade.dart';
import 'package:coiny/features/student/state/student_session_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Welcome screen & core navigation', () {
    testWidgets(
      'displays Coiny branding, official mascot, tagline, Student/Teacher buttons, language selector, accessibility shortcut, and discreet bottom Admin button',
      (WidgetTester tester) async {
        await tester.pumpWidget(const CoinyApp(autoInitialize: false));

        expect(find.text('Coiny'), findsOneWidget);
        expect(find.text('A Little World of Money & Learning'), findsOneWidget);
        expect(find.byKey(const Key('welcome_coiny_mascot')), findsOneWidget);
        final welcomeImage = tester.widget<Image>(
          find.descendant(
            of: find.byKey(const Key('welcome_coiny_mascot')),
            matching: find.byType(Image),
          ),
        );
        expect(welcomeImage.fit, BoxFit.contain);
        expect(
          (welcomeImage.image as AssetImage).assetName,
          AppAssets.coinyLogo,
        );
        final mascotSize = tester.getSize(
          find.byKey(const Key('welcome_coiny_mascot')),
        );
        expect(mascotSize.width, mascotSize.height);
        expect(find.byKey(const Key('welcome_student_button')), findsOneWidget);
        expect(find.byKey(const Key('welcome_teacher_button')), findsOneWidget);
        expect(find.byKey(const Key('language_en')), findsOneWidget);
        expect(find.byKey(const Key('language_ta')), findsOneWidget);
        expect(
          find.byKey(const Key('welcome_accessibility_button')),
          findsOneWidget,
        );

        // Discreet Admin button is positioned near the bottom and visually
        // secondary to Student and Teacher while maintaining >=48dp touch size.
        expect(find.byKey(const Key('welcome_admin_button')), findsOneWidget);
        final studentRect = tester.getRect(
          find.byKey(const Key('welcome_student_button')),
        );
        final teacherRect = tester.getRect(
          find.byKey(const Key('welcome_teacher_button')),
        );
        final adminRect = tester.getRect(
          find.byKey(const Key('welcome_admin_button')),
        );
        expect(studentRect.height, greaterThan(teacherRect.height));
        expect(teacherRect.height, greaterThan(adminRect.height));
        expect(adminRect.top, greaterThanOrEqualTo(teacherRect.bottom));
        expect(adminRect.height, greaterThanOrEqualTo(48.0));
      },
    );

    testWidgets(
      'navigates to Teacher Login and back to Welcome',
      (WidgetTester tester) async {
        await tester.pumpWidget(const CoinyApp(autoInitialize: false));

        await tester.tap(find.byKey(const Key('welcome_teacher_button')));
        await tester.pumpAndSettle();

        expect(find.text('Teacher Login'), findsWidgets);
        expect(
          find.byKey(const Key('teacher_login_coiny_mascot')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('teacher_login_back_button')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('teacher_login_back_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('welcome_teacher_button')), findsOneWidget);
      },
    );

    testWidgets(
      'switches cleanly between English and Tamil across Welcome and Student Profile Selection',
      (WidgetTester tester) async {
        await tester.pumpWidget(const CoinyApp());

        await tester.tap(find.byKey(const Key('language_ta')));
        await tester.pumpAndSettle();

        expect(find.text(AppStrings.tamil.tagline), findsOneWidget);
        expect(find.text(AppStrings.tamil.studentButtonTitle), findsOneWidget);
        expect(find.text(AppStrings.tamil.teacherButtonTitle), findsOneWidget);

        await tester.tap(find.byKey(const Key('welcome_student_button')));
        await tester.pumpAndSettle();
        expect(
          find.text(AppStrings.tamil.whosLearningTodayHeading),
          findsOneWidget,
        );

        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('language_en')));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.english.tagline), findsOneWidget);
      },
    );
  });

  group('Student Profile Selection & horizontal pagination', () {
    testWidgets(
      'displays "Who\'s learning today?", paginates horizontally via Previous/Next buttons and keyboard arrows, and opens Add another account placeholder',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(const CoinyApp());

        await tester.tap(find.byKey(const Key('welcome_student_button')));
        await tester.pumpAndSettle();

        expect(find.text("Who's learning today?"), findsOneWidget);
        expect(find.byKey(const Key('profiles_coiny_mascot')), findsOneWidget);

        // Desktop width shows 3 large profiles per page (9 total -> 3 pages).
        expect(find.text('Student 1'), findsOneWidget);
        expect(find.text('Student 2'), findsOneWidget);
        expect(find.text('Student 3'), findsOneWidget);
        expect(find.text('Student 4'), findsNothing);
        expect(
          find.text('Showing 1–3 of 9 profiles  •  Page 1 of 3'),
          findsOneWidget,
        );

        // One click on Next moves to profiles 4-6.
        await tester.tap(find.byKey(const Key('profiles_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('Student 4'), findsOneWidget);
        expect(find.text('Student 5'), findsOneWidget);
        expect(find.text('Student 6'), findsOneWidget);
        expect(find.text('Student 1'), findsNothing);
        expect(
          find.text('Showing 4–6 of 9 profiles  •  Page 2 of 3'),
          findsOneWidget,
        );

        // Keyboard right arrow moves to page 3 (profiles 7-9).
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(find.text('Student 7'), findsOneWidget);
        expect(find.text('Student 8'), findsOneWidget);
        expect(find.text('Student 9'), findsOneWidget);
        expect(
          find.text('Showing 7–9 of 9 profiles  •  Page 3 of 3'),
          findsOneWidget,
        );

        // One click on Previous moves back to page 2.
        await tester.tap(find.byKey(const Key('profiles_prev_button')));
        await tester.pumpAndSettle();
        expect(find.text('Student 4'), findsOneWidget);

        // Add another account navigates to placeholder and back.
        await tester.ensureVisible(
          find.byKey(const Key('add_another_account_button')),
        );
        await tester.tap(find.byKey(const Key('add_another_account_button')));
        await tester.pumpAndSettle();
        expect(find.text('Add Another Account'), findsOneWidget);
        expect(
          find.text(AppStrings.english.featureUnderDevelopmentNote),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('add_account_back_button')),
        );
        await tester.tap(find.byKey(const Key('add_account_back_button')));
        await tester.pumpAndSettle();
        expect(find.text("Who's learning today?"), findsOneWidget);
      },
    );
  });

  group('Student Home, Grade Selection & placeholders', () {
    testWidgets(
      'selects a student profile, greets by name on Student Home, visits Practice/My Market/Virtual Wallet, and opens all six unlocked grades in a 3x2 grid',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = StudentSessionController();
        addTearDown(session.dispose);

        await tester.pumpWidget(CoinyApp(studentSessionController: session));

        // Welcome -> Student Profile Selection
        await tester.tap(find.byKey(const Key('welcome_student_button')));
        await tester.pumpAndSettle();

        // Advance to page 2 and select Student 4
        await tester.tap(find.byKey(const Key('profiles_next_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('profile_card_student_4')));
        await tester.pumpAndSettle();

        // Session identifies Student 4 and Student Home greets them
        expect(session.selectedStudent?.id, 'student_4');
        expect(find.text('Hello, Student 4!'), findsOneWidget);
        expect(
          find.byKey(const Key('student_home_coiny_mascot')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('student_home_learning')), findsOneWidget);
        expect(find.byKey(const Key('student_home_practice')), findsOneWidget);
        expect(find.byKey(const Key('student_home_market')), findsOneWidget);
        expect(find.byKey(const Key('student_home_wallet')), findsOneWidget);
        expect(
          find.byKey(const Key('student_home_switch_profile')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('student_home_accessibility')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('student_home_welcome')), findsOneWidget);

        // Practice placeholder
        await tester.tap(find.byKey(const Key('student_home_practice')));
        await tester.pumpAndSettle();
        expect(find.text('Practice'), findsWidgets);
        expect(find.text('Learning as Student 4'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('practice_back_button')),
        );
        await tester.tap(find.byKey(const Key('practice_back_button')));
        await tester.pumpAndSettle();

        // My Market placeholder
        await tester.tap(find.byKey(const Key('student_home_market')));
        await tester.pumpAndSettle();
        expect(find.text('My Market'), findsWidgets);
        await tester.ensureVisible(find.byKey(const Key('market_back_button')));
        await tester.tap(find.byKey(const Key('market_back_button')));
        await tester.pumpAndSettle();

        // Virtual Wallet placeholder
        await tester.tap(find.byKey(const Key('student_home_wallet')));
        await tester.pumpAndSettle();
        expect(find.text('Virtual Wallet'), findsWidgets);
        await tester.ensureVisible(find.byKey(const Key('wallet_back_button')));
        await tester.tap(find.byKey(const Key('wallet_back_button')));
        await tester.pumpAndSettle();

        // Learning -> Grade Selection (3-column x 2-row grid, all 6 unlocked)
        await tester.tap(find.byKey(const Key('student_home_learning')));
        await tester.pumpAndSettle();
        expect(find.text('Choose Your Grade'), findsOneWidget);

        // Verify 3x2 grid layout geometry on desktop width
        final kgRect = tester.getRect(find.byKey(const Key('grade_card_kg')));
        final c1Rect = tester.getRect(
          find.byKey(const Key('grade_card_class_1')),
        );
        final c2Rect = tester.getRect(
          find.byKey(const Key('grade_card_class_2')),
        );
        final c3Rect = tester.getRect(
          find.byKey(const Key('grade_card_class_3')),
        );
        final c4Rect = tester.getRect(
          find.byKey(const Key('grade_card_class_4')),
        );
        final c5Rect = tester.getRect(
          find.byKey(const Key('grade_card_class_5')),
        );

        expect(kgRect.top, closeTo(c1Rect.top, 0.5));
        expect(c1Rect.top, closeTo(c2Rect.top, 0.5));
        expect(c3Rect.top, greaterThan(kgRect.bottom));
        expect(c3Rect.top, closeTo(c4Rect.top, 0.5));
        expect(c4Rect.top, closeTo(c5Rect.top, 0.5));
        expect(c1Rect.left, greaterThan(kgRect.right));
        expect(c2Rect.left, greaterThan(c1Rect.right));

        // Verify every single grade opens its individual placeholder page
        for (final grade in LearningGrade.values) {
          final cardFinder = find.byKey(Key('grade_card_${grade.id}'));
          await tester.ensureVisible(cardFinder);
          await tester.tap(cardFinder);
          await tester.pumpAndSettle();

          expect(
            find.text(AppStrings.english.gradeName(grade)),
            findsWidgets,
          );
          expect(find.text('Learning as Student 4'), findsOneWidget);

          await tester.ensureVisible(
            find.byKey(const Key('grade_back_button')),
          );
          await tester.tap(find.byKey(const Key('grade_back_button')));
          await tester.pumpAndSettle();
        }
      },
    );
  });

  group('Accessibility settings & keyboard support', () {
    testWidgets(
      'text scaling, high contrast, reduced motion, and audio settings take live effect',
      (WidgetTester tester) async {
        final controller = AccessibilityController(
          storage: InMemoryAccessibilityStorage(),
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          CoinyApp(controller: controller, autoInitialize: false),
        );

        await tester.tap(find.byKey(const Key('welcome_accessibility_button')));
        await tester.pumpAndSettle();

        expect(find.text('Accessibility Settings'), findsOneWidget);
        expect(
          find.byKey(const Key('accessibility_coiny_mascot')),
          findsOneWidget,
        );

        // Text scaling: switch to Extra Large.
        await tester.ensureVisible(
          find.byKey(const Key('text_size_extraLarge')),
        );
        await tester.tap(find.byKey(const Key('text_size_extraLarge')));
        await tester.pumpAndSettle();
        expect(controller.settings.textSize, TextSizeLevel.extraLarge);
        final scaledContext = tester.element(
          find.byKey(const Key('text_size_extraLarge')),
        );
        expect(
          MediaQuery.textScalerOf(scaledContext).scale(1.0),
          TextSizeLevel.extraLarge.factor,
        );

        // High-contrast light mode: enable and check active ColorScheme.
        await tester.ensureVisible(
          find.byKey(const Key('contrast_mode_highContrastLight')),
        );
        await tester.tap(
          find.byKey(const Key('contrast_mode_highContrastLight')),
        );
        await tester.pumpAndSettle();
        expect(controller.settings.highContrast, isTrue);
        final hcContext = tester.element(
          find.byKey(const Key('contrast_mode_highContrastLight')),
        );
        expect(Theme.of(hcContext).colorScheme.primary, AppColors.hcPrimary);
        expect(MediaQuery.highContrastOf(hcContext), isTrue);

        // Reduced motion: enable and verify disableAnimations + zero duration.
        await tester.ensureVisible(
          find.byKey(const Key('setting_reduced_motion')),
        );
        await tester.tap(find.byKey(const Key('setting_reduced_motion')));
        await tester.pumpAndSettle();
        expect(controller.settings.reducedMotion, isTrue);
        expect(controller.settings.pageTransitionDuration, Duration.zero);
        final motionContext = tester.element(
          find.byKey(const Key('setting_reduced_motion')),
        );
        expect(MediaQuery.disableAnimationsOf(motionContext), isTrue);

        // Audio preference: toggle off.
        await tester.ensureVisible(find.byKey(const Key('setting_audio')));
        await tester.tap(find.byKey(const Key('setting_audio')));
        await tester.pumpAndSettle();
        expect(controller.settings.audioEnabled, isFalse);

        // Reset to defaults (requires confirmation dialog).
        await tester.ensureVisible(
          find.byKey(const Key('accessibility_reset_button')),
        );
        await tester.tap(find.byKey(const Key('accessibility_reset_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('reset_dialog_confirm')));
        await tester.pumpAndSettle();
        expect(controller.settings.textSize, TextSizeLevel.medium);
        expect(controller.settings.highContrast, isFalse);
        expect(controller.settings.reducedMotion, isFalse);
        expect(controller.settings.audioEnabled, isTrue);
      },
    );

    testWidgets(
      'supports Escape key to return from Student Profile Selection on desktop',
      (WidgetTester tester) async {
        await tester.pumpWidget(const CoinyApp());

        await tester.tap(find.byKey(const Key('welcome_student_button')));
        await tester.pumpAndSettle();
        expect(find.text("Who's learning today?"), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('welcome_student_button')), findsOneWidget);
      },
    );
  });

  group('Responsive layouts without overflow', () {
    final viewports = <String, Size>{
      'small Android phone portrait': const Size(360, 640),
      'small Android phone landscape': const Size(640, 360),
      'large Android phone portrait': const Size(412, 915),
      'Android tablet landscape': const Size(1024, 768),
      'Windows desktop window': const Size(1280, 720),
    };

    for (final entry in viewports.entries) {
      testWidgets(
        'renders Welcome, Profile Selection, Student Home, and Grade Selection cleanly on ${entry.key} at 150% text scale',
        (WidgetTester tester) async {
          tester.view.physicalSize = entry.value;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final controller = AccessibilityController();
          controller.setTextScaleFactor(1.5);
          addTearDown(controller.dispose);

          await tester.pumpWidget(CoinyApp(controller: controller));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Navigate to Student Profile Selection
          await tester.ensureVisible(
            find.byKey(const Key('welcome_student_button')),
          );
          await tester.tap(find.byKey(const Key('welcome_student_button')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text("Who's learning today?"), findsOneWidget);

          // Select Student 1 -> Student Home
          await tester.ensureVisible(
            find.byKey(const Key('profile_card_student_1')),
          );
          await tester.tap(find.byKey(const Key('profile_card_student_1')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Hello, Student 1!'), findsOneWidget);

          // Open Learning -> Grade Selection
          await tester.ensureVisible(
            find.byKey(const Key('student_home_learning')),
          );
          await tester.tap(find.byKey(const Key('student_home_learning')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Choose Your Grade'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'scales CoinyMascot larger on Windows desktop than on compact Android phone and respects reduced motion animation hook',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(const CoinyApp());
        await tester.pumpAndSettle();
        final compactSize = tester.getSize(
          find.byKey(const Key('welcome_coiny_mascot')),
        );

        tester.view.physicalSize = const Size(1280, 720);
        await tester.pumpAndSettle();
        final desktopSize = tester.getSize(
          find.byKey(const Key('welcome_coiny_mascot')),
        );

        expect(desktopSize.width, greaterThan(compactSize.width));
        expect(desktopSize.width, desktopSize.height);

        // Verify animationBuilder hook runs when reducedMotion is false and is
        // bypassed when reducedMotion is true.
        final controller = AccessibilityController();
        addTearDown(controller.dispose);
        var builderInvoked = false;

        Widget buildHarness() {
          return AccessibilityScope(
            controller: controller,
            child: MaterialApp(
              home: Scaffold(
                body: Center(
                  child: CoinyMascot(
                    animationBuilder: (context, child) {
                      builderInvoked = true;
                      return child;
                    },
                  ),
                ),
              ),
            ),
          );
        }

        await tester.pumpWidget(buildHarness());
        expect(builderInvoked, isTrue);

        builderInvoked = false;
        controller.setReducedMotion(true);
        await tester.pumpWidget(buildHarness());
        expect(builderInvoked, isFalse);
      },
    );
  });
}
