// Renders whole screens with realistic data (from a fake backend) on narrow
// phones and large text, and fails on any overflow.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:my_office_hrms/core/network/api_service.dart';
import 'package:my_office_hrms/core/theme/app_theme.dart';
import 'package:my_office_hrms/pages/attendance/attendance_page.dart';
import 'package:my_office_hrms/pages/holidays/holiday_calendar_page.dart';
import 'package:my_office_hrms/pages/leave/comp_off_page.dart';
import 'package:my_office_hrms/pages/home/home_page.dart';
import 'package:my_office_hrms/pages/payroll/payroll_page.dart';
import 'package:my_office_hrms/pages/settings/activity_log_page.dart';

String _d(int day) => '2026-12-${day.toString().padLeft(2, '0')}';

final Map<String, dynamic> _responses = {
  'reports/dashboard/': {
    'available_widgets': ['my_today', 'my_month', 'my_leave_balance', 'my_recent_leaves', 'my_work', 'celebrations', 'upcoming_holidays'],
    'widgets': {
      'my_today': {
        'status': 'NOT_PUNCHED',
        'day_type': 'WORKING_DAY',
        'remote': true,
        'shift': {'name': 'General Shift', 'start': '09:30', 'end': '18:30'},
      },
      'my_month': {
        'present': 1, 'half_days': 3, 'absent': 1, 'on_leave': 0, 'late_days': 7, 'late_minutes': 1627, 'overtime_hours': 2.5,
        'chart': {
          'type': 'bar',
          'labels': [for (var i = 1; i <= 13; i++) _d(i)],
          'series': [
            {'name': 'Worked hours', 'data': [0, 5.35, 0, 8.75, 0, 0, 3.87, 0, 0, 0, 0, 0.03, 0]}
          ],
        },
      },
      'my_leave_balance': [
        {'leave_type': 'Casual leave', 'allocated': 12, 'used': 2, 'pending': 1, 'available': 9},
        {'leave_type': 'Sick leave', 'allocated': 10, 'used': 1, 'pending': 0, 'available': 9},
        {'leave_type': 'Earned leave', 'allocated': 15, 'used': 5, 'pending': 0, 'available': 10},
      ],
      'my_recent_leaves': [
        {'id': 1, 'leave_type': 'Casual leave', 'from': _d(22), 'to': _d(24), 'days': 3, 'status': 'PENDING'}
      ],
      'my_work': {
        'open_tickets': 2, 'assigned_tickets': 1, 'assets_held': 3,
        'tasks_due': [
          {'id': 1, 'title': 'Prepare the quarterly report for the finance team', 'project': 'Internal tools', 'due_date': _d(14), 'status': 'OPEN', 'overdue': true}
        ],
      },
      'celebrations': {
        'birthdays': [
          {'employee_id': 3, 'name': 'Priya Deshmukh-Kulkarni', 'department': 'Human resources', 'designation': 'Senior executive'}
        ],
        'anniversaries': [],
      },
      'upcoming_holidays': [
        {'date': _d(25), 'name': 'Christmas', 'holiday_type': 'PUBLIC', 'is_optional': false}
      ],
    },
  },
  'attendance/register/list/': {
    'employees': [
      {
        'days': {
          _d(1): {'status': 'WEEKLY_OFF'},
          _d(2): {'status': 'HALF_DAY', 'record_id': 2, 'in': '09:58', 'out': '13:40'},
          _d(3): {'status': 'ABSENT', 'record_id': 3},
          _d(4): {'status': 'PRESENT', 'record_id': 4, 'in': '09:41', 'out': '18:02', 'manual': true},
          _d(5): {'status': 'PENDING_REVIEW', 'record_id': 5, 'in': '09:30'},
          _d(6): {'status': 'PRESENT', 'record_id': 6, 'in': '10:00', 'out': '14:00', 'day_off': 'WEEKLY_OFF'},
          _d(8): {'status': 'ON_LEAVE', 'record_id': 8, 'leave_type': 'Casual leave with a long name'},
          _d(12): {'status': 'HOLIDAY', 'holiday_name': 'Founders day', 'pay_type': 'PAID'},
        },
        'totals': {'PRESENT': 2, 'HALF_DAY': 1, 'ABSENT': 1, 'ON_LEAVE': 1, 'INCOMPLETE': 0},
      }
    ],
    'holidays': [
      {'date': _d(12), 'name': 'Founders day', 'pay_type': 'PAID', 'is_optional': false}
    ],
  },
  'calendar/employee/': {
    'calendar': [
      for (var i = 1; i <= 31; i++)
        {
          'date': _d(i),
          'day_type': i == 12 || i == 25 ? 'HOLIDAY' : (DateTime(2026, 12, i).weekday == 7 ? 'WEEKLY_OFF' : 'WORKING_DAY'),
          'is_working_day': !(i == 12 || i == 25),
          'shift_name': 'General Shift',
          'shift_start_time': '09:30',
          'shift_end_time': '18:30',
          if (i == 12) 'holiday_name': 'Founders day',
          if (i == 25) 'holiday_name': 'Christmas',
          if (i == 25) 'is_optional': true,
          if (i == 12 || i == 25) 'holiday_type': 'PUBLIC',
          if (i == 12 || i == 25) 'pay_type': 'PAID',
        }
    ],
  },
  'payroll/my/payslips/': [
    for (var m = 1; m <= 11; m++)
      {
        'id': m,
        'payroll_month': 'Month $m',
        'period_start': '2026-${m.toString().padLeft(2, '0')}-01',
        'period_end': '2026-${m.toString().padLeft(2, '0')}-28',
        'gross_salary': 80000,
        'net_salary': 72000,
        'status': 'PAID',
      }
  ],
  'payroll/my/salary/': {'ctc_annual': 960000, 'monthly_gross': 80000},
  'audit/my/activity/': [
    for (var i = 0; i < 8; i++)
      {
        'id': i,
        'created_at': '2026-12-${(13 - i ~/ 2).toString().padLeft(2, '0')}T0${i % 9}:15:00+05:30',
        'action': ['LOGIN', 'LOGIN_FAILED', 'LOGOUT', 'PASSWORD_CHANGE'][i % 4],
        'action_label': 'Event',
        'ip_address': '203.192.211.100',
        'device': 'Chrome 131 on Windows 11 (desktop browser with a long name)',
      }
  ],
  'leave/comp-off/my/': {'_list': [], 'summary': {'enabled': true}},
};

