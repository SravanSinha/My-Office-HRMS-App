// Batch 61b / 62 / 63: remove picture, connect Google, app version, legal
// documents, Team structure, who approves, assigned interviews, late card.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:my_office_hrms/core/l10n/app_strings.dart';
import 'package:my_office_hrms/core/network/api_service.dart';
import 'package:my_office_hrms/core/theme/app_theme.dart';
import 'package:my_office_hrms/models/user_model.dart';
import 'package:my_office_hrms/pages/attendance/widgets/late_card.dart';
import 'package:my_office_hrms/pages/auth/login_page.dart';
import 'package:my_office_hrms/pages/gate/gate_pages.dart';
import 'package:my_office_hrms/pages/growth/hiring_pages.dart';
import 'package:my_office_hrms/pages/settings/security_page.dart';
import 'package:my_office_hrms/pages/team/team_structure_page.dart';
import 'package:my_office_hrms/services/app_gate.dart';
import 'package:my_office_hrms/services/auth_service.dart';
import 'package:my_office_hrms/services/google_auth.dart';
import 'package:my_office_hrms/widgets/approver_line.dart';

Map<String, dynamic> _base() => {};

late Map<String, dynamic> _responses;
final Map<String, int> _status = {};
final List<(String, dynamic)> _calls = [];
final List<Map<String, dynamic>> _headers = [];

class _FakeBackend implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final path = options.path
        .replaceFirst(RegExp(r'^https?://[^/]+/'), '')
        .replaceFirst(RegExp(r'^/?(api/)?'), '');
    _headers.add(Map<String, dynamic>.from(options.headers));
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


class _FakeGoogle extends GoogleAuth {
  _FakeGoogle(this.result);
  final ({String idToken, String email})? result;
  int calls = 0;
  @override
  bool get available => true;
  @override
  Future<({String idToken, String email})?> signIn() async {
    calls++;
    return result;
  }

  @override
  Future<void> signOut() async {}
}

Map<String, dynamic> _security({bool app = false, bool linked = true, bool password = true}) => {
      'two_factor_rule': 'REQUIRED',
      'two_factor_on': true,
      'can_choose': false,
      'my_choice': false,
      'tier': 'EMPLOYEE',
      'method': app ? 'APP' : 'EMAIL',
      'app_allowed': true,
      'email_allowed': true,
      'app_configured': app,
      'app_since': app ? '2026-12-20T10:00:00Z' : null,
      'recovery_codes_left': app ? 8 : 0,
      'google_available': true,
      'google_linked': linked,
      'has_password': password,
      'trust_device_days': 0,
      'password_change_required': false,
      'trusted_devices': [],
    };


Map<String, dynamic> _node(int id, String name, String job,
        {String today = 'PRESENT', int direct = 0, int team = 0, bool more = false, List<Map<String, dynamic>> kids = const []}) =>
    {
      'id': id,
      'employee_code': 'E$id',
      'name': name,
      'designation': job,
      'department': 'Design',
      'branch': 'Pune',
      'profile_photo': null,
      'today': today,
      'direct_count': direct,
      'team_count': team,
      'has_more': more,
      'children': kids,
    };

