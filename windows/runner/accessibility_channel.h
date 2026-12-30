#ifndef RUNNER_ACCESSIBILITY_CHANNEL_H_
#define RUNNER_ACCESSIBILITY_CHANNEL_H_

#include <flutter/flutter_engine.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <cstdint>
#include <memory>
#include <string>
#include <vector>

struct ISpVoice;

/// Native Windows accessibility bridge providing:
/// - `coiny/speech`: Windows SAPI text-to-speech with voice enumeration,
///   strict language matching (English/Tamil), speech speed, and instant
///   cancellation.
/// - `coiny/sound`: Gentle, non-overlapping in-memory click sound with volume
///   scaling via Win32 PlaySoundW.
class AccessibilityPlatformChannel {
 public:
  explicit AccessibilityPlatformChannel(flutter::FlutterEngine* engine);
  ~AccessibilityPlatformChannel();

 private:
  struct VoiceRecord {
    std::string id;
    std::string name;
    std::string locale;
    std::string display_label;
  };

  void HandleSpeechCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void HandleSoundCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  bool EnsureVoiceEngine();
  std::vector<VoiceRecord> EnumerateVoices();
  void EnumerateCategoryVoices(const wchar_t* category_id,
                               std::vector<VoiceRecord>& out);
  flutter::EncodableMap SpeakText(const std::string& text,
                                  const std::string& language_tag,
                                  const std::string& preferred_voice,
                                  double speech_rate);
  void StopSpeaking();
  void PlaySoftClick(double volume);

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      speech_channel_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      sound_channel_;
  ISpVoice* sp_voice_ = nullptr;
  std::vector<uint8_t> wav_buffer_;
};

#endif  // RUNNER_ACCESSIBILITY_CHANNEL_H_
