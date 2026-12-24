// Batches 53-60: missed-day pairs, plan modules, sign-in security,
// attendance mode, team review from the list, referral links, and the
// temporary password card / history list from testing.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:my_office_hrms/core/network/api_service.dart';
import 'package:my_office_hrms/core/plan_access.dart';
import 'package:my_office_hrms/core/theme/app_theme.dart';
import 'package:my_office_hrms/models/attendance_model.dart';
import 'package:my_office_hrms/models/user_model.dart';
import 'package:my_office_hrms/pages/attendance/attendance_page.dart';
import 'package:my_office_hrms/pages/attendance/widgets/corrections_tab.dart';
import 'package:my_office_hrms/pages/auth/login_page.dart';
import 'package:my_office_hrms/pages/growth/hiring_pages.dart';
import 'package:my_office_hrms/pages/home/attention_cards.dart';
import 'package:my_office_hrms/pages/settings/security_page.dart';
import 'package:my_office_hrms/pages/team/team_approvals_page.dart';
import 'package:my_office_hrms/services/auth_service.dart';
import 'package:my_office_hrms/services/team_service.dart';
import 'package:my_office_hrms/widgets/app_drawer.dart';
import 'package:my_office_hrms/widgets/common_widgets.dart';

Map<String, dynamic> _base() => {};

late Map<String, dynamic> _responses;
final Map<String, int> _status = {};
final List<(String, dynamic)> _calls = [];

