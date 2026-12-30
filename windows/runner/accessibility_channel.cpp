#include "accessibility_channel.h"

#include <windows.h>
#include <mmsystem.h>
#include <sapi.h>

#include <algorithm>
#include <cmath>
#include <cstring>
#include <cwctype>

namespace {

constexpr double kPi = 3.14159265358979323846;

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return std::wstring();
  int len = MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(),
                                static_cast<int>(utf8.size()), nullptr, 0);
  if (len <= 0) return std::wstring();
  std::wstring wide(static_cast<size_t>(len), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), static_cast<int>(utf8.size()),
                      wide.data(), len);
  return wide;
}

std::string WideToUtf8(const wchar_t* wide) {
  if (!wide || *wide == L'\0') return std::string();
  int len = WideCharToMultiByte(CP_UTF8, 0, wide, -1, nullptr, 0, nullptr,
                                nullptr);
  if (len <= 1) return std::string();
  std::string utf8(static_cast<size_t>(len - 1), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide, -1, utf8.data(), len - 1, nullptr,
                      nullptr);
  return utf8;
}

std::string ToLowerAscii(std::string s) {
  for (char& c : s) {
    if (c >= 'A' && c <= 'Z') {
      c = static_cast<char>(c - 'A' + 'a');
    }
  }
  return s;
}

std::string ExtractLanguagePrefix(const std::string& tag) {
  std::string lower = ToLowerAscii(tag);
  size_t sep = lower.find_first_of("-_");
  if (sep == std::string::npos) return lower;
  return lower.substr(0, sep);
}

std::string LcidHexToLocaleTag(const wchar_t* hex_list) {
  if (!hex_list || *hex_list == L'\0') return "en-US";
  // SAPI Language attribute may contain semicolon-separated hex LCIDs (e.g. "409").
  wchar_t* end_ptr = nullptr;
  unsigned long lcid = wcstoul(hex_list, &end_ptr, 16);
  if (lcid == 0) return "en-US";
  wchar_t locale_name[LOCALE_NAME_MAX_LENGTH] = {};
  int chars = LCIDToLocaleName(static_cast<LCID>(lcid), locale_name,
                               LOCALE_NAME_MAX_LENGTH, 0);
  if (chars > 0) {
    return WideToUtf8(locale_name);
  }
  if (lcid == 0x449) return "ta-IN";
  if (lcid == 0x409) return "en-US";
  return "en-US";
}

void WriteUint16LE(std::vector<uint8_t>& buf, size_t pos, uint16_t val) {
  buf[pos] = static_cast<uint8_t>(val & 0xFF);
  buf[pos + 1] = static_cast<uint8_t>((val >> 8) & 0xFF);
}

void WriteUint32LE(std::vector<uint8_t>& buf, size_t pos, uint32_t val) {
  buf[pos] = static_cast<uint8_t>(val & 0xFF);
  buf[pos + 1] = static_cast<uint8_t>((val >> 8) & 0xFF);
  buf[pos + 2] = static_cast<uint8_t>((val >> 16) & 0xFF);
  buf[pos + 3] = static_cast<uint8_t>((val >> 24) & 0xFF);
}

}  // namespace

AccessibilityPlatformChannel::AccessibilityPlatformChannel(
    flutter::FlutterEngine* engine) {
  if (!engine) return;

  speech_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          engine->messenger(), "coiny/speech",
          &flutter::StandardMethodCodec::GetInstance());
  speech_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleSpeechCall(call, std::move(result)); });

  sound_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          engine->messenger(), "coiny/sound",
          &flutter::StandardMethodCodec::GetInstance());
  sound_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleSoundCall(call, std::move(result)); });
}

AccessibilityPlatformChannel::~AccessibilityPlatformChannel() {
  PlaySoundW(nullptr, nullptr, 0);
  if (sp_voice_) {
    sp_voice_->Speak(L"", SPF_ASYNC | SPF_PURGEBEFORESPEAK, nullptr);
    sp_voice_->Release();
    sp_voice_ = nullptr;
  }
}

