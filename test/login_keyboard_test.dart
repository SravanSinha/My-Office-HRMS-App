import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:my_office_hrms/core/theme/app_theme.dart';
import 'package:my_office_hrms/pages/auth/login_page.dart';

void main() {
  setUp(() async {
    ThemeManager.useBrandFont = false;
    SharedPreferences.setMockInitialValues({});
    await ThemeManager.instance.init();
  });

  testWidgets('the whole sign-in form moves above the keyboard', (tester) async {
    tester.view.physicalSize = const Size(360, 740) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: ThemeManager.instance.themeData, home: const LoginPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TextField).first);
    // Keyboard opens: 300 logical px.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
    await tester.pumpAndSettle();

    final button = tester.getRect(find.text('Sign in'));
    expect(button.bottom, lessThanOrEqualTo(740 - 300));
    expect(tester.takeException(), isNull);
  });
}
