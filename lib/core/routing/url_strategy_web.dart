import 'package:flutter_web_plugins/url_strategy.dart';

/// Enables clean path-based URLs on Flutter Web (e.g. `/platform/admin`,
/// `/invitations/accept?token=...`, `/reset-password?email=...`) so backend
/// email links work directly with Render Static Site SPA rewrites.
void configureAppUrlStrategy() {
  usePathUrlStrategy();
}