class _FakeBackend implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final path = options.path.replaceFirst(RegExp(r'^https?://[^/]+/'), '').replaceFirst(RegExp(r'^/?(api/)?'), '');
    final key = _responses.keys.where((k) => path.endsWith(k)).firstOrNull;
    final data = key == null ? <dynamic>[] : _responses[key];
    final env = <String, dynamic>{'status': true, 'message': 'OK', 'data': data};
    if (data is Map && data.containsKey('summary')) {
      env['data'] = data['_list'];
      env['summary'] = data['summary'];
    }
    return ResponseBody.fromString(jsonEncode(env), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

const _sizes = [Size(320, 680), Size(360, 760), Size(393, 852)];
const _scales = [1.0, 1.3];

Future<void> _pump(WidgetTester tester, Size size, double scale, Widget page) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  await tester.pumpWidget(MaterialApp(
    theme: ThemeManager.instance.themeData,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: page,
  ));
  await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
}

void _check(WidgetTester tester, String where) {
  final e = tester.takeException();
  final bad = [
    for (final r in tester.allRenderObjects.whereType<RenderFlex>())
      if (r.toStringShort().contains('OVERFLOWING')) r.debugCreator.toString().split(' ← ').take(16).join(' ← '),
  ];
  expect(bad, isEmpty, reason: '$where: overflowing flex');
  expect(e, isNull, reason: where);
}

void main() {
  setUp(() async {
    ThemeManager.useBrandFont = false;
    SharedPreferences.setMockInitialValues({});
    await ThemeManager.instance.init();
    ApiService.instance.testAdapter = _FakeBackend();
  });

  for (final size in _sizes) {
    for (final scale in _scales) {
      final tag = '${size.width.toInt()}dp x$scale';

      testWidgets('Home ($tag)', (tester) async {
        addTearDown(tester.view.reset);
        await _pump(tester, size, scale, const HomePage());
        _check(tester, 'home');
        expect(find.text('This month'), findsOneWidget);
      });

      testWidgets('Attendance history grid and list ($tag)', (tester) async {
        addTearDown(tester.view.reset);
        await _pump(tester, size, scale, const AttendancePage());
        await tester.tap(find.text('History'));
        await tester.pumpAndSettle();
        _check(tester, 'history grid');
        await tester.tap(find.byIcon(Icons.view_agenda_outlined));
        await tester.pumpAndSettle();
        _check(tester, 'history list');
        await tester.tap(find.text('Corrections'));
        await tester.pumpAndSettle();
        _check(tester, 'corrections');
      });

      testWidgets('Holidays with my attendance ($tag)', (tester) async {
        addTearDown(tester.view.reset);
        await _pump(tester, size, scale, const CalendarPage());
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
        _check(tester, 'holidays');
      });

      testWidgets('Payroll ($tag)', (tester) async {
        addTearDown(tester.view.reset);
        await _pump(tester, size, scale, const PayrollPage());
        _check(tester, 'payroll');
      });

      testWidgets('Activity log ($tag)', (tester) async {
        addTearDown(tester.view.reset);
        await _pump(tester, size, scale, const SignInActivityPage());
        _check(tester, 'activity');
      });
      testWidgets('Correction forms with date locks ($tag)', (tester) async {
        addTearDown(tester.view.reset);
        final yesterday = DateTime.now().subtract(const Duration(days: 1));
        await _pump(
          tester,
          size,
          scale,
          Scaffold(
            body: Builder(
              builder: (context) => Column(children: [
                TextButton(onPressed: () => showCorrectionSheet(context, missedDate: yesterday), child: const Text('locked')),
                TextButton(onPressed: () => showCorrectionSheet(context), child: const Text('general')),
                TextButton(onPressed: () => showCompOffRequestSheet(context), child: const Text('compoff')),
              ]),
            ),
          ),
        );
        // Opened from a day: the missed day is locked.
        await tester.tap(find.text('locked'));
        await tester.pumpAndSettle();
        _check(tester, 'correction from a day');
        expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
        Navigator.of(tester.element(find.text('Missed day').first)).pop();
        await tester.pumpAndSettle();
        // General button: the missed-day picker is not locked.
        await tester.tap(find.text('general'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Missed day').first);
        await tester.pumpAndSettle();
        _check(tester, 'general correction, missed day');
        expect(find.byIcon(Icons.lock_rounded), findsNothing);
        Navigator.of(tester.element(find.text('Missed day').first)).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.text('compoff'));
        await tester.pumpAndSettle();
        _check(tester, 'comp off request');
      });
    }
  }
}
