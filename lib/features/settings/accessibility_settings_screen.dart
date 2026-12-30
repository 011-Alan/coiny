import 'package:material_ui/material_ui.dart';

import '../../core/accessibility/accessibility_controller.dart';
import '../../core/accessibility/accessibility_settings.dart';
import '../../core/accessibility/accessible_interactive.dart';
import '../../core/accessibility/speech_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/layout/responsive_scaffold.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/coiny_mascot.dart';
import '../welcome/widgets/language_selector.dart';
import 'widgets/accessibility_setting_widgets.dart';

/// Comprehensive, student-customizable Accessibility Settings screen for Coiny.
///
/// Covers Visual Accessibility (color/contrast themes, contrast enhancement,
/// distraction reduction, in-app brightness comfort), independent Text
/// Customization, Interface Scaling, Speech & Audio Accessibility (TTS,
/// Hover/Focus-to-Speak, English/Tamil language & voice selection with preview,
/// speech speed), Sound Effects (toggle + volume), Reduced Motion, Reading
/// Assistant, Simplified Interface, and confirmation-guarded Reset to Defaults.
class AccessibilitySettingsScreen extends StatefulWidget {
  const AccessibilitySettingsScreen({super.key});

  @override
  State<AccessibilitySettingsScreen> createState() =>
      _AccessibilitySettingsScreenState();
}

