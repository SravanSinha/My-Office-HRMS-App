import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:my_office_hrms/core/theme/app_theme.dart';
import 'package:my_office_hrms/models/register_model.dart';
import 'package:my_office_hrms/pages/attendance/widgets/history_tab.dart';
import 'package:my_office_hrms/pages/home/home_sheets.dart';
import 'package:my_office_hrms/widgets/brand.dart';
import 'package:my_office_hrms/widgets/month_grid.dart';
import 'package:my_office_hrms/widgets/period_picker.dart';

Widget _host(Widget child) => MaterialApp(theme: ThemeManager.instance.themeData, home: Scaffold(body: child));

void main() {
  setUp(() async {
    ThemeManager.useBrandFont = false;
    SharedPreferences.setMockInitialValues({});
    await ThemeManager.instance.init();
  });

  group('Attendance register', () {
    test('parses my row, totals, holidays and the day-off flag', () {
      final reg = RegisterMonth.fromJson({
        'from_date': '2026-12-01',
        'to_date': '2026-12-13',
        'dates': [],
        'employees': [
          {
            'employee_id': 7,
            'days': {
              '2026-12-02': {'status': 'PRESENT', 'record_id': 11, 'in': '09:41', 'out': '18:02'},
              '2026-12-04': {'status': 'HALF_DAY', 'record_id': 12, 'in': '09:58', 'out': '13:40', 'manual': true},
              '2026-12-06': {'status': 'PRESENT', 'record_id': 13, 'in': '10:00', 'out': '14:00', 'day_off': 'WEEKLY_OFF'},
              '2026-12-07': {'status': 'WEEKLY_OFF'},
              '2026-12-12': {'status': 'HOLIDAY', 'holiday_name': 'Founders day', 'pay_type': 'PAID'},
            },
            'totals': {'PRESENT': 2, 'HALF_DAY': 1, 'ABSENT': 0, 'HOLIDAY': 1, 'WEEKLY_OFF': 1},
          }
        ],
        'holidays': [
          {'date': '2026-12-12', 'name': 'Founders day', 'pay_type': 'PAID', 'is_optional': false}
        ],
      });
      expect(reg.days.length, 5);
      expect(reg.total('PRESENT'), 2);
      expect(reg.days['2026-12-04']!.code, 'HD');
      expect(reg.days['2026-12-04']!.manual, isTrue);
      expect(reg.days['2026-12-06']!.workedOnDayOff, isTrue);
      expect(reg.days['2026-12-02']!.workedOnDayOff, isFalse);
      expect(reg.days['2026-12-12']!.holidayName, 'Founders day');
      expect(reg.holidays.single.name, 'Founders day');
      expect(registerCode('PENDING_REVIEW'), 'PR');
    });

    test('an empty response gives an empty month', () {
      final reg = RegisterMonth.fromJson({'employees': []});
      expect(reg.days, isEmpty);
      expect(reg.total('PRESENT'), 0);
    });
  });

  group('Month picker', () {
    testWidgets('short labels and the year bar pick a month', (tester) async {
      expect(shortMonthYear(DateTime(2026, 12)), 'Dec 2026');
      PeriodPick? result;
      await tester.pumpWidget(_host(Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await showPeriodPicker(
            context,
            initial: const PeriodPick(2026, 11),
            years: const [2024, 2025, 2026],
            yearCounts: const {2024: 0, 2025: 12, 2026: 8},
            countLabel: 'slips',
            allowAllMonths: true,
            enabled: (y, m) => !(y == 2026 && m == 12),
          ),
          child: const Text('open'),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Select period'), findsOneWidget);
      expect(find.text('8 slips'), findsOneWidget);
      await tester.tap(find.text('2025'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show Mar 2025'));
      await tester.pumpAndSettle();
      expect(result, const PeriodPick(2025, 3));
    });
  });

  group('Calendar grid', () {
    testWidgets('shows register codes and taps a day', (tester) async {
      DateTime? tapped;
      await tester.pumpWidget(_host(SingleChildScrollView(
        child: MonthGrid(
          month: DateTime(2026, 11),
          markFor: (d) => d.day == 3 ? const DayMark(code: 'HD') : (d.day == 4 ? const DayMark(code: 'A', star: true) : null),
          onTap: (d) => tapped = d,
        ),
      )));
      expect(find.text('HD'), findsOneWidget);
      expect(find.text('A*'), findsOneWidget);
      await tester.tap(find.text('17'));
      await tester.pumpAndSettle();
      expect(tapped, DateTime(2026, 11, 17));
    });
  });

  group('Worked hours chart', () {
    testWidgets('draws the dashboard series and shows a tapped day', (tester) async {
      final labels = [for (var d = 1; d <= 13; d++) '2026-12-${d.toString().padLeft(2, '0')}'];
      const values = [0.0, 5.35, 0, 8.75, 0, 0, 3.87, 0, 0, 0, 0, 0.03, 0];
      await tester.pumpWidget(_host(Padding(
        padding: const EdgeInsets.all(16),
        child: WorkedHoursChart(labels: labels, values: values.map((e) => e.toDouble()).toList()),
      )));
      expect(find.text('Worked hours'), findsOneWidget);
      expect(find.textContaining('Avg'), findsOneWidget);
      // Tap the 4th bar (8.75 h).
      final box = tester.getRect(find.byType(CustomPaint).last);
      await tester.tapAt(Offset(box.left + box.width / 13 * 3.5, box.center.dy));
      await tester.pump();
      expect(find.textContaining('8h 45m'), findsOneWidget);
    });
  });

  group('Day popup', () {
    testWidgets('opens for a day with a record while its details load', (tester) async {
      final reg = RegisterMonth.fromJson({
        'employees': [
          {
            'days': {
              '2026-12-04': {'status': 'HALF_DAY', 'record_id': 12, 'in': '09:58', 'out': '13:40'},
            },
          }
        ],
      });
      await tester.pumpWidget(_host(Builder(
        builder: (context) => TextButton(
          onPressed: () => showRegisterDaySheet(context, day: DateTime(2026, 12, 4), info: reg.days['2026-12-04']),
          child: const Text('open'),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('4 Dec 2026'), findsOneWidget);
    });

    testWidgets('a day with nothing recorded offers a missed-day request', (tester) async {
      await tester.pumpWidget(_host(Builder(
        builder: (context) => TextButton(
          onPressed: () => showRegisterDaySheet(
            context,
            day: DateTime(2026, 12, 3),
            info: null,
            onCorrect: (context, {record, missedDate}) async => null,
          ),
          child: const Text('open'),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Request missed day'), findsOneWidget);
    });
  });

  testWidgets('scan-face icon paints', (tester) async {
    await tester.pumpWidget(_host(const Center(child: ScanFaceIcon(size: 40, color: Colors.black))));
    expect(tester.takeException(), isNull);
    expect(find.byType(ScanFaceIcon), findsOneWidget);
  });
}
