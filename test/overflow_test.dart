// Renders the new screens' building blocks on narrow phones with large
// text and fails on any overflow (RenderFlex overflow is an exception here).
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:my_office_hrms/core/theme/app_theme.dart';
import 'package:my_office_hrms/models/dashboard_model.dart';
import 'package:my_office_hrms/models/register_model.dart';
import 'package:my_office_hrms/pages/attendance/widgets/history_tab.dart';
import 'package:my_office_hrms/pages/home/home_sheets.dart';
import 'package:my_office_hrms/widgets/filter_sheet.dart';
import 'package:my_office_hrms/widgets/month_grid.dart';
import 'package:my_office_hrms/widgets/period_picker.dart';

const _sizes = [Size(320, 640), Size(360, 740), Size(412, 870)];
const _scales = [1.0, 1.3];

Future<void> _pumpAt(WidgetTester tester, Size size, double scale, Widget child) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  await tester.pumpWidget(MaterialApp(
    theme: ThemeManager.instance.themeData,
    home: MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
      child: Scaffold(body: child),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUp(() async {
    ThemeManager.useBrandFont = false;
    SharedPreferences.setMockInitialValues({});
    await ThemeManager.instance.init();
  });
  tearDown(() {});

  for (final size in _sizes) {
    for (final scale in _scales) {
      final tag = '${size.width.toInt()}dp x$scale';

      testWidgets('month bar with filter and grid/list switch fits ($tag)', (tester) async {
        addTearDown(tester.view.reset);
        await _pumpAt(
          tester,
          size,
          scale,
          Padding(
            padding: const EdgeInsets.all(16),
            child: MonthNavBar(
              month: DateTime(2026, 12),
              max: DateTime(2026, 12),
              onChanged: (_) {},
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                FilterAction(count: 2, onTap: () {}),
                const SizedBox(width: 6),
                const SizedBox(width: 68, height: 36),
              ]),
            ),
          ),
        );
        _report(tester);
      });

      testWidgets('calendar grid and legend fit ($tag)', (tester) async {
        addTearDown(tester.view.reset);
        await _pumpAt(
          tester,
          size,
          scale,
          ListView(padding: const EdgeInsets.all(16), children: [
            MonthGrid(
              month: DateTime(2026, 12),
              markFor: (d) => DayMark(code: d.day.isEven ? 'HD' : 'PR', star: d.day % 3 == 0, dot: d.day == 12),
            ),
            const RegisterLegend(),
          ]),
        );
        _report(tester);
      });

      testWidgets('month picker sheet fits ($tag)', (tester) async {
        addTearDown(tester.view.reset);
        await _pumpAt(
          tester,
          size,
          scale,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showPeriodPicker(
                context,
                initial: const PeriodPick(2026, 11),
                years: const [2022, 2023, 2024, 2025, 2026],
                yearCounts: const {2025: 12, 2026: 8},
                countLabel: 'slips',
                allowAllMonths: true,
              ),
              child: const Text('open'),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        _report(tester);
      });

      testWidgets('attendance month sheet with chart fits ($tag)', (tester) async {
        addTearDown(tester.view.reset);
        final m = DashMonth({
          'present': 1, 'half_days': 3, 'absent': 1, 'on_leave': 0, 'late_days': 7, 'late_minutes': 1627, 'overtime_hours': 0.0,
          'chart': {
            'type': 'bar',
            'labels': [for (var d = 1; d <= 31; d++) '2026-12-${d.toString().padLeft(2, '0')}'],
            'series': [
              {'name': 'Worked hours', 'data': [for (var d = 1; d <= 31; d++) d % 4 == 0 ? 8.75 : 0]}
            ],
          },
        });
        await _pumpAt(
          tester,
          size,
          scale,
          Builder(builder: (context) => TextButton(onPressed: () => showAttendanceMonthSheet(context, m), child: const Text('open'))),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        _report(tester);
      });

      testWidgets('leave and tasks sheets fit ($tag)', (tester) async {
        addTearDown(tester.view.reset);
        final balances = [
          for (final n in ['Casual leave', 'Sick leave', 'Earned leave with a long name'])
            DashLeaveBalance({'leave_type': n, 'allocated': 12, 'used': 4, 'pending': 1.5, 'available': 6.5}),
        ];
        final recent = [DashRecentLeave(const {'leave_type': 'Casual leave', 'from': '2026-12-22', 'to': '2026-12-24', 'days': 3, 'status': 'PENDING'})];
        final tasks = [DashTask(const {'title': 'Finish the quarterly report for the finance team', 'project': 'Internal', 'due_date': '2026-12-14', 'overdue': true})];
        await _pumpAt(
          tester,
          size,
          scale,
          Builder(
            builder: (context) => Column(children: [
              TextButton(onPressed: () => showLeaveBalanceSheet(context, balances, recent), child: const Text('leave')),
              TextButton(onPressed: () => showTasksSheet(context, tasks), child: const Text('tasks')),
            ]),
          ),
        );
        await tester.tap(find.text('leave'));
        await tester.pumpAndSettle();
        _report(tester);
        Navigator.of(tester.element(find.text('Leave balance'))).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.text('tasks'));
        await tester.pumpAndSettle();
        _report(tester);
      });

      testWidgets('day popup fits ($tag)', (tester) async {
        addTearDown(tester.view.reset);
        final info = RegisterDay(DateTime(2026, 12, 6), const {'status': 'PRESENT', 'in': '10:00', 'out': '14:00', 'day_off': 'WEEKLY_OFF', 'manual': true});
        await _pumpAt(
          tester,
          size,
          scale,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showRegisterDaySheet(context, day: DateTime(2026, 12, 6), info: info, onCorrect: (c, {record, missedDate}) async => null),
              child: const Text('open'),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        _report(tester);
      });
    }
  }
}

/// Fails with the overflowing widget's path, so the culprit is easy to find.
void _report(WidgetTester tester) {
  final e = tester.takeException();
  final bad = [
    for (final r in tester.allRenderObjects.whereType<RenderFlex>())
      if (r.toStringShort().contains('OVERFLOWING')) r.debugCreator.toString().split(' ← ').take(6).join(' ← '),
  ];
  expect(bad, isEmpty, reason: 'overflowing flex');
  expect(e, isNull);
}
