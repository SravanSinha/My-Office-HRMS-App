// The lock screen fills the phone and its content is centred.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:my_office_hrms/core/theme/app_theme.dart';
import 'package:my_office_hrms/pages/auth/app_lock_page.dart';

void main() {
  setUp(() async {
    ThemeManager.useBrandFont = false;
    SharedPreferences.setMockInitialValues({});
    await ThemeManager.instance.init();
  });

  testWidgets('Lock screen content is centred, not pushed to the left', (tester) async {
    tester.view.physicalSize = const Size(393, 800) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeManager.instance.themeData,
      home: const AppLockPage(),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    final c = tester.getCenter(find.text('App is locked'));
    expect(c.dx, closeTo(393 / 2, 1));
    expect(tester.getSize(find.byType(AppLockPage)).width, 393);
  });
}