bool AccessibilityPlatformChannel::EnsureVoiceEngine() {
  if (sp_voice_) return true;
  HRESULT hr = CoCreateInstance(CLSID_SpVoice, nullptr, CLSCTX_ALL,
                                IID_ISpVoice,
                                reinterpret_cast<void**>(&sp_voice_));
  return SUCCEEDED(hr) && sp_voice_ != nullptr;
}

void AccessibilityPlatformChannel::EnumerateCategoryVoices(
    const wchar_t* category_id, std::vector<VoiceRecord>& out) {
  ISpObjectTokenCategory* category = nullptr;
  HRESULT hr = CoCreateInstance(CLSID_SpObjectTokenCategory, nullptr,
                                CLSCTX_ALL, IID_ISpObjectTokenCategory,
                                reinterpret_cast<void**>(&category));
  if (FAILED(hr) || !category) return;

  hr = category->SetId(category_id, FALSE);
  if (SUCCEEDED(hr)) {
    IEnumSpObjectTokens* enumerator = nullptr;
    hr = category->EnumTokens(nullptr, nullptr, &enumerator);
    if (SUCCEEDED(hr) && enumerator) {
      ULONG count = 0;
      enumerator->GetCount(&count);
      for (ULONG i = 0; i < count; ++i) {
        ISpObjectToken* token = nullptr;
        if (SUCCEEDED(enumerator->Item(i, &token)) && token) {
          wchar_t* id_str = nullptr;
          wchar_t* desc_str = nullptr;
          ISpDataKey* attrs = nullptr;
          wchar_t* lang_str = nullptr;

          token->GetId(&id_str);
          token->GetStringValue(nullptr, &desc_str);
          if (SUCCEEDED(token->OpenKey(L"Attributes", &attrs)) && attrs) {
            attrs->GetStringValue(L"Language", &lang_str);
            if (!desc_str) {
              attrs->GetStringValue(L"Name", &desc_str);
            }
            attrs->Release();
          }

          std::string locale = LcidHexToLocaleTag(lang_str);
          std::string prefix = ExtractLanguagePrefix(locale);
          if (prefix == "en" || prefix == "ta") {
            std::string name = WideToUtf8(desc_str);
            std::string id = WideToUtf8(id_str);
            if (!name.empty() && !id.empty()) {
              bool duplicate = false;
              for (const auto& existing : out) {
                if (existing.name == name && existing.locale == locale) {
                  duplicate = true;
                  break;
                }
              }
              if (!duplicate) {
                VoiceRecord rec;
                rec.id = id;
                rec.name = name;
                rec.locale = locale;
                rec.display_label = name + " (" + locale + ")";
                out.push_back(std::move(rec));
              }
            }
          }

          if (lang_str) CoTaskMemFree(lang_str);
          if (desc_str) CoTaskMemFree(desc_str);
          if (id_str) CoTaskMemFree(id_str);
          token->Release();
        }
      }
      enumerator->Release();
    }
  }
  category->Release();
}

std::vector<AccessibilityPlatformChannel::VoiceRecord>
AccessibilityPlatformChannel::EnumerateVoices() {
  std::vector<VoiceRecord> voices;
  EnumerateCategoryVoices(SPCAT_VOICES, voices);
  // Also discover modern Windows OneCore voices (including Tamil if installed).
  EnumerateCategoryVoices(
      L"HKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Speech_OneCore\\Voices",
      voices);
  return voices;
}

