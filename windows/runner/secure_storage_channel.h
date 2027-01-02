#ifndef RUNNER_SECURE_STORAGE_CHANNEL_H_
#define RUNNER_SECURE_STORAGE_CHANNEL_H_

#include <flutter/flutter_engine.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <optional>
#include <string>

/// Native Windows DPAPI-backed secure storage channel (`coiny/secure_storage`).
///
/// Encrypts sensitive authentication tokens using Windows Data Protection API
/// (CryptProtectData / CryptUnprotectData) scoped to the current Windows user
/// before storing encrypted blobs under `%LOCALAPPDATA%\Coiny\secure\`.
class SecureStoragePlatformChannel {
 public:
  explicit SecureStoragePlatformChannel(flutter::FlutterEngine* engine);
  ~SecureStoragePlatformChannel();

 private:
  void HandleCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  std::wstring ResolveVaultDirectory() const;
  std::wstring ResolveKeyFilePath(const std::string& key) const;
  bool WriteProtected(const std::string& key, const std::string& value) const;
  std::optional<std::string> ReadProtected(const std::string& key) const;
  bool DeleteProtected(const std::string& key) const;
  bool ClearAllProtected() const;

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_SECURE_STORAGE_CHANNEL_H_
