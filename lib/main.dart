import 'package:flutter/material.dart';

import 'app.dart';
import 'core/l10n/app_strings.dart';
import 'core/security/app_lock_service.dart';
import 'core/theme/app_theme.dart';
import 'services/app_gate.dart';
import 'services/auth_service.dart';
import 'services/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeManager.instance.init();
  await LanguageManager.instance.init();
  AppGate.instance.applyHeaders();
  await AuthService.instance.restore();
  await AppLockService.instance.init();
  await PushService.instance.initialize();
  runApp(const OfficeApp());
  AppGate.instance.checkVersion();
}
