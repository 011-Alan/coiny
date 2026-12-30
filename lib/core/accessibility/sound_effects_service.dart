import 'package:flutter/services.dart';

/// Contract for playing gentle, non-overlapping interface sound effects.
abstract class CoinySoundService {
  Future<void> playClick({required double volume});
}

/// Production sound-effects player backed by native Android `AudioTrack` and
/// native Windows `PlaySoundW` (`coiny/sound` MethodChannel), with anti-overlap
/// cooldown throttling so rapid taps never stack or distort.
class PlatformSoundService implements CoinySoundService {
  PlatformSoundService({
    MethodChannel? channel,
    this.minInterval = const Duration(milliseconds: 90),
  }) : _channel = channel ?? const MethodChannel('coiny/sound');

  final MethodChannel _channel;
  final Duration minInterval;
  DateTime? _lastPlayedAt;

  @override
  Future<void> playClick({required double volume}) async {
    final clamped = volume.clamp(0.0, 1.0);
    if (clamped <= 0.01) return;

    final now = DateTime.now();
    if (_lastPlayedAt != null && now.difference(_lastPlayedAt!) < minInterval) {
      return;
    }
    _lastPlayedAt = now;

    try {
      await _channel.invokeMethod<bool>(
        'playClick',
        <String, dynamic>{'volume': clamped},
      );
    } catch (_) {
      // Safe fallback when running on unsupported host / test bindings.
    }
  }
}
