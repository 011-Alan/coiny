import 'dart:io';

/// Desktop file persistence helper (Android/Windows/Linux/macOS only).
bool get isAndroidPlatform => Platform.isAndroid;

Future<String?> readDesktopJsonFile({Object? fileOverride}) async {
  final file = _resolveFile(fileOverride);
  if (file != null && await file.exists()) {
    return file.readAsString();
  }
  return null;
}

Future<void> writeDesktopJsonFile(
  String encoded, {
  Object? fileOverride,
}) async {
  final file = _resolveFile(fileOverride);
  if (file != null) {
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }
    await file.writeAsString(encoded, flush: true);
  }
}

File? _resolveFile(Object? fileOverride) {
  if (fileOverride is File) return fileOverride;
  if (!Platform.isWindows && !Platform.isLinux && !Platform.isMacOS) {
    return null;
  }
  final baseDir = Platform.environment['LOCALAPPDATA'] ??
      Platform.environment['APPDATA'] ??
      Platform.environment['HOME'];
  if (baseDir == null || baseDir.isEmpty) return null;
  final dir = Directory('$baseDir${Platform.pathSeparator}Coiny');
  return File('${dir.path}${Platform.pathSeparator}accessibility_profiles.json');
}