class _AccessibilitySettingsScreenState
    extends State<AccessibilitySettingsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = AccessibilityScope.maybeOf(context);
      if (controller != null && !controller.voicesLoaded) {
        controller.refreshVoices();
      }
    });
  }

  void _handleBack(BuildContext context) {
    AccessibilityScope.of(context).playClickSound();
    Navigator.of(context).maybePop();
  }

  Future<void> _confirmAndReset(BuildContext context) async {
    final controller = AccessibilityScope.of(context);
    final strings = controller.strings;
    controller.playClickSound();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          scrollable: true,
          title: Semantics(
            header: true,
            child: Text(strings.resetDialogTitle),
          ),
          content: Text(strings.resetDialogMessage),
          actions: [
            OutlinedButton(
              key: const Key('reset_dialog_cancel'),
              onPressed: () {
                controller.playClickSound();
                Navigator.of(dialogContext).pop(false);
              },
              child: Text(strings.cancelLabel),
            ),
            FilledButton(
              key: const Key('reset_dialog_confirm'),
              onPressed: () {
                controller.playClickSound();
                Navigator.of(dialogContext).pop(true);
              },
              child: Text(strings.confirmResetLabel),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      controller.resetAccessibilityDefaults();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AccessibilityScope.of(context);
    final settings = controller.settings;
    final strings = controller.strings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final gapMd = AppSpacing.md * settings.effectiveSpacingScale;
    final gapLg = AppSpacing.lg * settings.effectiveSpacingScale;
    final matchingVoices = controller.voicesForLanguage(settings.language);
    final hasLastAnnouncement = (controller.lastAnnouncement ?? '').isNotEmpty;

    final String? speechStatusNotice = switch (controller.lastSpeechStatus) {
      SpeechStatus.noVoiceForLanguage => strings.noVoicesForLanguageNotice,
      SpeechStatus.usedFallbackVoice => strings.fallbackVoiceNotice,
      SpeechStatus.engineUnavailable => strings.speechEngineUnavailableNotice,
      SpeechStatus.ok =>
        controller.voicesLoaded && matchingVoices.isEmpty
            ? strings.noVoicesForLanguageNotice
            : null,
    };

    return ResponsiveScaffold(
      maxContentWidth: AppConstants.wideContentMaxWidth,
      enableEscapeToPop: true,
      pageReadAloudText:
          '${strings.accessibilityScreenTitle}. ${strings.accessibilityIntro}',
      appBar: AppBar(
        leading: SpeakOnFocusOrHover(
          elementId: 'a11y.appbar_back',
          spokenLabel: strings.backButtonLabel,
          child: Semantics(
            button: true,
            label: strings.backButtonLabel,
            hint: strings.genericBackButtonHint,
            excludeSemantics: true,
            child: IconButton(
              tooltip: strings.backButtonLabel,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => _handleBack(context),
            ),
          ),
        ),
        title: Semantics(
          header: true,
          child: Text(strings.accessibilityScreenTitle),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Intro & active profile personalization card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const CoinyMascot(
                        key: Key('accessibility_coiny_mascot'),
                        size: CoinyMascotSize.small,
                        showFrame: false,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.accessibilityIntro,
                              style: theme.textTheme.bodyLarge,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Container(
                              key: const Key('accessibility_profile_badge'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xxs,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusPill,
                                ),
                                border: Border.all(
                                  color: colorScheme.outline,
                                  width: settings.highContrast ? 2.0 : 1.0,
                                ),
                              ),
                              child: Text(
                                controller.activeStudentName != null
                                    ? strings.personalizingForProfile(
                                        controller.activeStudentName!,
                                      )
                                    : strings.defaultDeviceProfileNote,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: gapMd),
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        strings.sectionLanguageTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                      const LanguageSelector(scanOrderStart: 1.0),
                    ],
                  ),
                ],
              ),
            ),
          ),

          SizedBox(height: gapLg),

          // =================================================================
          // SECTION 1: VISUAL ACCESSIBILITY
          // =================================================================
          AccessibilitySectionHeader(
            icon: Icons.palette_rounded,
            title: strings.sectionVisualTitle,
            swatch: AppColors.goldSwatch,
          ),
          SizedBox(height: gapMd),

          AccessibilityChoiceCard<ContrastThemeMode>(
            icon: Icons.contrast_rounded,
            title: strings.colorThemeTitle,
            description: strings.colorThemeDescription,
            selectedValue: settings.contrastMode,
            options: [
              for (final mode in ContrastThemeMode.values)
                ChoiceOption<ContrastThemeMode>(
                  value: mode,
                  label: strings.contrastModeLabel(mode),
                  buttonKey: Key('contrast_mode_${mode.name}'),
                ),
            ],
            onSelected: controller.setContrastMode,
          ),

          SizedBox(height: gapMd),

          AccessibilityToggleCard(
            tileKey: const Key('setting_enhanced_contrast'),
            icon: Icons.tonality_rounded,
            title: strings.enhancedContrastTitle,
            description: strings.enhancedContrastDescription,
            value: settings.enhancedContrast,
            onChanged: (value) {
              controller.playClickSound();
              controller.setEnhancedContrast(value);
            },
          ),

          SizedBox(height: gapMd),

          AccessibilityToggleCard(
            tileKey: const Key('setting_reduce_distractions'),
            icon: Icons.filter_b_and_w_rounded,
            title: strings.reduceDistractionsTitle,
            description: strings.reduceDistractionsDescription,
            value: settings.reduceVisualDistractions,
            onChanged: (value) {
              controller.playClickSound();
              controller.setReduceVisualDistractions(value);
            },
          ),

          SizedBox(height: gapMd),

          AccessibilityChoiceCard<double>(
            icon: Icons.brightness_6_rounded,
            title: strings.brightnessTitle,
            description: strings.brightnessDescription,
            footerNote: strings.brightnessLimitationNote,
            selectedValue: settings.brightnessLevel,
            options: [
              for (final level in AppConstants.brightnessOptions)
                ChoiceOption<double>(
                  value: level,
                  label: strings.brightnessOptionLabel(level),
                  buttonKey: Key('brightness_${(level * 100).round()}'),
                ),
            ],
            onSelected: controller.setBrightnessLevel,
          ),

          SizedBox(height: gapLg),

          // =================================================================
          // SECTION 2: TEXT CUSTOMIZATION
          // =================================================================
          AccessibilitySectionHeader(
            icon: Icons.text_fields_rounded,
            title: strings.sectionTextTitle,
            swatch: AppColors.peachSwatch,
          ),
          SizedBox(height: gapMd),

          AccessibilityChoiceCard<TextSizeLevel>(
            icon: Icons.format_size_rounded,
            title: strings.textSizeTitle,
            description: strings.textSizeDescription,
            selectedValue: settings.textSize,
            options: [
              for (final level in TextSizeLevel.values)
                ChoiceOption<TextSizeLevel>(
                  value: level,
                  label: strings.textSizeLevelLabel(level),
                  buttonKey: Key('text_size_${level.name}'),
                ),
            ],
            onSelected: controller.setTextSize,
          ),

          SizedBox(height: gapMd),

          AccessibilityChoiceCard<double>(
            icon: Icons.title_rounded,
            title: strings.headingSizeTitle,
            description: strings.headingSizeDescription,
            selectedValue: settings.headingScaleFactor,
            options: [
              for (int i = 0; i < AppConstants.headingScaleOptions.length; i++)
                ChoiceOption<double>(
                  value: AppConstants.headingScaleOptions[i],
                  label: strings.threeStepScaleLabel(i),
                  buttonKey: Key('heading_scale_$i'),
                ),
            ],
            onSelected: controller.setHeadingScaleFactor,
          ),

          SizedBox(height: gapMd),

          AccessibilityChoiceCard<double>(
            icon: Icons.smart_button_rounded,
            title: strings.buttonLabelSizeTitle,
            description: strings.buttonLabelSizeDescription,
            selectedValue: settings.buttonLabelScaleFactor,
            options: [
              for (
                int i = 0;
                i < AppConstants.buttonLabelScaleOptions.length;
                i++
              )
                ChoiceOption<double>(
                  value: AppConstants.buttonLabelScaleOptions[i],
                  label: strings.threeStepScaleLabel(i),
                  buttonKey: Key('button_label_scale_$i'),
                ),
            ],
            onSelected: controller.setButtonLabelScaleFactor,
          ),

          SizedBox(height: gapMd),

          AccessibilityChoiceCard<double>(
            icon: Icons.format_line_spacing_rounded,
            title: strings.lineSpacingTitle,
            description: strings.lineSpacingDescription,
            selectedValue: settings.lineSpacingFactor,
            options: [
              for (int i = 0; i < AppConstants.lineSpacingOptions.length; i++)
                ChoiceOption<double>(
                  value: AppConstants.lineSpacingOptions[i],
                  label: strings.threeStepScaleLabel(i, spacing: true),
                  buttonKey: Key('line_spacing_$i'),
                ),
            ],
            onSelected: controller.setLineSpacingFactor,
          ),

          SizedBox(height: gapMd),

          AccessibilityChoiceCard<double>(
            icon: Icons.space_bar_rounded,
            title: strings.letterSpacingTitle,
            description: strings.letterSpacingDescription,
            selectedValue: settings.letterSpacingExtra,
            options: [
              for (int i = 0; i < AppConstants.letterSpacingOptions.length; i++)
                ChoiceOption<double>(
                  value: AppConstants.letterSpacingOptions[i],
                  label: strings.threeStepScaleLabel(i, spacing: true),
                  buttonKey: Key('letter_spacing_$i'),
                ),
            ],
            onSelected: controller.setLetterSpacingExtra,
          ),

          SizedBox(height: gapLg),

          // =================================================================
          // SECTION 3: INTERFACE SCALING
          // =================================================================
          AccessibilitySectionHeader(
            icon: Icons.aspect_ratio_rounded,
            title: strings.sectionInterfaceScalingTitle,
            swatch: AppColors.mintSwatch,
          ),
          SizedBox(height: gapMd),

          AccessibilityChoiceCard<double>(
            icon: Icons.touch_app_rounded,
            title: strings.buttonSizeTitle,
            description: strings.buttonSizeDescription,
            selectedValue: settings.buttonSizeScale,
            options: [
              for (
                int i = 0;
                i < AppConstants.buttonSizeScaleOptions.length;
                i++
              )
                ChoiceOption<double>(
                  value: AppConstants.buttonSizeScaleOptions[i],
                  label: strings.threeStepScaleLabel(i),
                  buttonKey: Key('button_size_$i'),
                ),
            ],
            onSelected: controller.setButtonSizeScale,
          ),

          SizedBox(height: gapMd),

          AccessibilityChoiceCard<double>(
            icon: Icons.dashboard_rounded,
            title: strings.cardSizeTitle,
            description: strings.cardSizeDescription,
            selectedValue: settings.cardSizeScale,
            options: [
              for (int i = 0; i < AppConstants.cardSizeScaleOptions.length; i++)
                ChoiceOption<double>(
                  value: AppConstants.cardSizeScaleOptions[i],
                  label: strings.threeStepScaleLabel(i),
                  buttonKey: Key('card_size_$i'),
                ),
            ],
            onSelected: controller.setCardSizeScale,
          ),

          SizedBox(height: gapMd),

          AccessibilityChoiceCard<double>(
            icon: Icons.interests_rounded,
            title: strings.iconSizeTitle,
            description: strings.iconSizeDescription,
            selectedValue: settings.iconSizeScale,
            options: [
              for (int i = 0; i < AppConstants.iconSizeScaleOptions.length; i++)
                ChoiceOption<double>(
                  value: AppConstants.iconSizeScaleOptions[i],
                  label: strings.threeStepScaleLabel(i),
                  buttonKey: Key('icon_size_$i'),
                ),
            ],
            onSelected: controller.setIconSizeScale,
          ),

          SizedBox(height: gapMd),

          AccessibilityChoiceCard<double>(
            icon: Icons.view_agenda_rounded,
            title: strings.elementSpacingTitle,
            description: strings.elementSpacingDescription,
            selectedValue: settings.elementSpacingScale,
            options: [
              for (
                int i = 0;
                i < AppConstants.elementSpacingScaleOptions.length;
                i++
              )
                ChoiceOption<double>(
                  value: AppConstants.elementSpacingScaleOptions[i],
                  label: strings.threeStepScaleLabel(i, spacing: true),
                  buttonKey: Key('element_spacing_$i'),
                ),
            ],
            onSelected: controller.setElementSpacingScale,
          ),

          SizedBox(height: gapLg),

          // =================================================================
          // SECTION 4: SPEECH & AUDIO ACCESSIBILITY
          // =================================================================
          AccessibilitySectionHeader(
            icon: Icons.record_voice_over_rounded,
            title: strings.sectionSpeechTitle,
            swatch: AppColors.periwinkleSwatch,
          ),
          SizedBox(height: gapMd),

          AccessibilityToggleCard(
            tileKey: const Key('setting_speech_enabled'),
            icon: Icons.campaign_rounded,
            title: strings.speechEnabledTitle,
            description: strings.speechEnabledDescription,
            value: settings.speechEnabled,
            onChanged: (value) {
              controller.playClickSound();
              controller.setSpeechEnabled(value);
            },
          ),

          SizedBox(height: gapMd),

          AccessibilityToggleCard(
            tileKey: const Key('setting_hover_to_speak'),
            icon: Icons.mouse_rounded,
            title: strings.hoverToSpeakTitle,
            description: strings.hoverToSpeakDescription,
            value: settings.hoverToSpeak,
            onChanged: (value) {
              controller.playClickSound();
              controller.setHoverToSpeak(value);
            },
          ),

          SizedBox(height: gapMd),

          AccessibilityChoiceCard<double>(
            icon: Icons.speed_rounded,
            title: strings.speechSpeedTitle,
            description: strings.speechSpeedDescription,
            selectedValue: settings.speechRate,
            options: [
              for (final rate in AppConstants.speechRateOptions)
                ChoiceOption<double>(
                  value: rate,
                  label: strings.speechSpeedLabel(rate),
                  buttonKey: Key('speech_rate_${(rate * 100).round()}'),
                ),
            ],
            onSelected: controller.setSpeechRate,
            trailingAction: SpeakOnFocusOrHover(
              elementId: 'a11y.preview_speech_speed',
              spokenLabel: strings.previewSpeechLabel,
              child: OutlinedButton.icon(
                key: const Key('preview_speech_button'),
                onPressed: () {
                  controller.playClickSound();
                  controller.speakText(strings.sampleVoicePreviewText);
                },
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(strings.previewSpeechLabel),
              ),
            ),
          ),

          SizedBox(height: gapMd),

          // Voice Selection Card with Preview & Fallback Notice
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.spatial_audio_off_rounded,
                        color: colorScheme.tertiary,
                        size: 26 * settings.iconSizeScale,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            strings.voiceSelectionTitle,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    strings.voiceSelectionDescription,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    key: const Key('refresh_voices_button'),
                    onPressed: () {
                      controller.playClickSound();
                      controller.refreshVoices();
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    label: Text(strings.refreshVoicesLabel),
                  ),
                  if (speechStatusNotice != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      key: const Key('voice_status_notice'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                        border: Border.all(
                          color: colorScheme.outline,
                          width: settings.highContrast ? 2.0 : 1.25,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            color: colorScheme.onPrimaryContainer,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              speechStatusNotice,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  _VoiceOptionTile(
                    tileKey: const Key('voice_option_default'),
                    label: strings.systemDefaultVoiceLabel,
                    subtitle: PlatformSpeechService.languageTagFor(
                      settings.language,
                    ),
                    selected: settings.preferredVoiceForCurrentLanguage == null,
                    onSelect: () {
                      controller.playClickSound();
                      controller.setVoiceForLanguage(settings.language, null);
                    },
                    onPreview: () {
                      controller.playClickSound();
                      controller.speakText(
                        strings.sampleVoicePreviewText,
                        overrideVoiceName: '',
                      );
                    },
                  ),
                  for (final voice in matchingVoices) ...[
                    const SizedBox(height: AppSpacing.sm),
                    _VoiceOptionTile(
                      tileKey: Key('voice_option_${voice.name}'),
                      label: voice.name,
                      subtitle: voice.locale,
                      selected:
                          settings.preferredVoiceForCurrentLanguage ==
                          voice.name,
                      onSelect: () {
                        controller.playClickSound();
                        controller.setVoiceForLanguage(
                          settings.language,
                          voice.name,
                        );
                      },
                      onPreview: () {
                        controller.playClickSound();
                        controller.speakText(
                          strings.sampleVoicePreviewText,
                          overrideVoiceName: voice.name,
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm * settings.effectiveSpacingScale,
                    runSpacing: AppSpacing.sm,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('settings_repeat_last_button'),
                        onPressed: hasLastAnnouncement
                            ? () {
                                controller.playClickSound();
                                controller.repeatLastAnnouncement();
                              }
                            : null,
                        icon: const Icon(Icons.replay_rounded),
                        label: Text(strings.repeatLastLabel),
                      ),
                      OutlinedButton.icon(
                        key: const Key('settings_stop_speech_button'),
                        onPressed: () {
                          controller.playClickSound();
                          controller.stopSpeaking();
                        },
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: Text(strings.stopSpeechLabel),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          SizedBox(height: gapLg),

          // =================================================================
          // SECTION 5: SOUND EFFECTS
          // =================================================================
          AccessibilitySectionHeader(
            icon: Icons.volume_up_rounded,
            title: strings.sectionSoundTitle,
            swatch: AppColors.coralSwatch,
          ),
          SizedBox(height: gapMd),

          AccessibilityToggleCard(
            tileKey: const Key('setting_audio'),
            icon: settings.soundEffectsEnabled
                ? Icons.volume_up_rounded
                : Icons.volume_off_rounded,
            title: strings.soundEffectsTitle,
            description: strings.soundEffectsDescription,
            value: settings.soundEffectsEnabled,
            onChanged: (value) {
              controller.setSoundEffectsEnabled(value);
              if (value) {
                controller.playClickSound();
              }
            },
          ),

          SizedBox(height: gapMd),

          AccessibilityChoiceCard<double>(
            icon: Icons.tune_rounded,
            title: strings.soundVolumeTitle,
            description: strings.soundVolumeDescription,
            selectedValue: settings.soundEffectsVolume,
            options: [
              for (final vol in AppConstants.soundVolumeOptions)
                ChoiceOption<double>(
                  value: vol,
                  label: strings.volumeOptionLabel(vol),
                  buttonKey: Key('sound_volume_${(vol * 100).round()}'),
                ),
            ],
            onSelected: (vol) {
              controller.setSoundEffectsVolume(vol);
              controller.playClickSound(overrideVolume: vol);
            },
            trailingAction: OutlinedButton.icon(
              key: const Key('test_sound_button'),
              onPressed: settings.soundEffectsEnabled
                  ? () => controller.playClickSound()
                  : null,
              icon: const Icon(Icons.music_note_rounded),
              label: Text(strings.testSoundLabel),
            ),
          ),

          SizedBox(height: gapLg),

          // =================================================================
          // SECTION 6: MOTION, READING & SIMPLIFIED INTERFACE
          // =================================================================
          AccessibilitySectionHeader(
            icon: Icons.auto_awesome_rounded,
            title: strings.sectionNavigationComfortTitle,
            swatch: AppColors.lavenderSwatch,
          ),
          SizedBox(height: gapMd),

          AccessibilityToggleCard(
            tileKey: const Key('setting_reduced_motion'),
            icon: Icons.motion_photos_off_rounded,
            title: strings.reducedMotionTitle,
            description: strings.reducedMotionDescription,
            value: settings.reducedMotion,
            onChanged: (value) {
              controller.playClickSound();
              controller.setReducedMotion(value);
            },
          ),

          SizedBox(height: gapMd),

          AccessibilityToggleCard(
            tileKey: const Key('setting_reading_assistant'),
            icon: Icons.chrome_reader_mode_rounded,
            title: strings.readingAssistantTitle,
            description: strings.readingAssistantDescription,
            value: settings.readingAssistantEnabled,
            onChanged: (value) {
              controller.playClickSound();
              controller.setReadingAssistantEnabled(value);
            },
          ),

          SizedBox(height: gapMd),

          AccessibilityToggleCard(
            tileKey: const Key('setting_simplified_interface'),
            icon: Icons.view_quilt_rounded,
            title: strings.simplifiedInterfaceTitle,
            description: strings.simplifiedInterfaceDescription,
            value: settings.simplifiedInterface,
            onChanged: (value) {
              controller.playClickSound();
              controller.setSimplifiedInterface(value);
            },
          ),

          SizedBox(height: gapMd),

          // Keyboard, screen-reader, and pointer guidance banner
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(
                color: colorScheme.outline,
                width: settings.highContrast ? 2 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.keyboard_rounded,
                  size: 22 * settings.iconSizeScale,
                  color: colorScheme.tertiary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    strings.assistiveReadyNote,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: gapLg),

          // Reset (with confirmation) & Back actions
          Wrap(
            spacing: gapMd,
            runSpacing: gapMd,
            alignment: WrapAlignment.spaceBetween,
            children: [
              SpeakOnFocusOrHover(
                elementId: 'a11y.reset_defaults',
                spokenLabel: strings.resetDefaultsLabel,
                child: Semantics(
                  button: true,
                  label: strings.resetDefaultsLabel,
                  hint: strings.resetDefaultsHint,
                  excludeSemantics: true,
                  child: OutlinedButton.icon(
                    key: const Key('accessibility_reset_button'),
                    onPressed: () => _confirmAndReset(context),
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(strings.resetDefaultsLabel),
                  ),
                ),
              ),
              SpeakOnFocusOrHover(
                elementId: 'a11y.back_button',
                spokenLabel: strings.backButtonLabel,
                child: Semantics(
                  button: true,
                  label: strings.backButtonLabel,
                  hint: strings.genericBackButtonHint,
                  excludeSemantics: true,
                  child: FilledButton.icon(
                    key: const Key('accessibility_back_button'),
                    onPressed: () => _handleBack(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: Text(strings.backButtonLabel),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VoiceOptionTile extends StatelessWidget {
  const _VoiceOptionTile({
    required this.tileKey,
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.onSelect,
    required this.onPreview,
  });

  final Key tileKey;
  final String label;
  final String subtitle;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final controller = AccessibilityScope.of(context);
    final settings = controller.settings;
    final strings = controller.strings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: selected
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: selected && !settings.highContrast
              ? AppColors.deepGold
              : colorScheme.outline,
          width: selected ? 2.5 : (settings.highContrast ? 2.0 : 1.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: selected
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: selected
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              OutlinedButton.icon(
                key: Key('preview_${tileKey.toString()}'),
                onPressed: onPreview,
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: Text(strings.previewVoiceButtonLabel),
              ),
              FilledButton(
                key: tileKey,
                onPressed: onSelect,
                child: Text(
                  selected ? strings.selectedVoiceBadge : strings.onLabel,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
