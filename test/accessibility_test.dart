import 'dart:io';

import 'package:coiny/app/coiny_app.dart';
import 'package:coiny/core/accessibility/accessibility_controller.dart';
import 'package:coiny/core/accessibility/accessibility_settings.dart';
import 'package:coiny/core/accessibility/accessibility_storage.dart';
import 'package:coiny/core/accessibility/sound_effects_service.dart';
import 'package:coiny/core/accessibility/speech_service.dart';
import 'package:coiny/core/constants/app_strings.dart';
import 'package:coiny/core/theme/app_colors.dart';
import 'package:coiny/features/student/state/student_session_controller.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _RecordedSpeechCall {
  const _RecordedSpeechCall({
    required this.text,
    required this.language,
    required this.speechRate,
    required this.preferredVoiceName,
  });

  final String text;
  final AppLanguage language;
  final double speechRate;
  final String? preferredVoiceName;
}

class _FakeSpeechService implements CoinySpeechService {
  _FakeSpeechService({
    List<SpeechVoice>? voices,
  }) : voices =
           voices ??
           const <SpeechVoice>[
             SpeechVoice(
               name: 'Microsoft David Desktop',
               locale: 'en-US',
               displayLabel: 'Microsoft David Desktop (en-US)',
             ),
             SpeechVoice(
               name: 'Microsoft Zira Desktop',
               locale: 'en-US',
               displayLabel: 'Microsoft Zira Desktop (en-US)',
             ),
             SpeechVoice(
               name: 'Microsoft Valluvar',
               locale: 'ta-IN',
               displayLabel: 'Microsoft Valluvar (ta-IN)',
             ),
           ];

  final List<SpeechVoice> voices;
  final List<_RecordedSpeechCall> spokenCalls = <_RecordedSpeechCall>[];
  int stopCount = 0;

  @override
  Future<List<SpeechVoice>> getAvailableVoices() async => voices;

  @override
  Future<SpeechResult> speak({
    required String text,
    required AppLanguage language,
    required double speechRate,
    String? preferredVoiceName,
  }) async {
    final matching = voices.where((v) => v.matchesLanguage(language)).toList();
    if (matching.isEmpty) {
      return const SpeechResult(
        spoken: false,
        status: SpeechStatus.noVoiceForLanguage,
      );
    }
    final usedFallback =
        preferredVoiceName != null &&
        preferredVoiceName.isNotEmpty &&
        matching.every((v) => v.name != preferredVoiceName);

    spokenCalls.add(
      _RecordedSpeechCall(
        text: text,
        language: language,
        speechRate: speechRate,
        preferredVoiceName: preferredVoiceName,
      ),
    );
    return SpeechResult(
      spoken: true,
      status: usedFallback ? SpeechStatus.usedFallbackVoice : SpeechStatus.ok,
    );
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }
}

class _FakeSoundService implements CoinySoundService {
  final List<double> playedVolumes = <double>[];

  @override
  Future<void> playClick({required double volume}) async {
    playedVolumes.add(volume);
  }
}