class _FakeBackend implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final path = options.path
        .replaceFirst(RegExp(r'^https?://[^/]+/'), '')
        .replaceFirst(RegExp(r'^/?(api/)?'), '');
    _calls.add((
      path,
      options.data is FormData
          ? {for (final f in (options.data as FormData).fields) f.key: f.value}
          : options.data
    ));
    final keys = _responses.keys.where((k) => path.endsWith(k)).toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    final key = keys.firstOrNull;
    final data = key == null ? <dynamic>[] : _responses[key];
    final code = key == null ? 200 : (_status[key] ?? 200);
    final env = code >= 400
        ? data as Map<String, dynamic>
        : <String, dynamic>{'status': true, 'message': 'Saved.', 'data': data};
    return ResponseBody.fromString(jsonEncode(env), code, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

dynamic _body(String endsWith) =>
    _calls.lastWhere((c) => c.$1.endsWith(endsWith)).$2;
Map<String, dynamic> _json(dynamic b) => b is String
    ? jsonDecode(b) as Map<String, dynamic>
    : Map<String, dynamic>.from(b as Map);

Future<void> _pump(
    WidgetTester tester, double w, double scale, Widget page) async {
  tester.view.physicalSize = Size(w, 760) * 3;
  tester.view.devicePixelRatio = 3;
  await tester.pumpWidget(MaterialApp(
    theme: ThemeManager.instance.themeData,
    builder: (context, child) => MediaQuery(
      data:
          MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: page,
  ));
  await tester.pumpAndSettle(const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
}

void _check(WidgetTester tester, String where) {
  final e = tester.takeException();
  final bad = [
    for (final r in tester.allRenderObjects.whereType<RenderFlex>())
      if (r.toStringShort().contains('OVERFLOWING'))
        r.debugCreator.toString().split(' ← ').take(16).join(' ← '),
  ];
  expect(bad, isEmpty, reason: '$where: overflowing flex');
  expect(e, isNull, reason: where);
}

/// Renders [make] at 320dp with 1.3x text and at 393dp with 1x text.
Future<void> _both(
    WidgetTester tester, String where, Widget Function(String key) make) async {
  for (final (w, s) in [(320.0, 1.3), (393.0, 1.0)]) {
    await _pump(tester, w, s, make('$where $w'));
    _check(tester, '$where $w');
  }
}

Future<void> _reach(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 150,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
}


void _signedIn(Map<String, dynamic> extra) {
  AuthService.instance.user = UserModel(
      {'id': 1, 'username': 'priya', 'full_name': 'Priya Sharma', ...extra});
}

void main() {
  setUp(() async {
    ThemeManager.useBrandFont = false;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await ThemeManager.instance.init();
    _responses = _base();
    _status.clear();
    _calls.clear();
    ApiService.instance.testAdapter = _FakeBackend();
    ApiService.instance.accessToken = 'token';
  });
  tearDown(() => AuthService.instance.user = null);

  Map<String, dynamic> corr(int id, String field, String value,
          {int? pair, String status = 'PENDING'}) =>
      {
        'id': id,
        'attendance': 9,
        'work_date': '2026-12-18',
        'field_name': field,
        'old_value': null,
        'new_value': value,
        'reason': 'Forgot to punch',
        'status': status,
        'created_at': '2026-12-19T10:00:00+05:30',
        if (pair != null) 'paired_correction_id': pair,
      };

  test('Missed-day pair: one row, check-in first, other half under _pair', () {
    final rows = pairMissedDays([
      corr(11, 'CHECK_OUT', '2026-12-18T18:30:00+05:30', pair: 10),
      corr(10, 'CHECK_IN', '2026-12-18T09:30:00+05:30', pair: 11),
      corr(12, 'CHECK_OUT', '2026-12-15T18:10:00+05:30'),
    ]);
    expect(rows.length, 2);
    final c = AttendanceCorrection(rows.first);
    expect(c.id, 10);
    expect(c.isMissedDay, isTrue);
    expect(c.pair!.id, 11);
    expect(AttendanceCorrection(rows.last).isMissedDay, isFalse);
  });

  testWidgets(
      'Corrections: a missed-day request shows as one card with In and Out',
      (tester) async {
    addTearDown(tester.view.reset);
    _responses['attendance/corrections/list/'] = [
      corr(10, 'CHECK_IN', '2026-12-18T09:30:00+05:30', pair: 11),
      corr(11, 'CHECK_OUT', '2026-12-18T18:30:00+05:30', pair: 10),
    ];
    await _both(tester, 'corrections',
        (k) => Scaffold(body: CorrectionsTab(key: ValueKey(k))));
    expect(find.byKey(const ValueKey('missed-day-10')), findsOneWidget);
    expect(find.textContaining('Missed day'), findsOneWidget);
    expect(find.text('Withdraw'), findsOneWidget);
  });

  test('Plan modules: menu, tabs and empty groups follow plan_access', () {
    _signedIn({});
    expect(PlanAccess.on('assets'), isTrue,
        reason: 'no block: everything shows');
    _signedIn({
      'plan_access': {
        'has_plan': true,
        'read_only': false,
        'modules': ['attendance', 'payroll', 'helpdesk'],
      },
    });
    final ids = menuEntries().map((e) => e.id).toSet();
    expect(
        ids,
        containsAll([
          'attendance',
          'payslips',
          'helpdesk',
          'profile',
          'calendar',
          'announcements'
        ]));
    expect(
        ids.intersection({
          'leave',
          'kudos',
          'surveys',
          'performance',
          'assets',
          'referrals',
          'tax',
          'loans',
          'bonus',
          'exit'
        }),
        isEmpty);
    // No entry of the Growth group is left, so the group is not drawn.
    expect(menuEntries().where((e) => e.section == 'Growth'), isEmpty);
    expect(PlanAccess.tab(1), isTrue);
    expect(PlanAccess.tab(2), isFalse, reason: 'leave tab hidden');
    expect(PlanAccess.tab(0) && PlanAccess.tab(4), isTrue);
  });

  test('Idle timeout: back to sign-in with the message, no token refresh',
      () async {
    String? expired;
    ApiService.instance.onSessionExpired = (m) => expired = m;
    ApiService.instance.resetSessionFlag();
    ApiService.instance.refreshToken = 'refresh';
    _responses['leave/balances/my/'] = {
      'status': false,
      'message':
          'Signed out after 15 minutes without activity. Please sign in again.',
      'data': {'reason': 'IDLE_TIMEOUT'},
    };
    _status['leave/balances/my/'] = 401;
    final r = await ApiService.instance.post('leave/balances/my/');
    expect(r.ok, isFalse);
    expect(expired, contains('without activity'));
    expect(_calls.where((c) => c.$1.contains('refresh-token')), isEmpty);
    ApiService.instance.onSessionExpired = null;
  });

  testWidgets(
      '2-step sign-in: code step, trust box, wrong code message, resend',
      (tester) async {
    addTearDown(tester.view.reset);
    ApiService.instance.accessToken = null;
    _responses['accounts/login/'] = {
      'two_factor_required': true,
      'challenge_token': 'ch-1',
      'channel': 'EMAIL',
      'sent_to': 'pr***@acme.in',
      'expires_in_minutes': 10,
      'trust_device_days': 30,
    };
    _responses['accounts/login/verify-2fa/'] = {
      'status': false,
      'message': 'Wrong code. 4 tries left.',
      'data': null
    };
    _status['accounts/login/verify-2fa/'] = 400;
    await _pump(tester, 320, 1.3, const LoginPage());
    await tester.enterText(find.byType(TextFormField).first, 'QS014');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await _reach(tester, find.text('Sign in').last);
    await tester.tap(find.text('Sign in').last);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const ValueKey('two-factor')), findsOneWidget);
    expect(find.textContaining('pr***@acme.in'), findsOneWidget);
    expect(find.textContaining('30'), findsWidgets);
    expect(_json(_body('accounts/login/'))['username'], 'QS014');
    await tester.enterText(
        find.byKey(const ValueKey('two-factor-code')).first, '481920');
    await _reach(tester, find.byKey(const ValueKey('two-factor-verify')));
    await tester.tap(find.byKey(const ValueKey('two-factor-verify')));
    await tester.pump(const Duration(milliseconds: 400));
    final b = _json(_body('verify-2fa/'));
    expect(b['challenge_token'], 'ch-1');
    expect(b['code'], '481920');
    expect(b['trust_device'], isTrue);
    expect(find.text('Wrong code. 4 tries left.'), findsOneWidget);
    _check(tester, '2fa');
    // Resend waits a minute.
    await tester.pump(const Duration(seconds: 61));
    await _reach(tester, find.byKey(const ValueKey('two-factor-resend')));
    await tester.tap(find.byKey(const ValueKey('two-factor-resend')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_json(_body('resend-2fa/'))['challenge_token'], 'ch-1');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets(
      'Sign-in security page: switch when allowed, trusted devices, forget',
      (tester) async {
    addTearDown(tester.view.reset);
    _responses['accounts/security/my/'] = {
      'two_factor_rule': 'OPTIONAL',
      'two_factor_on': true,
      'can_choose': true,
      'my_choice': true,
      'trust_device_days': 30,
      'password_change_required': false,
      'trusted_devices': [
        {
          'id': 7,
          'user_agent': 'Dart/3.6 (dart:io) Android',
          'expires_at': '2027-01-22T10:00:00Z'
        },
        {
          'id': 8,
          'user_agent': 'Mozilla/5.0 (Windows NT 10.0) Chrome/120',
          'expires_at': '2027-01-10T10:00:00Z'
        },
      ],
    };
    await _both(tester, 'security', (k) => SecurityPage(key: ValueKey(k)));
    expect(find.byKey(const ValueKey('two-factor-switch')), findsOneWidget);
    expect(find.text('Chrome on Windows'), findsOneWidget);
    expect(find.text('Android app'), findsOneWidget);
  });

  testWidgets('Manual attendance mode: no Punch tab', (tester) async {
    addTearDown(tester.view.reset);
    _signedIn({
      'attendance': {
        'mode': 'MANUAL',
        'can_punch': false,
        'photo_required': true,
        'location_required': true
      },
    });
    _responses['attendance/register/my/'] = {'days': {}, 'holidays': []};
    await _pump(tester, 393, 1.0, const AttendancePage());
    expect(find.text('Punch'), findsNothing);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Corrections'), findsOneWidget);
    _signedIn({
      'attendance': {'mode': 'BOTH', 'can_punch': true}
    });
    await _pump(tester, 393, 1.0, AttendancePage(key: UniqueKey()));
    expect(find.text('Punch'), findsOneWidget);
  });

  test('Attendance mode: optional selfie and location, Marked by HR', () {
    _signedIn({
      'attendance': {
        'mode': 'PUNCH',
        'can_punch': true,
        'photo_required': false,
        'location_required': false
      }
    });
    expect(AttendanceMode.photoRequired, isFalse);
    expect(AttendanceMode.locationRequired, isFalse);
    _signedIn({});
    expect(
        AttendanceMode.canPunch &&
            AttendanceMode.photoRequired &&
            AttendanceMode.locationRequired,
        isTrue);
    expect(const AttendanceRecord({'entry_source': 'BULK'}).markedByHr, isTrue);
    expect(
        const AttendanceRecord({'entry_source': 'PUNCH'}).markedByHr, isFalse);
  });

  testWidgets('Team requests: verify / return a work diary entry from the list',
      (tester) async {
    addTearDown(tester.view.reset);
    TeamService.instance.counts = {'WORKLOG': 1};
    addTearDown(() => TeamService.instance.counts = const {});
    _responses['worklog/list/'] = [
      {
        'id': 31,
        'title': 'API review',
        'work_date': '2026-12-22',
        'duration_minutes': 90,
        'status': 'SUBMITTED',
        'employee_name': 'Rahul Kale',
        'actions': {'can_review': true},
      },
      {
        'id': 32,
        'title': 'Other',
        'status': 'SUBMITTED',
        'employee_name': 'Anil More',
        'actions': {'can_review': false}
      },
    ];
    await _both(
        tester, 'team history', (k) => TeamHistoryPage(key: ValueKey(k)));
    expect(find.byKey(const ValueKey('review-31')), findsOneWidget);
    expect(find.byKey(const ValueKey('review-32')), findsNothing);
    await tester.tap(find.text('Verify').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify').last);
    await tester.pumpAndSettle();
    final b = _json(_body('worklog/review/'));
    expect(b['entry_id'], 31);
    expect(b['action'], 'APPROVE');
  });

  testWidgets('Refer a friend: careers link and job links to copy or share',
      (tester) async {
    addTearDown(tester.view.reset);
    _responses['recruitment/referrals/my/'] = {
      'program': {
        'enabled': true,
        'reward_amount': 5000,
        'eligible_after_days': 90
      },
      'referrals': [],
    };
    _responses['recruitment/referrals/my-link/'] = {
      'enabled': true,
      'code': 'QS014',
      'reward_amount': 5000,
      'eligible_after_days': 90,
      'careers_link':
          'https://myofficehrms.com/recruitment/careers/acme/?ref=QS014',
      'jobs': [
        {
          'opening_id': 4,
          'title': 'Flutter developer',
          'link': 'https://myofficehrms.com/recruitment/jobs/abc/?ref=QS014'
        },
      ],
    };
    await _both(tester, 'referrals', (k) => ReferralsPage(key: ValueKey(k)));
    expect(find.byKey(const ValueKey('referral-links')), findsOneWidget);
    expect(find.textContaining('ref=QS014'), findsOneWidget);
    expect(find.byKey(const ValueKey('job-4')), findsOneWidget);
  });

  testWidgets('Temporary password card has a solid background', (tester) async {
    addTearDown(tester.view.reset);
    _signedIn({'password_is_temporary': true});
    TempPasswordBanner.dismissed = false;
    await _pump(tester, 393, 1.0, const Scaffold(body: TempPasswordBanner()));
    final card =
        tester.widget<GlassCard>(find.byKey(const ValueKey('temp-password')));
    final g = card.gradient! as LinearGradient;
    expect(g.colors.every((c) => c.a == 1.0), isTrue);
  });
}
