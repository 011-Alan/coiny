import 'package:coiny/app/coiny_app.dart';
import 'package:coiny/core/accessibility/accessibility_controller.dart';
import 'package:coiny/core/constants/app_assets.dart';
import 'package:coiny/core/constants/app_strings.dart';
import 'package:coiny/core/theme/app_colors.dart';
import 'package:coiny/core/widgets/coiny_mascot.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Welcome screen & navigation', () {
    testWidgets(
      'displays Coiny branding, tagline, Student/Teacher buttons, language selector, accessibility shortcut, and no admin button',
      (WidgetTester tester) async {
        await tester.pumpWidget(const CoinyApp());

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

        // No administrator button should appear on the welcome screen.
        expect(find.textContaining('Admin'), findsNothing);
        expect(find.textContaining('Administrator'), findsNothing);

        // Student button should be visually more prominent (taller) than Teacher.
        final studentSize = tester.getSize(
          find.byKey(const Key('welcome_student_button')),
        );
        final teacherSize = tester.getSize(
          find.byKey(const Key('welcome_teacher_button')),
        );
        expect(studentSize.height, greaterThan(teacherSize.height));
      },
    );

    testWidgets(
      'navigates to Student placeholder and back to Welcome',
      (WidgetTester tester) async {
        await tester.pumpWidget(const CoinyApp());

        await tester.tap(find.byKey(const Key('welcome_student_button')));
        await tester.pumpAndSettle();

        expect(find.text('Student Space'), findsOneWidget);
        expect(find.byKey(const Key('student_coiny_mascot')), findsOneWidget);
        expect(find.text('Your Learning Space Is Coming Soon!'), findsOneWidget);
        expect(find.byKey(const Key('student_back_button')), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('student_back_button')),
        );
        await tester.tap(find.byKey(const Key('student_back_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('welcome_student_button')), findsOneWidget);
      },
    );

    testWidgets(
      'navigates to Teacher placeholder and back to Welcome',
      (WidgetTester tester) async {
        await tester.pumpWidget(const CoinyApp());

        await tester.tap(find.byKey(const Key('welcome_teacher_button')));
        await tester.pumpAndSettle();

        expect(find.text('Teacher Space'), findsOneWidget);
        expect(find.byKey(const Key('teacher_coiny_mascot')), findsOneWidget);
        expect(find.text('Teacher Tools Are Coming Soon'), findsOneWidget);
        expect(find.byKey(const Key('teacher_back_button')), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('teacher_back_button')),
        );
        await tester.tap(find.byKey(const Key('teacher_back_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('welcome_teacher_button')), findsOneWidget);
      },
    );

    testWidgets(
      'switches cleanly between English and Tamil across screens',
      (WidgetTester tester) async {
        await tester.pumpWidget(const CoinyApp());

        await tester.tap(find.byKey(const Key('language_ta')));
        await tester.pumpAndSettle();

        expect(
          find.text(AppStrings.tamil.tagline),
          findsOneWidget,
        );
        expect(find.text(AppStrings.tamil.studentButtonTitle), findsOneWidget);
        expect(find.text(AppStrings.tamil.teacherButtonTitle), findsOneWidget);

        await tester.tap(find.byKey(const Key('welcome_student_button')));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.tamil.studentScreenTitle), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('student_back_button')),
        );
        await tester.tap(find.byKey(const Key('student_back_button')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('language_en')));
        await tester.pumpAndSettle();
        expect(
          find.text(AppStrings.english.tagline),
          findsOneWidget,
        );
      },
    );
  });

  group('Accessibility settings & keyboard support', () {
    testWidgets(
      'text scaling, high contrast, reduced motion, and audio settings take live effect',
      (WidgetTester tester) async {
        final controller = AccessibilityController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(CoinyApp(controller: controller));

        await tester.tap(find.byKey(const Key('welcome_accessibility_button')));
        await tester.pumpAndSettle();

        expect(find.text('Accessibility Settings'), findsOneWidget);
        expect(
          find.byKey(const Key('accessibility_coiny_mascot')),
          findsOneWidget,
        );

        // Text scaling: switch to 150%.
        await tester.tap(find.byKey(const Key('text_scale_150')));
        await tester.pumpAndSettle();
        expect(controller.settings.textScaleFactor, 1.5);
        final scaledContext = tester.element(
          find.byKey(const Key('text_scale_150')),
        );
        expect(MediaQuery.textScalerOf(scaledContext).scale(1.0), 1.5);

        // High-contrast mode: enable and check active ColorScheme.
        await tester.ensureVisible(find.byKey(const Key('setting_high_contrast')));
        await tester.tap(find.byKey(const Key('setting_high_contrast')));
        await tester.pumpAndSettle();
        expect(controller.settings.highContrast, isTrue);
        final hcContext = tester.element(
          find.byKey(const Key('setting_high_contrast')),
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

        // Reset to defaults.
        await tester.ensureVisible(
          find.byKey(const Key('accessibility_reset_button')),
        );
        await tester.tap(find.byKey(const Key('accessibility_reset_button')));
        await tester.pumpAndSettle();
        expect(controller.settings.textScaleFactor, 1.0);
        expect(controller.settings.highContrast, isFalse);
        expect(controller.settings.reducedMotion, isFalse);
        expect(controller.settings.audioEnabled, isTrue);
      },
    );

    testWidgets(
      'supports Escape key to return from placeholder screens on desktop',
      (WidgetTester tester) async {
        await tester.pumpWidget(const CoinyApp());

        await tester.tap(find.byKey(const Key('welcome_student_button')));
        await tester.pumpAndSettle();
        expect(find.text('Student Space'), findsOneWidget);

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
        'renders Welcome screen cleanly on ${entry.key} at 150% text scale',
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
          expect(
            find.byKey(const Key('welcome_coiny_mascot')),
            findsOneWidget,
          );
          final renderedMascot = tester.getSize(
            find.byKey(const Key('welcome_coiny_mascot')),
          );
          expect(renderedMascot.width, renderedMascot.height);
          expect(
            find.byKey(const Key('welcome_student_button')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('welcome_teacher_button')),
            findsOneWidget,
          );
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
