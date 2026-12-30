import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';
import 'accessibility_controller.dart';
import 'accessible_interactive.dart';

/// Optional Reading Assistance toolbar rendered automatically at the top of
/// screens when [AccessibilitySettings.readingAssistantEnabled] is active.
///
/// Gives students one-click access to Read Page Aloud, Repeat Last Announcement,
/// and Stop Speech without cluttering screens when turned off.
class ReadingAssistantBar extends StatelessWidget {
  const ReadingAssistantBar({
    super.key,
    required this.pageReadAloudText,
  });

  final String pageReadAloudText;

  @override
  Widget build(BuildContext context) {
    final controller = AccessibilityScope.of(context);
    final settings = controller.settings;
    final strings = controller.strings;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasLast = (controller.lastAnnouncement ?? '').isNotEmpty;
    final spacing = AppSpacing.sm * settings.effectiveSpacingScale;

    return Semantics(
      container: true,
      label: strings.readingAssistantTitle,
      child: Container(
        key: const Key('reading_assistant_bar'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer,
          border: Border(
            bottom: BorderSide(
              color: colorScheme.outline,
              width: settings.highContrast ? 2.0 : 1.25,
            ),
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Wrap(
              spacing: spacing,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.record_voice_over_rounded,
                      size: 22 * settings.iconSizeScale,
                      color: colorScheme.tertiary,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        strings.readingAssistantTitle,
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: spacing,
                  runSpacing: AppSpacing.xs,
                  children: [
                    SpeakOnFocusOrHover(
                      elementId: 'reading_bar.read_page',
                      spokenLabel: strings.readPageAloudLabel,
                      child: Semantics(
                        button: true,
                        label: strings.readPageAloudLabel,
                        hint: strings.readPageAloudHint,
                        excludeSemantics: true,
                        child: FilledButton.icon(
                          key: const Key('reading_bar_read_page'),
                          onPressed: () {
                            controller.playClickSound();
                            controller.speakText(pageReadAloudText);
                          },
                          icon: Icon(
                            Icons.play_arrow_rounded,
                            size: 22 * settings.iconSizeScale,
                          ),
                          label: Text(strings.readPageAloudLabel),
                        ),
                      ),
                    ),
                    SpeakOnFocusOrHover(
                      elementId: 'reading_bar.repeat_last',
                      spokenLabel: strings.repeatLastLabel,
                      child: Semantics(
                        button: true,
                        enabled: hasLast,
                        label: strings.repeatLastLabel,
                        hint: strings.repeatLastHint,
                        excludeSemantics: true,
                        child: OutlinedButton.icon(
                          key: const Key('reading_bar_repeat_last'),
                          onPressed: hasLast
                              ? () {
                                  controller.playClickSound();
                                  controller.repeatLastAnnouncement();
                                }
                              : null,
                          icon: Icon(
                            Icons.replay_rounded,
                            size: 20 * settings.iconSizeScale,
                          ),
                          label: Text(strings.repeatLastLabel),
                        ),
                      ),
                    ),
                    SpeakOnFocusOrHover(
                      elementId: 'reading_bar.stop_speech',
                      spokenLabel: strings.stopSpeechLabel,
                      child: Semantics(
                        button: true,
                        label: strings.stopSpeechLabel,
                        hint: strings.stopSpeechHint,
                        excludeSemantics: true,
                        child: OutlinedButton.icon(
                          key: const Key('reading_bar_stop'),
                          onPressed: () {
                            controller.playClickSound();
                            controller.stopSpeaking();
                          },
                          icon: Icon(
                            Icons.stop_circle_outlined,
                            size: 20 * settings.iconSizeScale,
                          ),
                          label: Text(strings.stopSpeechLabel),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
