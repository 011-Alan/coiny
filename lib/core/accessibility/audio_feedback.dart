import 'package:flutter/services.dart';

import 'accessibility_settings.dart';

/// Lightweight audio-preference helper for interactive controls.
///
/// Plays a gentle system click sound when audio is enabled. Future milestones
/// can extend this single entry point for spoken prompts (TTS) and gentle
/// reward sounds without changing UI widgets.
class AudioFeedback {
  const AudioFeedback._();

  static Future<void> onPrimaryAction(AccessibilitySettings settings) async {
    if (!settings.audioEnabled) return;
    await SystemSound.play(SystemSoundType.click);
  }
}
