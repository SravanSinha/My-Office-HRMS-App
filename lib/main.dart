import 'package:flutter/material.dart';

import 'app.dart';
import 'common/theme_manager.dart';
import 'services/auth_service.dart';
import 'services/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeManager.instance.init();
  await AuthService.instance.restore();
  await PushService.instance.initialize();
  runApp(const OfficeApp());
}