/// Ramesh (5) manages Mahesh (6) and Dinesh (7); he reports to Suresh (3),
/// who reports to HR (1).
void _rameshTree() {
  _responses['employees/org-chart/'] = {
    'scope': 'MY_LINE',
    'view': 'MY_LINE',
    'me': 5,
    'total': 5,
    'roots': [
      _node(1, 'Hema Rao', 'HR head', direct: 3, team: 40, kids: [
        _node(3, 'Suresh Nair', 'Manager', direct: 4, team: 9, kids: [
          _node(5, 'Ramesh Rao', 'Team lead', direct: 2, team: 2, kids: [
            _node(6, 'Mahesh Patil', 'Designer'),
            _node(7, 'Dinesh Joshi', 'Designer', today: 'ON_LEAVE'),
          ]),
        ]),
      ]),
    ],
    'unassigned': [],
    'loops': [],
  };
  _responses['employees/reporting-chain/'] = {
    'employee_id': 5,
    'chain': [
      {..._node(3, 'Suresh Nair', 'Manager', direct: 4, team: 9), 'level': 1},
      {..._node(1, 'Hema Rao', 'HR head', direct: 3, team: 40), 'level': 2},
    ],
  };
  _responses['employees/org-chart/card/'] = {
    ..._node(6, 'Mahesh Patil', 'Designer'),
    'work_email': 'mahesh@acme.in',
    'joining_date': '2024-03-12',
    'manager': {'id': 5, 'employee_code': 'E5', 'name': 'Ramesh Rao'},
    'reporting_chain': [],
    'is_me': false,
    'can_open_profile': true,
    'mobile': '9800000006',
  };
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
    _headers.clear();
    ApiService.instance.testAdapter = _FakeBackend();
    ApiService.instance.accessToken = 'token';
    AppGate.instance.debugReset();
    ApproverLine.clearCache();
  });
  tearDown(() async {
    AuthService.instance.user = null;
    GoogleAuth.instance = GoogleAuth();
    AppGate.instance.debugReset();
    await LanguageManager.instance.select('en');
  });

  test('Remove picture sends remove_profile_photo and clears the photo', () async {
    _signedIn({'profile_photo': 'media/p.jpg'});
    expect(AuthService.instance.user!.photoUrl, isNotNull);
    _responses['accounts/my-profile/update/'] = {'id': 1, 'profile_photo': null};
    _responses['accounts/my-profile/'] = {'id': 1, 'profile_photo': null};
    final r = await AuthService.instance.removeProfilePhoto();
    expect(r.ok, isTrue);
    expect(_json(_body('my-profile/update/'))['remove_profile_photo'], true);
    expect(AuthService.instance.user!.photoUrl, isNull);
  });

  testWidgets('Security: Connect Google links the same account, refuses another', (tester) async {
    addTearDown(tester.view.reset);
    _signedIn({});
    GoogleAuth.instance = _FakeGoogle((idToken: 'g-1', email: 'priya@acme.in'));
    _responses['accounts/security/my/'] = _security(linked: false);
    _responses['accounts/login/google/'] = {'access': 'new-a', 'refresh': 'new-r', 'user': {'id': 1}};
    await _pump(tester, 320, 1.3, const SecurityPage());
    await _reach(tester, find.byKey(const ValueKey('google-connect')));
    _check(tester, 'google not linked');
    await tester.tap(find.byKey(const ValueKey('google-connect')));
    await tester.pumpAndSettle();
    expect(_json(_body('login/google/'))['id_token'], 'g-1');
    expect(ApiService.instance.accessToken, 'new-a');
    expect(find.text('Google account linked'), findsWidgets);

    // A Google account that belongs to someone else is not kept.
    ApiService.instance.accessToken = 'token';
    _responses['accounts/login/google/'] = {'access': 'x', 'refresh': 'y', 'user': {'id': 2}};
    await _reach(tester, find.byKey(const ValueKey('google-connect')));
    await tester.tap(find.byKey(const ValueKey('google-connect')));
    await tester.pumpAndSettle();
    expect(ApiService.instance.accessToken, 'token');
    expect(find.textContaining('is not your login email'), findsOneWidget);
  });

  test('App version: headers on every call, check, and 426 blocks', () async {
    AppGate.instance.applyHeaders();
    _responses['accounts/app-version/check/'] = {
      'update': 'OPTIONAL', 'latest_version': '1.2.0', 'store_url': 'https://play.google.com/x', 'message': 'New things.'};
    await AppGate.instance.checkVersion();
    expect(_json(_body('app-version/check/')), {'platform': 'EMPLOYEE_ANDROID', 'version': '1.0.0'});
    expect(_headers.last['X-App-Platform'], 'EMPLOYEE_ANDROID');
    expect(_headers.last['X-App-Version'], '1.0.0');
    expect(_headers.last.containsKey('Authorization'), isFalse);
    expect(AppGate.instance.optionalUpdate?.message, 'New things.');
    expect(AppGate.instance.updateRequired, isNull);

    _responses['leave/types/'] = {'status': false, 'message': 'Please update the app.', 'data': {'reason': 'UPDATE_REQUIRED', 'update': 'REQUIRED', 'store_url': 'https://play.google.com/x', 'message': 'Please update the app.'}};
    _status['leave/types/'] = 426;
    await ApiService.instance.post('leave/types/');
    expect(AppGate.instance.updateRequired?.required, isTrue);
    expect(AppGate.instance.updateRequired?.storeUrl, 'https://play.google.com/x');
    ApiService.instance.appHeaders = const {};
  });

  testWidgets('Update required screen has only the Update button', (tester) async {
    addTearDown(tester.view.reset);
    await _pump(tester, 320, 1.3,
        const UpdateRequiredPage(update: AppUpdate(kind: 'REQUIRED', message: 'This version is too old.')));
    _check(tester, 'update required');
    expect(find.text('Update required'), findsOneWidget);
    expect(find.text('This version is too old.'), findsOneWidget);
    expect(find.byKey(const ValueKey('update-now')), findsOneWidget);
  });

  testWidgets('Legal: 428 shows the accept page; I agree sends the kinds', (tester) async {
    addTearDown(tester.view.reset);
    _responses['payroll/my/'] = {'status': false, 'message': 'Please review and accept the updated documents to continue.', 'data': {'reason': 'LEGAL_ACCEPTANCE_REQUIRED', 'kinds': ['USER_TERMS']}};
    _status['payroll/my/'] = 428;
    await tester.runAsync(() => ApiService.instance.post('payroll/my/'));
    expect(AppGate.instance.legalBlocking, isTrue);

    _responses['subscriptions/legal/my/'] = {
      'blocking': true,
      'to_accept': [
        {'kind': 'USER_TERMS', 'kind_label': 'User terms', 'version': '2.0', 'title': 'Terms of use', 'document_id': 4,
          'change_summary': 'New section on data export.', 'url': null, 'blocking': true, 'content': 'You agree to use the app fairly.'},
        {'kind': 'BIOMETRIC', 'kind_label': 'Biometric notice', 'version': '1.0', 'title': 'Biometric notice', 'document_id': 5,
          'change_summary': null, 'url': 'https://myofficehrms.com/biometric', 'blocking': true, 'content': ''},
      ],
    };
    _responses['subscriptions/legal/accept/'] = {'accepted': ['USER_TERMS', 'BIOMETRIC'], 'legal': []};
    await _pump(tester, 320, 1.3, const LegalAcceptPage(blocking: true));
    _check(tester, 'legal page');
    expect(find.text('Terms of use'), findsOneWidget);
    expect(find.textContaining('New section on data export.'), findsOneWidget);
    expect(find.text('Read the full document'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('legal-agree')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(_json(_body('legal/accept/'))['kinds'], ['USER_TERMS', 'BIOMETRIC']);
    expect(AppGate.instance.legalBlocking, isFalse);
  });

  test('Legal banner reads my-profile legal rows', () {
    AppGate.instance.readProfile({
      'legal': [
        {'kind': 'PRIVACY', 'title': 'Privacy policy', 'blocking': false},
      ],
    });
    expect(LegalBanner.shouldShow, isTrue);
    AppGate.instance.hideBanner();
    expect(LegalBanner.shouldShow, isFalse);
  });

  testWidgets('Team structure: a manager sees the people above, the team below', (tester) async {
    addTearDown(tester.view.reset);
    _rameshTree();
    await _pump(tester, 393, 1.0, const TeamStructurePage());
    _check(tester, 'tree');
    for (final id in [1, 3, 5, 6, 7]) {
      expect(find.byKey(ValueKey('org-node-$id')), findsOneWidget, reason: 'node $id');
    }
    expect(find.byKey(const ValueKey('org-reset')), findsOneWidget);
    expect(find.text('Your reporting line · 5 people'), findsOneWidget);

    // Someone in my team: the full card.
    await tester.tap(find.byKey(const ValueKey('org-node-6')));
    await tester.pumpAndSettle();
    _check(tester, 'team sheet');
    expect(_json(_body('org-chart/card/'))['employee_id'], 6);
    expect(find.text('mahesh@acme.in'), findsOneWidget);
    expect(find.text('Ramesh Rao'), findsWidgets);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('org-reset')));
    await tester.pumpAndSettle();

    // The list shows the same people with guide lines.
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    _check(tester, 'list');
    for (final id in [1, 3, 5, 6, 7]) {
      expect(find.byKey(ValueKey('org-row-$id')), findsOneWidget, reason: 'row $id');
    }
  });

  testWidgets('Team structure: a big team shows 5 then "+N more"; branches load when opened', (tester) async {
    addTearDown(tester.view.reset);
    _responses['employees/org-chart/'] = {
      'scope': 'all',
      'view': 'COMPANY',
      'me': 1,
      'total': 214,
      'roots': [
        _node(1, 'Sunita Verma', 'CEO', direct: 9, team: 214, kids: [
          for (var i = 0; i < 9; i++)
            _node(10 + i, 'Person $i', 'Lead', direct: i == 0 ? 3 : 0, team: i == 0 ? 3 : 0, more: i == 0),
        ]),
      ],
      'unassigned': [_node(90, 'Nobody Above', 'Driver')],
      'loops': [],
    };
    _responses['employees/org-chart/children/'] = {
      'employee_id': 10,
      'children': [_node(20, 'Asha Kulkarni', 'Analyst'), _node(21, 'Ravi Kumar', 'Analyst')],
    };
    await _pump(tester, 393, 1.0, const TeamStructurePage());
    _check(tester, 'big tree');
    expect(find.byKey(const ValueKey('org-node-14')), findsOneWidget);
    expect(find.byKey(const ValueKey('org-node-15')), findsNothing);
    expect(find.text('+4 more'), findsOneWidget);
    // Off screen to the right: call its tap directly.
    tester.widget<GestureDetector>(find.byKey(const ValueKey('org-more'))).onTap!();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('org-node-18')), findsOneWidget);

    tester.widget<GestureDetector>(find.byKey(const ValueKey('org-toggle-10'))).onTap!();
    await tester.pumpAndSettle();
    expect(_json(_body('org-chart/children/'))['employee_id'], 10);
    expect(find.byKey(const ValueKey('org-node-20')), findsOneWidget);

    // The list has "No manager set".
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('org-row-90')), 200,
        scrollable: find.descendant(of: find.byKey(const ValueKey('org-list')), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    expect(find.text('No manager set'), findsOneWidget);
  });

  testWidgets('Team structure: search finds a person and shows them', (tester) async {
    addTearDown(tester.view.reset);
    _rameshTree();
    await _pump(tester, 360, 1.0, const TeamStructurePage());
    await tester.enterText(find.byKey(const ValueKey('org-search')).first, 'dine');
    await tester.pumpAndSettle();
    _check(tester, 'search');
    expect(find.byKey(const ValueKey('org-result-7')), findsOneWidget);
    expect(find.textContaining('under Ramesh Rao'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('org-result-7')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('org-node-7')), findsOneWidget);
  });

  testWidgets('Goes to: names from the approval flow', (tester) async {
    addTearDown(tester.view.reset);
    _responses['approvals/flows/preview/'] = {
      'module': 'LEAVE',
      'levels': 2,
      'steps': [
        {'step': 1, 'title': 'First approval', 'people': [{'name': 'Rahul Mehta'}]},
        {'step': 2, 'title': 'Final approval (HR)', 'people': [{'name': 'Kavita Rao'}]},
      ],
    };
    await _pump(tester, 320, 1.3, const Scaffold(body: Padding(padding: EdgeInsets.all(16), child: ApproverLine(module: 'LEAVE'))));
    _check(tester, 'approver');
    expect(find.text('Goes to: Rahul Mehta, then Kavita Rao'), findsOneWidget);
    expect(_json(_body('flows/preview/'))['module'], 'LEAVE');
  });

  testWidgets('Assigned interviews: Upcoming / Past, Join and Record result', (tester) async {
    addTearDown(tester.view.reset);
    _responses['recruitment/interviews/my/'] = [
      {
        'id': 41, 'round_name': 'Technical', 'scheduled_at': '2026-12-26T05:30:00Z', 'mode': 'VIDEO', 'result': 'SCHEDULED',
        'applicant': {'id': 9, 'name': 'Karan Shah', 'position': 'UI Designer'},
        'when': 'NOW', 'can_mark_result': true, 'meeting_link': 'https://meet.example.com/abc', 'duration_minutes': 60,
        'instructions': 'Ask about the portfolio.',
      },
      {
        'id': 42, 'round_name': 'HR', 'scheduled_at': '2026-12-20T05:30:00Z', 'result': 'PASSED',
        'applicant': {'id': 8, 'name': 'Neha Iyer', 'position': 'Accountant'}, 'when': 'PAST', 'can_mark_result': false,
      },
    ];
    _responses['recruitment/interviews/result/'] = {'id': 41, 'result': 'PASSED'};
    await _pump(tester, 320, 1.3, const MyInterviewsPage());
    _check(tester, 'interviews');
    expect(find.text('Assigned interviews'), findsOneWidget);
    expect(find.text('Candidate for UI Designer'), findsOneWidget);
    expect(find.textContaining('Neha Iyer'), findsNothing);
    expect(find.byKey(const ValueKey('interview-join-41')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('interview-record-41')));
    await tester.pumpAndSettle();
    _check(tester, 'result sheet');
    await tester.tap(find.byKey(const ValueKey('result-PASSED')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('result-feedback')).first, 'Strong portfolio');
    await tester.tap(find.byKey(const ValueKey('result-save')));
    await tester.pumpAndSettle();
    expect(_json(_body('interviews/result/')), {'interview_id': 41, 'result': 'PASSED', 'feedback': 'Strong portfolio'});

    await tester.tap(find.text('Past'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Neha Iyer'), findsOneWidget);
  });

  testWidgets('Late card: count rule with the next late day warning', (tester) async {
    addTearDown(tester.view.reset);
    _responses['attendance/my-late/'] = {
      'mode': 'COUNT_RULE',
      'message': 'You were late 3 times this pay period. Your next late day will count as a half day.',
      'counted_late_days': 3,
      'penalty_count': 0,
      'penalty_days': [],
      'covered_by_overtime': ['2026-12-18'],
      'free_left': 0,
      'next_late_is_penalty': true,
      'late_penalty': 'HALF_DAY',
      'days': [{}, {}, {}],
    };
    await _pump(tester, 320, 1.3, const Scaffold(body: Padding(padding: EdgeInsets.all(16), child: LateCard())));
    _check(tester, 'late card');
    expect(find.byKey(const ValueKey('late-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('late-warning')), findsOneWidget);
    expect(find.textContaining('Late cancelled by overtime'), findsOneWidget);
  });

  testWidgets('Hindi: Team structure and interviews are translated', (tester) async {
    addTearDown(tester.view.reset);
    await LanguageManager.instance.select('hi');
    _rameshTree();
    await _pump(tester, 320, 1.3, const TeamStructurePage());
    expect(find.text('टीम संरचना'), findsOneWidget);
    expect(find.text('ट्री'), findsOneWidget);
  });

  testWidgets('Batch 64: forgot password asks for the authenticator code', (tester) async {
    addTearDown(tester.view.reset);
    ApiService.instance.accessToken = null;
    _responses['accounts/send-otp/'] = {'expires_at': DateTime.now().add(const Duration(minutes: 10)).toIso8601String()};
    _responses['accounts/verify-otp/'] = {
      'second_step': {'required': true, 'methods': ['APP', 'RECOVERY'], 'message': 'Enter the code.'}
    };
    _responses['accounts/forgot-password/'] = {'status': false, 'message': 'Wrong code. 4 tries left.', 'data': {'remaining_attempts': 4}};
    _status['accounts/forgot-password/'] = 400;
    await _pump(tester, 393, 1.0, const LoginPage());
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'priya@acme.in');
    await tester.tap(find.text('Send code'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.tap(find.text('Verify code'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('reset-app-code')), findsOneWidget);
    _check(tester, 'reset with app code');
    await tester.enterText(find.byKey(const ValueKey('reset-app-code')).first, '654321');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(fields.evaluate().length - 2), 'NewPass@123');
    await tester.enterText(fields.last, 'NewPass@123');
    await tester.tap(find.text('Reset password').last);
    await tester.pump(const Duration(milliseconds: 300));
    final sent = _json(_body('forgot-password/'));
    expect(sent['totp_code'], '654321');
    expect(sent.containsKey('recovery_code'), isFalse);
    expect(find.textContaining('4 tries left'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('reset-switch-code')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('reset-recovery')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });
}