flutter::EncodableMap AccessibilityPlatformChannel::SpeakText(
    const std::string& text, const std::string& language_tag,
    const std::string& preferred_voice, double speech_rate) {
  flutter::EncodableMap response;
  if (text.empty() || !EnsureVoiceEngine()) {
    response[flutter::EncodableValue("spoken")] = flutter::EncodableValue(false);
    response[flutter::EncodableValue("usedFallback")] =
        flutter::EncodableValue(false);
    response[flutter::EncodableValue("reason")] =
        flutter::EncodableValue("engine_unavailable");
    return response;
  }

  std::string target_prefix = ExtractLanguagePrefix(language_tag);
  std::vector<VoiceRecord> all_voices = EnumerateVoices();
  std::vector<VoiceRecord> lang_voices;
  for (const auto& v : all_voices) {
    if (ExtractLanguagePrefix(v.locale) == target_prefix) {
      lang_voices.push_back(v);
    }
  }

  if (lang_voices.empty()) {
    StopSpeaking();
    response[flutter::EncodableValue("spoken")] = flutter::EncodableValue(false);
    response[flutter::EncodableValue("usedFallback")] =
        flutter::EncodableValue(false);
    response[flutter::EncodableValue("reason")] =
        flutter::EncodableValue("no_voice_for_language");
    return response;
  }

  const VoiceRecord* chosen = nullptr;
  bool used_fallback = false;
  if (!preferred_voice.empty()) {
    for (const auto& v : lang_voices) {
      if (v.name == preferred_voice || v.id == preferred_voice) {
        chosen = &v;
        break;
      }
    }
    if (!chosen) {
      used_fallback = true;
    }
  }
  if (!chosen) {
    chosen = &lang_voices.front();
  }

  // Bind the selected voice token to ISpVoice.
  ISpObjectToken* token = nullptr;
  HRESULT hr = CoCreateInstance(CLSID_SpObjectToken, nullptr, CLSCTX_ALL,
                                IID_ISpObjectToken,
                                reinterpret_cast<void**>(&token));
  if (SUCCEEDED(hr) && token) {
    std::wstring wide_id = Utf8ToWide(chosen->id);
    if (SUCCEEDED(token->SetId(nullptr, wide_id.c_str(), FALSE))) {
      sp_voice_->SetVoice(token);
    }
    token->Release();
  }

  // Map speech_rate (0.65..1.40, 1.0 = normal) to SAPI rate (-10..10).
  long sapi_rate = static_cast<long>(std::lround((speech_rate - 1.0) * 10.0));
  sapi_rate = std::clamp(sapi_rate, -6L, 6L);
  sp_voice_->SetRate(sapi_rate);

  std::wstring wide_text = Utf8ToWide(text);
  hr = sp_voice_->Speak(wide_text.c_str(), SPF_ASYNC | SPF_PURGEBEFORESPEAK,
                        nullptr);

  response[flutter::EncodableValue("spoken")] =
      flutter::EncodableValue(SUCCEEDED(hr));
  response[flutter::EncodableValue("usedFallback")] =
      flutter::EncodableValue(used_fallback);
  response[flutter::EncodableValue("reason")] =
      flutter::EncodableValue(SUCCEEDED(hr) ? "ok" : "speak_failed");
  return response;
}

void AccessibilityPlatformChannel::StopSpeaking() {
  if (sp_voice_) {
    sp_voice_->Speak(L"", SPF_ASYNC | SPF_PURGEBEFORESPEAK, nullptr);
  }
}

