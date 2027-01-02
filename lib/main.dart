import 'package:material_ui/material_ui.dart';

import 'app/coiny_app.dart';
import 'core/routing/url_strategy_stub.dart'
    if (dart.library.js_interop) 'core/routing/url_strategy_web.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  configureAppUrlStrategy();
  runApp(const CoinyApp());
}