void main() {
  group('Comprehensive Accessibility Settings module', () {
    testWidgets(
      '1 & 2: Visual accessibility (Standard, High-Contrast Light, High-Contrast Dark, Extra Contrast, Brightness overlay, Text & Interface scaling) applies across screens',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final controller = AccessibilityController(
          storage: InMemoryAccessibilityStorage(),
          speechService: _FakeSpeechService(),
          soundService: _FakeSoundService(),
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          CoinyApp(controller: controller, autoInitialize: false),
        );

        await tester.tap(find.byKey(const Key('welcome_accessibility_button')));
        await tester.pumpAndSettle();

        // Enable High-Contrast Dark theme + Extra Contrast + Brightness 70% + Extra Large Text + Large Buttons.
        await tester.ensureVisible(
          find.byKey(const Key('contrast_mode_highContrastDark')),
        );
        await tester.tap(
          find.byKey(const Key('contrast_mode_highContrastDark')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('setting_enhanced_contrast')),
        );
        await tester.tap(find.byKey(const Key('setting_enhanced_contrast')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('brightness_70')));
        await tester.tap(find.byKey(const Key('brightness_70')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('text_size_extraLarge')),
        );
        await tester.tap(find.byKey(const Key('text_size_extraLarge')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('heading_scale_2')));
        await tester.tap(find.byKey(const Key('heading_scale_2')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('button_size_2')));
        await tester.tap(find.byKey(const Key('button_size_2')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('in_app_brightness_overlay')),
          findsOneWidget,
        );

        // Return to Welcome and verify dark high-contrast + text scaling propagate.
        await tester.ensureVisible(
          find.byKey(const Key('accessibility_back_button')),
        );
        await tester.tap(find.byKey(const Key('accessibility_back_button')));
        await tester.pumpAndSettle();

        final welcomeCtx = tester.element(
          find.byKey(const Key('welcome_student_button')),
        );
        expect(Theme.of(welcomeCtx).brightness, Brightness.dark);
        expect(
          Theme.of(welcomeCtx).colorScheme.surface,
          AppColors.hcDarkBackground,
        );
        expect(
          MediaQuery.textScalerOf(welcomeCtx).scale(1.0),
          TextSizeLevel.extraLarge.factor,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '3 & 4: Hover-to-Speak announces on mouse hover without stationary repeats, supports keyboard focus, and Reading Assistant reads/repeats/stops',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeSpeech = _FakeSpeechService();
        final session = StudentSessionController();
        final controller = AccessibilityController(
          storage: InMemoryAccessibilityStorage(),
          speechService: fakeSpeech,
          soundService: _FakeSoundService(),
        );
        addTearDown(() {
          controller.dispose();
          session.dispose();
        });

        await tester.pumpWidget(
          CoinyApp(
            controller: controller,
            studentSessionController: session,
            autoInitialize: false,
          ),
        );

        // Enter Student 1 Home and enable Hover-to-Speak + Reading Assistant.
        await tester.tap(find.byKey(const Key('welcome_student_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('profile_card_student_1')));
        await tester.pumpAndSettle();

        controller.setHoverToSpeak(true);
        controller.setReadingAssistantEnabled(true);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('reading_assistant_bar')), findsOneWidget);

        // Hover mouse over Learning -> announces "Learning" once even on minor stationary moves.
        final mouse = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);

        final learningCenter = tester.getCenter(
          find.byKey(const Key('student_home_learning')),
        );
        await mouse.moveTo(learningCenter);
        await tester.pump();
        await mouse.moveTo(learningCenter + const Offset(4, 2));
        await tester.pump();

        expect(fakeSpeech.spokenCalls.length, 1);
        expect(fakeSpeech.spokenCalls.last.text, 'Learning');
        expect(fakeSpeech.spokenCalls.last.language, AppLanguage.english);

        // Move pointer to Practice -> announces "Practice".
        final practiceCenter = tester.getCenter(
          find.byKey(const Key('student_home_practice')),
        );
        await mouse.moveTo(practiceCenter);
        await tester.pump();
        expect(fakeSpeech.spokenCalls.length, 2);
        expect(fakeSpeech.spokenCalls.last.text, 'Practice');

        // Move pointer to Virtual Wallet -> announces "Virtual Wallet".
        final walletCenter = tester.getCenter(
          find.byKey(const Key('student_home_wallet')),
        );
        await mouse.moveTo(walletCenter);
        await tester.pump();
        expect(fakeSpeech.spokenCalls.length, 3);
        expect(fakeSpeech.spokenCalls.last.text, 'Virtual Wallet');

        // Move pointer away and verify Tab keyboard focus also triggers speech cleanly.
        await mouse.moveTo(const Offset(5, 5));
        await tester.pump();
        final countBeforeTab = fakeSpeech.spokenCalls.length;
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(fakeSpeech.spokenCalls.length, greaterThan(countBeforeTab));

        // Reading Assistant: Read Page, Repeat Last, Stop.
        await tester.tap(find.byKey(const Key('reading_bar_read_page')));
        await tester.pump();
        expect(fakeSpeech.spokenCalls.last.text, contains('Hello, Student 1!'));

        final readPageText = fakeSpeech.spokenCalls.last.text;
        await tester.tap(find.byKey(const Key('reading_bar_repeat_last')));
        await tester.pump();
        expect(fakeSpeech.spokenCalls.last.text, readPageText);

        await tester.tap(find.byKey(const Key('reading_bar_stop')));
        await tester.pump();
        expect(fakeSpeech.stopCount, greaterThan(0));
      },
    );

    testWidgets(
      '5 & 6: Tamil language localization, Tamil voice selection, speech speed preview, and missing-voice notice',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeSpeech = _FakeSpeechService();
        final controller = AccessibilityController(
          storage: InMemoryAccessibilityStorage(),
          speechService: fakeSpeech,
          soundService: _FakeSoundService(),
        );
        addTearDown(controller.dispose);
        await controller.initialize();

        await tester.pumpWidget(
          CoinyApp(controller: controller, autoInitialize: false),
        );

        await tester.tap(find.byKey(const Key('welcome_accessibility_button')));
        await tester.pumpAndSettle();

        // Switch language to Tamil inside Accessibility Settings -> immediate UI update.
        await tester.tap(find.byKey(const Key('language_ta')));
        await tester.pumpAndSettle();
        expect(
          find.text(AppStrings.tamil.accessibilityScreenTitle),
          findsOneWidget,
        );
        expect(find.text(AppStrings.tamil.sectionVisualTitle), findsOneWidget);
        expect(find.text(AppStrings.tamil.sectionSpeechTitle), findsOneWidget);

        // Select Slow speech speed (65%) and select Tamil voice "Microsoft Valluvar".
        await tester.ensureVisible(find.byKey(const Key('speech_rate_65')));
        await tester.tap(find.byKey(const Key('speech_rate_65')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('voice_option_Microsoft Valluvar')),
        );
        await tester.tap(
          find.byKey(const Key('voice_option_Microsoft Valluvar')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('preview_speech_button')),
        );
        await tester.tap(find.byKey(const Key('preview_speech_button')));
        await tester.pumpAndSettle();

        expect(fakeSpeech.spokenCalls, isNotEmpty);
        final lastCall = fakeSpeech.spokenCalls.last;
        expect(lastCall.language, AppLanguage.tamil);
        expect(lastCall.speechRate, 0.65);
        expect(lastCall.preferredVoiceName, 'Microsoft Valluvar');
        expect(lastCall.text, AppStrings.tamil.sampleVoicePreviewText);

        // Verify clear notice when a device lacks Tamil voices (never speaks Tamil with English voice).
        final englishOnlySpeech = _FakeSpeechService(
          voices: const <SpeechVoice>[
            SpeechVoice(
              name: 'Microsoft David Desktop',
              locale: 'en-US',
              displayLabel: 'Microsoft David Desktop (en-US)',
            ),
          ],
        );
        final noTamilController = AccessibilityController(
          storage: InMemoryAccessibilityStorage(),
          speechService: englishOnlySpeech,
          soundService: _FakeSoundService(),
        );
        addTearDown(noTamilController.dispose);
        await noTamilController.initialize();
        noTamilController.setLanguage(AppLanguage.tamil);
        final result = await noTamilController.speakText('வணக்கம்');
        expect(result.spoken, isFalse);
        expect(result.status, SpeechStatus.noVoiceForLanguage);
        expect(englishOnlySpeech.spokenCalls, isEmpty);
      },
    );

    testWidgets(
      '7: Sound effects play at configured volume when enabled and stay silent when disabled',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeSound = _FakeSoundService();
        final controller = AccessibilityController(
          storage: InMemoryAccessibilityStorage(),
          speechService: _FakeSpeechService(),
          soundService: fakeSound,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          CoinyApp(controller: controller, autoInitialize: false),
        );

        await tester.tap(find.byKey(const Key('welcome_accessibility_button')));
        await tester.pumpAndSettle();
        expect(fakeSound.playedVolumes, isNotEmpty);

        // Set volume to 75% and press Test Click Sound.
        await tester.ensureVisible(find.byKey(const Key('sound_volume_75')));
        await tester.tap(find.byKey(const Key('sound_volume_75')));
        await tester.pumpAndSettle();
        expect(fakeSound.playedVolumes.last, 0.75);

        // Disable sound effects and tap multiple buttons -> zero new sounds played.
        await tester.ensureVisible(find.byKey(const Key('setting_audio')));
        await tester.tap(find.byKey(const Key('setting_audio')));
        await tester.pumpAndSettle();
        expect(controller.settings.soundEffectsEnabled, isFalse);

        final countAfterDisable = fakeSound.playedVolumes.length;
        await tester.ensureVisible(
          find.byKey(const Key('accessibility_back_button')),
        );
        await tester.tap(find.byKey(const Key('accessibility_back_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('welcome_student_button')));
        await tester.pumpAndSettle();

        expect(fakeSound.playedVolumes.length, countAfterDisable);
      },
    );

    testWidgets(
      '8: Switching student profiles loads independent preferences cleanly',
      (WidgetTester tester) async {
        final storage = InMemoryAccessibilityStorage();
        final controller = AccessibilityController(
          storage: storage,
          speechService: _FakeSpeechService(),
          soundService: _FakeSoundService(),
        );
        final session = StudentSessionController();
        addTearDown(() {
          controller.dispose();
          session.dispose();
        });
        await controller.initialize();

        await tester.pumpWidget(
          CoinyApp(
            controller: controller,
            studentSessionController: session,
            autoInitialize: false,
          ),
        );

        // Select Student 1 and personalize heavily.
        session.selectStudent(session.profiles[0]);
        await tester.pumpAndSettle();
        controller.setTextSize(TextSizeLevel.extraLarge);
        controller.setContrastMode(ContrastThemeMode.highContrastDark);
        controller.setLanguage(AppLanguage.tamil);
        controller.setSpeechEnabled(true);
        controller.setSpeechRate(0.65);
        controller.setSoundEffectsEnabled(false);
        await tester.pumpAndSettle();

        // Switch to Student 2 -> gets independent defaults, then customize differently.
        session.selectStudent(session.profiles[1]);
        await tester.pumpAndSettle();
        expect(controller.settings.textSize, TextSizeLevel.medium);
        expect(controller.settings.contrastMode, ContrastThemeMode.standard);
        expect(controller.settings.soundEffectsEnabled, isTrue);

        controller.setLanguage(AppLanguage.english);
        controller.setTextSize(TextSizeLevel.small);
        controller.setSimplifiedInterface(true);
        await tester.pumpAndSettle();

        // Switch back to Student 1 -> Student 1 settings restore immediately.
        session.selectStudent(session.profiles[0]);
        await tester.pumpAndSettle();
        expect(controller.settings.textSize, TextSizeLevel.extraLarge);
        expect(
          controller.settings.contrastMode,
          ContrastThemeMode.highContrastDark,
        );
        expect(controller.settings.language, AppLanguage.tamil);
        expect(controller.settings.speechRate, 0.65);
        expect(controller.settings.soundEffectsEnabled, isFalse);
      },
    );

    test(
      '9: Per-student preferences persist to local JSON storage across app restarts',
      () async {
        final tempDir = Directory.systemTemp.createTempSync('coiny_a11y_test_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final storageFile = File(
          '${tempDir.path}${Platform.pathSeparator}accessibility_profiles.json',
        );

        // First app session writes independent settings for Student 1 & Student 2.
        final storage1 = LocalAccessibilityStorage(
          desktopFileOverride: storageFile,
        );
        final controller1 = AccessibilityController(
          storage: storage1,
          speechService: _FakeSpeechService(),
          soundService: _FakeSoundService(),
        );
        addTearDown(controller1.dispose);
        await controller1.initialize();

        controller1.activateProfile(
          studentId: 'student_1',
          studentName: 'Student 1',
        );
        controller1.setTextSize(TextSizeLevel.extraLarge);
        controller1.setContrastMode(ContrastThemeMode.highContrastDark);
        controller1.setLanguage(AppLanguage.tamil);
        controller1.setSpeechEnabled(true);
        controller1.setSpeechRate(0.65);
        controller1.setVoiceForLanguage(
          AppLanguage.tamil,
          'Microsoft Valluvar',
        );
        controller1.setSoundEffectsEnabled(false);

        controller1.activateProfile(
          studentId: 'student_2',
          studentName: 'Student 2',
        );
        controller1.setLanguage(AppLanguage.english);
        controller1.setTextSize(TextSizeLevel.small);
        controller1.setSimplifiedInterface(true);

        // Flush serialized local disk saves cleanly before simulated restart.
        await controller1.flushPendingSaves();
        expect(storageFile.existsSync(), isTrue);

        // Simulated full app restart with a brand-new controller & storage instance.
        final storage2 = LocalAccessibilityStorage(
          desktopFileOverride: storageFile,
        );
        final controller2 = AccessibilityController(
          storage: storage2,
          speechService: _FakeSpeechService(),
          soundService: _FakeSoundService(),
        );
        addTearDown(controller2.dispose);
        await controller2.initialize();

        controller2.activateProfile(
          studentId: 'student_1',
          studentName: 'Student 1',
        );
        expect(controller2.settings.textSize, TextSizeLevel.extraLarge);
        expect(
          controller2.settings.contrastMode,
          ContrastThemeMode.highContrastDark,
        );
        expect(controller2.settings.language, AppLanguage.tamil);
        expect(controller2.settings.speechRate, 0.65);
        expect(controller2.settings.tamilVoiceName, 'Microsoft Valluvar');
        expect(controller2.settings.soundEffectsEnabled, isFalse);

        controller2.activateProfile(
          studentId: 'student_2',
          studentName: 'Student 2',
        );
        expect(controller2.settings.textSize, TextSizeLevel.small);
        expect(controller2.settings.language, AppLanguage.english);
        expect(controller2.settings.simplifiedInterface, isTrue);
        expect(controller2.settings.soundEffectsEnabled, isTrue);
      },
    );

    testWidgets(
      '10: Simultaneous combined accessibility settings render cleanly without overflow and Reset requires confirmation',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final controller = AccessibilityController(
          initialSettings: const AccessibilitySettings(
            contrastMode: ContrastThemeMode.highContrastDark,
            enhancedContrast: true,
            reduceVisualDistractions: true,
            brightnessLevel: 0.70,
            textSize: TextSizeLevel.extraLarge,
            headingScaleFactor: 1.30,
            buttonLabelScaleFactor: 1.30,
            lineSpacingFactor: 1.4,
            letterSpacingExtra: 1.4,
            buttonSizeScale: 1.30,
            cardSizeScale: 1.25,
            iconSizeScale: 1.30,
            elementSpacingScale: 1.50,
            speechEnabled: true,
            hoverToSpeak: true,
            reducedMotion: true,
            readingAssistantEnabled: true,
            simplifiedInterface: true,
          ),
          storage: InMemoryAccessibilityStorage(),
          speechService: _FakeSpeechService(),
          soundService: _FakeSoundService(),
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          CoinyApp(controller: controller, autoInitialize: false),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Open Accessibility Settings, test Cancel on reset dialog -> settings remain.
        await tester.ensureVisible(
          find.byKey(const Key('welcome_accessibility_button')),
        );
        await tester.tap(find.byKey(const Key('welcome_accessibility_button')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.scrollUntilVisible(
          find.byKey(const Key('accessibility_reset_button')),
          400,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('accessibility_reset_button')));
        await tester.pumpAndSettle();
        expect(
          find.text(AppStrings.english.resetDialogTitle),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('reset_dialog_cancel')),
        );
        await tester.tap(find.byKey(const Key('reset_dialog_cancel')));
        await tester.pumpAndSettle();
        expect(controller.settings.simplifiedInterface, isTrue);
        expect(controller.settings.textSize, TextSizeLevel.extraLarge);

        // Confirm reset -> restores defaults cleanly.
        await tester.tap(find.byKey(const Key('accessibility_reset_button')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('reset_dialog_confirm')),
        );
        await tester.tap(find.byKey(const Key('reset_dialog_confirm')));
        await tester.pumpAndSettle();
        expect(controller.settings.simplifiedInterface, isFalse);
        expect(controller.settings.textSize, TextSizeLevel.medium);
        expect(controller.settings.contrastMode, ContrastThemeMode.standard);
      },
    );
  });
}
