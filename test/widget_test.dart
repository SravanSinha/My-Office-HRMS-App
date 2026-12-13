import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:my_office_hrms/core/l10n/app_strings.dart';
import 'package:my_office_hrms/core/theme/app_theme.dart';
import 'package:my_office_hrms/pages/auth/login_page.dart';
import 'package:my_office_hrms/pages/search/search_page.dart';
import 'package:my_office_hrms/pages/settings/appearance_page.dart';
import 'package:my_office_hrms/widgets/filter_sheet.dart';

Widget _host(Widget child) => ListenableBuilder(
      listenable: Listenable.merge([ThemeManager.instance, LanguageManager.instance]),
      builder: (_, __) => MaterialApp(theme: ThemeManager.instance.themeData, home: child),
    );

void main() {
  setUp(() async {
    ThemeManager.useBrandFont = false; // no font download in tests
    SharedPreferences.setMockInitialValues({});
    await ThemeManager.instance.init();
    await LanguageManager.instance.init();
    await LanguageManager.instance.select('en');
    await ThemeManager.instance.setHeaderStyle(HeaderStyle.brand);
  });

  group('Theme', () {
    test('every preset builds a light and a dark palette', () {
      for (final preset in ThemeManager.presets) {
        for (final b in Brightness.values) {
          final p = preset.palette(b);
          expect(p.brightness, b);
          // Text on brand buttons must stand out from the button.
          final contrast = (p.primary.computeLuminance() - p.onPrimary.computeLuminance()).abs();
          expect(contrast, greaterThan(0.2), reason: '${preset.id} ${b.name}');
        }
      }
    });

    test('six presets, Cobalt first', () {
      expect(ThemeManager.presets.length, 6);
      expect(ThemeManager.presets.first.id, 'cobalt');
    });
  });

  group('Language', () {
    test('switches the chrome to Hindi and Marathi', () async {
      expect(tr('Settings'), 'Settings');
      await LanguageManager.instance.select('hi');
      expect(tr('Settings'), isNot('Settings'));
      await LanguageManager.instance.select('mr');
      expect(tr('Payroll'), 'पगार');
      // Unknown text falls back to English.
      expect(tr('Some new sentence'), 'Some new sentence');
    });
  });

  group('Filter sheet', () {
    test('date range matches inclusively and counts filters', () {
      final v = FilterValue(selected: const {'status': 'OPEN'}, range: DateTimeRange(start: DateTime(2026, 1, 1), end: DateTime(2026, 1, 31)));
      expect(v.count, 2);
      expect(v.matchesDate(DateTime(2026, 1, 31, 18)), isTrue);
      expect(v.matchesDate(DateTime(2026, 2, 1)), isFalse);
      expect(v.matchesDate(null), isFalse);
      expect(const FilterValue().matchesDate(null), isTrue);
    });
  });

  group('Screens', () {
    testWidgets('login shows the platform name and password sign-in only', (tester) async {
      await tester.pumpWidget(_host(const LoginPage()));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('My Office HRMS'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.textContaining('OTP'), findsNothing);
    });

    testWidgets('appearance switches the header style', (tester) async {
      await tester.pumpWidget(_host(const AppearancePage()));
      await tester.pump(const Duration(seconds: 1));
      await tester.scrollUntilVisible(find.text('Transparent'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Transparent'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(ThemeManager.instance.headerStyle, HeaderStyle.transparent);
    });

    testWidgets('search is calm when empty and groups results', (tester) async {
      await tester.pumpWidget(_host(const MenuSearchPage()));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Shortcuts'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'payslip');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Payslips'), findsWidgets);
      expect(find.text('Shortcuts'), findsNothing);
    });
  });
}