void AccessibilityPlatformChannel::PlaySoftClick(double volume) {
  double clamped = std::clamp(volume, 0.0, 1.0);
  if (clamped <= 0.01) return;

  constexpr uint32_t kSampleRate = 22050;
  constexpr uint32_t kNumSamples = 1433;  // ~65 ms
  constexpr uint32_t kDataBytes = kNumSamples * 2;
  constexpr uint32_t kTotalBytes = 44 + kDataBytes;

  // Stop any currently playing click before rewriting the buffer so rapid taps
  // never overlap or corrupt the active memory buffer.
  PlaySoundW(nullptr, nullptr, 0);

  wav_buffer_.assign(kTotalBytes, 0);
  std::memcpy(wav_buffer_.data(), "RIFF", 4);
  WriteUint32LE(wav_buffer_, 4, kTotalBytes - 8);
  std::memcpy(wav_buffer_.data() + 8, "WAVE", 4);
  std::memcpy(wav_buffer_.data() + 12, "fmt ", 4);
  WriteUint32LE(wav_buffer_, 16, 16);
  WriteUint16LE(wav_buffer_, 20, 1);  // PCM
  WriteUint16LE(wav_buffer_, 22, 1);  // Mono
  WriteUint32LE(wav_buffer_, 24, kSampleRate);
  WriteUint32LE(wav_buffer_, 28, kSampleRate * 2);
  WriteUint16LE(wav_buffer_, 32, 2);
  WriteUint16LE(wav_buffer_, 34, 16);
  std::memcpy(wav_buffer_.data() + 36, "data", 4);
  WriteUint32LE(wav_buffer_, 40, kDataBytes);

  for (uint32_t i = 0; i < kNumSamples; ++i) {
    double t = static_cast<double>(i) / static_cast<double>(kSampleRate);
    double tone = 0.55 * std::sin(2.0 * kPi * 523.25 * t) +
                  0.30 * std::sin(2.0 * kPi * 783.99 * t);
    double env = std::pow(std::sin(kPi * static_cast<double>(i) /
                                   static_cast<double>(kNumSamples)),
                          1.6) *
                 std::exp(-t / 0.028);
    double scaled = std::clamp(tone * env, -1.0, 1.0) * 16000.0 * clamped;
    int16_t sample = static_cast<int16_t>(std::lround(scaled));
    WriteUint16LE(wav_buffer_, 44 + static_cast<size_t>(i) * 2,
                  static_cast<uint16_t>(sample));
  }

  PlaySoundW(reinterpret_cast<LPCWSTR>(wav_buffer_.data()), nullptr,
             SND_MEMORY | SND_ASYNC | SND_NODEFAULT);
}

void AccessibilityPlatformChannel::HandleSpeechCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  if (call.method_name() == "getVoices") {
    std::vector<VoiceRecord> voices = EnumerateVoices();
    flutter::EncodableList list;
    for (const auto& v : voices) {
      flutter::EncodableMap map;
      map[flutter::EncodableValue("name")] = flutter::EncodableValue(v.name);
      map[flutter::EncodableValue("locale")] =
          flutter::EncodableValue(v.locale);
      map[flutter::EncodableValue("displayLabel")] =
          flutter::EncodableValue(v.display_label);
      list.push_back(flutter::EncodableValue(map));
    }
    result->Success(flutter::EncodableValue(list));
    return;
  }

  if (call.method_name() == "speak") {
    std::string text;
    std::string language_tag = "en-US";
    std::string voice_name;
    double speech_rate = 1.0;

    if (const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments())) {
      auto it_text = args->find(flutter::EncodableValue("text"));
      if (it_text != args->end()) {
        if (const auto* val = std::get_if<std::string>(&it_text->second)) {
          text = *val;
        }
      }
      auto it_lang = args->find(flutter::EncodableValue("languageTag"));
      if (it_lang != args->end()) {
        if (const auto* val = std::get_if<std::string>(&it_lang->second)) {
          language_tag = *val;
        }
      }
      auto it_voice = args->find(flutter::EncodableValue("voiceName"));
      if (it_voice != args->end()) {
        if (const auto* val = std::get_if<std::string>(&it_voice->second)) {
          voice_name = *val;
        }
      }
      auto it_rate = args->find(flutter::EncodableValue("speechRate"));
      if (it_rate != args->end()) {
        if (const auto* val = std::get_if<double>(&it_rate->second)) {
          speech_rate = *val;
        }
      }
    }

    flutter::EncodableMap res =
        SpeakText(text, language_tag, voice_name, speech_rate);
    result->Success(flutter::EncodableValue(res));
    return;
  }

  if (call.method_name() == "stop") {
    StopSpeaking();
    result->Success(flutter::EncodableValue(true));
    return;
  }

  result->NotImplemented();
}

void AccessibilityPlatformChannel::HandleSoundCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  if (call.method_name() == "playClick") {
    double volume = 0.65;
    if (const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments())) {
      auto it_vol = args->find(flutter::EncodableValue("volume"));
      if (it_vol != args->end()) {
        if (const auto* val = std::get_if<double>(&it_vol->second)) {
          volume = *val;
        }
      }
    }
    PlaySoftClick(volume);
    result->Success(flutter::EncodableValue(true));
    return;
  }

  result->NotImplemented();
}
