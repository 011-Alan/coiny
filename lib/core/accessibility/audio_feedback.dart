import 'package:material_ui/material_ui.dart';

import 'accessibility_controller.dart';
import 'accessibility_settings.dart';
import 'sound_effects_service.dart';

/// Centralized audio-feedback helper delegating to [AccessibilityController]'s
/// volume-controlled, non-overlapping click sound service.
class AudioFeedback {
  const AudioFeedback._();

  static final PlatformSoundService _fallbackSoundService =
      PlatformSoundService();

  static Future<void> playForContext(BuildContext context) async {
    final controller = AccessibilityScope.maybeOf(context);
    if (controller != null) {
      await controller.playClickSound();
    }
  }

  static Future<void> onPrimaryAction(
    AccessibilitySettings settings, {
    AccessibilityController? controller,
  }) async {
    if (!settings.soundEffectsEnabled) return;
    if (controller != null) {
      await controller.playClickSound();
      return;
    }
    await _fallbackSoundService.playClick(volume: settings.soundEffectsVolume);
  }
}
