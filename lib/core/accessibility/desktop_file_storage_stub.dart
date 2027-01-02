/// Web-safe stub for desktop file storage (no `dart:io` dependency).
bool get isAndroidPlatform => false;

Future<String?> readDesktopJsonFile({Object? fileOverride}) async => null;

Future<void> writeDesktopJsonFile(
  String encoded, {
  Object? fileOverride,
}) async {}
