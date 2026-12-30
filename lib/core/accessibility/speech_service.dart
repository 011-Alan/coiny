import 'package:flutter/services.dart';

import '../constants/app_strings.dart';

/// Represents a speech synthesis voice available on the user's device.
class SpeechVoice {
  const SpeechVoice({
    required this.name,
    required this.locale,
    required this.displayLabel,
  });

  final String name;
  final String locale;
  final String displayLabel;

  String get languageCode {
    final lower = locale.toLowerCase();
    final sepIndex = lower.indexOf(RegExp(r'[-_]'));
    return sepIndex == -1 ? lower : lower.substring(0, sepIndex);
  }

  bool matchesLanguage(AppLanguage language) => languageCode == language.code;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SpeechVoice && other.name == name && other.locale == locale;
  }

  @override
  int get hashCode => Object.hash(name, locale);
}

/// Outcome of a speech synthesis request, used to communicate voice fallbacks
/// or missing language voice packs clearly to the user.
enum SpeechStatus {
  ok,
  usedFallbackVoice,
  noVoiceForLanguage,
  engineUnavailable,
}

class SpeechResult {
  const SpeechResult({
    required this.spoken,
    required this.status,
  });

  final bool spoken;
  final SpeechStatus status;
}

/// Cross-platform text-to-speech service contract.
abstract class CoinySpeechService {
  Future<List<SpeechVoice>> getAvailableVoices();

  Future<SpeechResult> speak({
    required String text,
    required AppLanguage language,
    required double speechRate,
    String? preferredVoiceName,
  });

  Future<void> stop();
}

/// Production speech service communicating with native Android `TextToSpeech`
/// and native Windows SAPI `ISpVoice` via the `coiny/speech` MethodChannel.
class PlatformSpeechService implements CoinySpeechService {
  PlatformSpeechService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('coiny/speech');

  final MethodChannel _channel;

  static String languageTagFor(AppLanguage language) => switch (language) {
    AppLanguage.english => 'en-US',
    AppLanguage.tamil => 'ta-IN',
  };

  @override
  Future<List<SpeechVoice>> getAvailableVoices() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('getVoices');
      if (raw == null) return const <SpeechVoice>[];
      final voices = <SpeechVoice>[];
      for (final item in raw) {
        if (item is Map) {
          final name = item['name']?.toString() ?? '';
          final locale = item['locale']?.toString() ?? '';
          final displayLabel =
              item['displayLabel']?.toString() ?? '$name ($locale)';
          if (name.isNotEmpty && locale.isNotEmpty) {
            voices.add(
              SpeechVoice(
                name: name,
                locale: locale,
                displayLabel: displayLabel,
              ),
            );
          }
        }
      }
      return voices;
    } catch (_) {
      return const <SpeechVoice>[];
    }
  }

  @override
  Future<SpeechResult> speak({
    required String text,
    required AppLanguage language,
    required double speechRate,
    String? preferredVoiceName,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const SpeechResult(spoken: false, status: SpeechStatus.ok);
    }
    try {
      final response = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'speak',
        <String, dynamic>{
          'text': trimmed,
          'languageTag': languageTagFor(language),
          'voiceName': preferredVoiceName ?? '',
          'speechRate': speechRate,
        },
      );
      if (response == null) {
        return const SpeechResult(
          spoken: false,
          status: SpeechStatus.engineUnavailable,
        );
      }
      final spoken = response['spoken'] == true;
      final usedFallback = response['usedFallback'] == true;
      final reason = response['reason']?.toString() ?? '';

      if (!spoken && reason == 'no_voice_for_language') {
        return const SpeechResult(
          spoken: false,
          status: SpeechStatus.noVoiceForLanguage,
        );
      }
      if (!spoken) {
        return const SpeechResult(
          spoken: false,
          status: SpeechStatus.engineUnavailable,
        );
      }
      return SpeechResult(
        spoken: true,
        status: usedFallback
            ? SpeechStatus.usedFallbackVoice
            : SpeechStatus.ok,
      );
    } catch (_) {
      return const SpeechResult(
        spoken: false,
        status: SpeechStatus.engineUnavailable,
      );
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<bool>('stop');
    } catch (_) {
      // Ignore platform shutdown errors.
    }
  }
}
