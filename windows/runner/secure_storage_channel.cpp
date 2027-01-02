#include "secure_storage_channel.h"

#include <windows.h>
#include <dpapi.h>
#include <shlobj.h>

#include <cctype>
#include <filesystem>
#include <fstream>
#include <vector>

namespace fs = std::filesystem;

SecureStoragePlatformChannel::SecureStoragePlatformChannel(
    flutter::FlutterEngine* engine) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      engine->messenger(), "coiny/secure_storage",
      &flutter::StandardMethodCodec::GetInstance());

  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleCall(call, std::move(result)); });
}

SecureStoragePlatformChannel::~SecureStoragePlatformChannel() = default;

void SecureStoragePlatformChannel::HandleCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();
  const auto* args =
      std::get_if<flutter::EncodableMap>(call.arguments());

  auto get_string_arg = [&](const char* name) -> std::optional<std::string> {
    if (!args) return std::nullopt;
    auto it = args->find(flutter::EncodableValue(name));
    if (it == args->end()) return std::nullopt;
    if (const auto* s = std::get_if<std::string>(&it->second)) {
      return *s;
    }
    return std::nullopt;
  };

  if (method == "read") {
    auto key = get_string_arg("key");
    if (!key || key->empty()) {
      result->Success(flutter::EncodableValue());
      return;
    }
    auto value = ReadProtected(*key);
    if (!value) {
      result->Success(flutter::EncodableValue());
    } else {
      result->Success(flutter::EncodableValue(*value));
    }
    return;
  }

  if (method == "write") {
    auto key = get_string_arg("key");
    auto value = get_string_arg("value");
    if (!key || key->empty() || !value) {
      result->Success(flutter::EncodableValue(false));
      return;
    }
    bool ok = WriteProtected(*key, *value);
    result->Success(flutter::EncodableValue(ok));
    return;
  }

  if (method == "delete") {
    auto key = get_string_arg("key");
    if (key && !key->empty()) {
      DeleteProtected(*key);
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "deleteAll") {
    ClearAllProtected();
    result->Success(flutter::EncodableValue(true));
    return;
  }

  result->NotImplemented();
}

std::wstring SecureStoragePlatformChannel::ResolveVaultDirectory() const {
  PWSTR path = nullptr;
  std::wstring base;
  if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_LocalAppData, 0, nullptr, &path)) &&
      path != nullptr) {
    base = path;
    CoTaskMemFree(path);
  }
  if (base.empty()) {
    return L"";
  }
  fs::path dir = fs::path(base) / L"Coiny" / L"secure";
  return dir.wstring();
}

std::wstring SecureStoragePlatformChannel::ResolveKeyFilePath(
    const std::string& key) const {
  std::wstring dir = ResolveVaultDirectory();
  if (dir.empty()) return L"";
  std::wstring sanitized;
  sanitized.reserve(key.size());
  for (unsigned char ch : key) {
    if (std::isalnum(ch) || ch == '_' || ch == '-') {
      sanitized.push_back(static_cast<wchar_t>(ch));
    } else {
      sanitized.push_back(L'_');
    }
  }
  if (sanitized.empty()) return L"";
  return (fs::path(dir) / (sanitized + L".dpapi")).wstring();
}

bool SecureStoragePlatformChannel::WriteProtected(
    const std::string& key, const std::string& value) const {
  std::wstring file_path = ResolveKeyFilePath(key);
  if (file_path.empty()) return false;

  std::error_code ec;
  fs::create_directories(fs::path(file_path).parent_path(), ec);

  DATA_BLOB input_blob{};
  input_blob.pbData =
      reinterpret_cast<BYTE*>(const_cast<char*>(value.data()));
  input_blob.cbData = static_cast<DWORD>(value.size());

  DATA_BLOB output_blob{};
  if (!CryptProtectData(&input_blob, L"CoinyAuthToken", nullptr, nullptr,
                        nullptr, CRYPTPROTECT_UI_FORBIDDEN, &output_blob)) {
    return false;
  }

  std::ofstream out(file_path, std::ios::binary | std::ios::trunc);
  bool ok = false;
  if (out.is_open()) {
    out.write(reinterpret_cast<const char*>(output_blob.pbData),
              output_blob.cbData);
    ok = out.good();
    out.close();
  }

  if (output_blob.pbData != nullptr) {
    SecureZeroMemory(output_blob.pbData, output_blob.cbData);
    LocalFree(output_blob.pbData);
  }
  return ok;
}

std::optional<std::string> SecureStoragePlatformChannel::ReadProtected(
    const std::string& key) const {
  std::wstring file_path = ResolveKeyFilePath(key);
  if (file_path.empty() || !fs::exists(file_path)) {
    return std::nullopt;
  }

  std::ifstream in(file_path, std::ios::binary | std::ios::ate);
  if (!in.is_open()) return std::nullopt;
  std::streamsize size = in.tellg();
  if (size <= 0) return std::nullopt;
  in.seekg(0, std::ios::beg);

  std::vector<BYTE> cipher(static_cast<size_t>(size));
  if (!in.read(reinterpret_cast<char*>(cipher.data()), size)) {
    return std::nullopt;
  }

  DATA_BLOB input_blob{};
  input_blob.pbData = cipher.data();
  input_blob.cbData = static_cast<DWORD>(cipher.size());

  DATA_BLOB output_blob{};
  if (!CryptUnprotectData(&input_blob, nullptr, nullptr, nullptr, nullptr,
                          CRYPTPROTECT_UI_FORBIDDEN, &output_blob)) {
    return std::nullopt;
  }

  std::string result(reinterpret_cast<const char*>(output_blob.pbData),
                     output_blob.cbData);
  if (output_blob.pbData != nullptr) {
    SecureZeroMemory(output_blob.pbData, output_blob.cbData);
    LocalFree(output_blob.pbData);
  }
  return result;
}

bool SecureStoragePlatformChannel::DeleteProtected(
    const std::string& key) const {
  std::wstring file_path = ResolveKeyFilePath(key);
  if (file_path.empty()) return false;
  std::error_code ec;
  fs::remove(file_path, ec);
  return !ec;
}

bool SecureStoragePlatformChannel::ClearAllProtected() const {
  std::wstring dir = ResolveVaultDirectory();
  if (dir.empty() || !fs::exists(dir)) return true;
  std::error_code ec;
  for (const auto& entry : fs::directory_iterator(dir, ec)) {
    if (entry.is_regular_file() && entry.path().extension() == L".dpapi") {
      fs::remove(entry.path(), ec);
    }
  }
  return true;
}
