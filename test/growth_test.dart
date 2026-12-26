// Batches 44-51: profile extras, performance, kudos, polls, hiring help and
// the small changes. Screens render on a narrow phone with big text and on a
// normal phone, and the requests carry what the backend expects.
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
import 'package:my_office_hrms/models/notification_model.dart';
import 'package:my_office_hrms/models/user_model.dart';
import 'package:my_office_hrms/pages/auth/login_page.dart';
import 'package:my_office_hrms/pages/growth/hiring_pages.dart';
import 'package:my_office_hrms/pages/growth/kudos_page.dart';
import 'package:my_office_hrms/pages/growth/performance_page.dart';
import 'package:my_office_hrms/pages/growth/surveys_page.dart';
import 'package:my_office_hrms/pages/home/attention_cards.dart';
import 'package:my_office_hrms/pages/payroll/payroll_page.dart';
import 'package:my_office_hrms/pages/profile/address_editor.dart';
import 'package:my_office_hrms/pages/profile/profile_extras_pages.dart';
import 'package:my_office_hrms/pages/profile/profile_page.dart';
import 'package:my_office_hrms/pages/projects/projects_page.dart';
import 'package:my_office_hrms/services/auth_service.dart';
import 'package:my_office_hrms/services/growth_service.dart';
import 'package:my_office_hrms/services/leave_service.dart';
import 'package:my_office_hrms/widgets/common_widgets.dart';
import 'package:my_office_hrms/widgets/rating_widgets.dart';

Map<String, dynamic> _person(int id, String name, String code) =>
    {'id': id, 'name': name, 'employee_code': code, 'department': 'Design', 'photo': null};

Map<String, dynamic> _base() => {
      'employees/my-documents/': {
        'to_acknowledge': 1,
        'documents': [
          {'id': 1, 'title': 'Code of conduct 2026 for every employee of the company', 'document_type': 'POLICY', 'document_type_label': 'Policy', 'file': 'docs/coc.pdf', 'requires_acknowledgement': true, 'acknowledged_at': null, 'created_at': '2026-12-10T10:00:00+05:30'},
          {'id': 2, 'title': 'Passport', 'document_type': 'ID_PROOF', 'document_type_label': 'ID proof', 'file': 'docs/p.pdf', 'expiry_date': '2026-11-02', 'is_expired': true, 'created_at': '2026-01-10T10:00:00+05:30'},
          {'id': 3, 'title': 'Offer letter', 'document_type': 'LETTER', 'document_type_label': 'Letter', 'file': 'docs/o.pdf', 'requires_acknowledgement': true, 'acknowledged_at': '2026-06-03T10:00:00+05:30', 'created_at': '2026-06-01T10:00:00+05:30'},
          {'id': 4, 'title': 'Old ID scan', 'document_type': 'OTHER', 'document_type_label': 'Other', 'file': null, 'created_at': '2025-06-01T10:00:00+05:30'},
        ],
      },
      'employees/my-documents/acknowledge/': {'id': 1},
      'employees/my-history/': [
        {'id': 1, 'event_type': 'CONVERSION', 'event_label': 'Converted to Full-time', 'effective_date': '2027-04-01', 'changes': [{'field': 'employment_type', 'label': 'Job type', 'old': 'Intern', 'new': 'Full-time'}]},
        {'id': 2, 'event_type': 'PROMOTION', 'event_label': 'Promoted to Designer II', 'effective_date': '2026-10-01', 'letter': 'l.pdf', 'changes': []},
        {'id': 3, 'event_type': 'JOINING', 'event_label': 'Joined as Intern', 'effective_date': '2026-06-02', 'note': 'Mumbai office', 'changes': []},
      ],
      'employees/change-requests/fields/': [
        {'field': 'last_name', 'label': 'Last name', 'current': 'Sharmaa', 'needs_proof': true, 'pending': false},
        {'field': 'mobile', 'label': 'Mobile', 'current': '9820011223', 'needs_proof': false, 'pending': false},
        {'field': 'date_of_birth', 'label': 'Date of birth', 'current': '1999-02-03', 'needs_proof': true, 'pending': false},
        {'field': 'bank_account_number', 'label': 'Bank account number', 'current': 'XXXX1234', 'needs_proof': true, 'pending': true},
        {'field': 'address', 'label': 'Address', 'current': 'Flat 12, Shanti Niwas, Kothrud', 'needs_proof': false, 'pending': false},
        {'field': 'state', 'label': 'State', 'current': 'Maharashtra', 'needs_proof': false, 'pending': false},
        {'field': 'district', 'label': 'District', 'current': 'Pune', 'needs_proof': false, 'pending': false},
        {'field': 'taluka', 'label': 'Taluka', 'current': 'Mulshi', 'needs_proof': false, 'pending': false},
        {'field': 'pincode', 'label': 'Pincode', 'current': '411029', 'needs_proof': false, 'pending': false},
      ],
      'employees/colleagues/': [
        {'id': 61, 'employee_code': 'QS022', 'name': 'Rohan Joshi', 'designation': 'Developer', 'department': 'Engineering', 'profile_photo': null},
      ],
      'employees/department/list/': [
        {'id': 3, 'name': 'Engineering', 'code': 'ENG'},
        {'id': 4, 'name': 'Design', 'code': 'DES'},
      ],
      'location_master/states/list/': [
        {'id': 27, 'state_code': 'MH', 'state_name': 'Maharashtra'},
        {'id': 29, 'state_code': 'KA', 'state_name': 'Karnataka'},
        {'id': 30, 'state_code': 'GA', 'state_name': 'Goa'},
      ],
      'location_master/districts/list/': [
        {'id': 521, 'state_id': 27, 'district_name': 'Pune'},
        {'id': 522, 'state_id': 27, 'district_name': 'Satara'},
      ],
      'location_master/talukas/list/': [
        {'id': 4180, 'state_id': 27, 'district_id': 521, 'taluka_name': 'Haveli'},
        {'id': 4181, 'state_id': 27, 'district_id': 521, 'taluka_name': 'Mulshi'},
        {'id': 4182, 'state_id': 27, 'district_id': 521, 'taluka_name': 'Pune City'},
      ],
      'location_master/pincode/lookup/': {
        'found': true, 'pincode': '411038', 'state': 'Maharashtra', 'state_id': 27, 'district': 'Pune', 'district_id': 521,
        'taluka_options': [{'id': 4180, 'name': 'Haveli', 'district_id': 521}, {'id': 4182, 'name': 'Pune City', 'district_id': 521}],
        'localities': ['Kothrud', 'Paud Road'],
        'post_offices': [
          {'name': 'Kothrud S.O', 'locality': 'Kothrud', 'office_type': 'SO', 'office_type_label': 'Sub office', 'taluka': 'Haveli', 'taluka_id': 4180, 'district_id': 521},
          {'name': 'Paud Road B.O', 'locality': 'Paud Road', 'office_type': 'BO', 'office_type_label': 'Branch office', 'taluka': 'Pune City', 'taluka_id': 4182, 'district_id': 521},
        ],
      },
      'location_master/pincode/search/': [
        {'pincode': '411038', 'locality': 'Kothrud', 'taluka': 'Haveli', 'district': 'Pune', 'state': 'Maharashtra', 'taluka_id': 4180, 'district_id': 521, 'state_id': 27},
        {'pincode': '411029', 'locality': 'Kothrud Depot', 'taluka': 'Haveli', 'district': 'Pune', 'state': 'Maharashtra', 'taluka_id': 4180, 'district_id': 521, 'state_id': 27},
      ],
      'employees/change-requests/my/': [
        {'id': 7, 'status': 'PENDING', 'reason': 'Spelling mistake in my surname', 'created_at': '2026-12-12T10:00:00+05:30', 'changes': [{'field': 'last_name', 'label': 'Last name', 'old': 'Sharmaa', 'new': 'Sharma'}]},
        {'id': 6, 'status': 'REJECTED', 'reason': 'New number', 'review_note': 'Please attach the bill', 'reviewed_by_name': 'HR team', 'created_at': '2026-11-12T10:00:00+05:30', 'changes': [{'field': 'mobile', 'label': 'Mobile', 'old': '9820011223', 'new': '9820099999'}]},
      ],
      'employees/change-requests/create/': {'id': 8},
      'employees/change-requests/cancel/': {'id': 7},
      'performance/my/reviews/': [
        {'id': 21, 'cycle': {'id': 3, 'name': 'H2 2026', 'status': 'ACTIVE'}, 'employee': _person(1, 'Priya Sharma', 'QS014'), 'status': 'PENDING_SELF', 'status_label': 'Self review'},
        {'id': 20, 'cycle': {'id': 2, 'name': 'H1 2026', 'status': 'CLOSED'}, 'employee': _person(1, 'Priya Sharma', 'QS014'), 'status': 'FINAL', 'status_label': 'Final', 'self_rating': 4, 'manager_rating': 4, 'final_rating': 4},
      ],
      'performance/reviews/detail/': {
        'id': 21, 'cycle': {'id': 3, 'name': 'H2 2026', 'status': 'ACTIVE'}, 'employee': _person(1, 'Priya Sharma', 'QS014'),
        'status': 'PENDING_SELF', 'status_label': 'Self review',
        'goals': [
          {'id': 1, 'title': 'Ship the onboarding redesign for the mobile and web apps', 'target': 'Live by 15 Dec', 'weight': 40, 'progress': 80, 'status': 'ACTIVE'},
          {'id': 2, 'title': 'Design system v2', 'weight': 30, 'progress': 55, 'status': 'ACTIVE'},
          {'id': 3, 'title': 'Mentor one intern', 'weight': 30, 'progress': 100, 'status': 'ACHIEVED'},
        ],
        'can': {'self_review': true, 'manager_review': false, 'edit_goals': true},
      },
      'performance/reviews/self/': {'id': 21},
      'performance/reviews/team/': [],
      'projects/task/detail/': {
        'id': 5, 'title': 'Fix payslip PDF header', 'status': 'DONE', 'priority': 'HIGH', 'project_id': 9, 'project_name': 'Payroll revamp',
        'assigned_to_details': {'id': 44, 'name': 'Amit Kumar'}, 'on_time': true,
      },
      'projects/my-project-detail/': {'id': 9, 'project_name': 'Payroll revamp', 'my_role': {'is_project_head': true}, 'is_project_head': true},
      'projects/task/rate/': {'id': 5, 'rating': 5},
      'engagement/recognition/feed/': [
        {'id': 1, 'giver': _person(44, 'Amit Kumar', 'QS009'), 'receiver': _person(1, 'Priya Sharma', 'QS014'), 'badge': 'GO_GETTER', 'badge_label': 'Go-getter', 'message': 'Thanks for staying late to fix the payslip bug before the run!', 'is_public': true, 'likes': 12, 'liked_by_me': true, 'created_at': '2026-12-15T10:00:00+05:30'},
        {'id': 2, 'giver': _person(45, 'Neha Srinivasan-Iyer', 'QS020'), 'receiver': _person(46, 'Sana Mohammed Khan', 'QS031'), 'badge': 'TEAM_PLAYER', 'badge_label': 'Team player', 'message': 'Amazing turnaround on the client tickets this week.', 'is_public': true, 'likes': 5, 'liked_by_me': false, 'created_at': '2026-12-14T10:00:00+05:30'},
      ],
      'engagement/recognition/like/': {'id': 2, 'giver': _person(45, 'Neha', 'QS020'), 'receiver': _person(46, 'Sana', 'QS031'), 'badge': 'TEAM_PLAYER', 'badge_label': 'Team player', 'message': 'x', 'likes': 6, 'liked_by_me': true},
      'engagement/recognition/badges/': {
        'enabled': true, 'monthly_limit': 5, 'left_this_month': 2,
        'badges': [
          {'badge': 'GO_GETTER', 'label': 'Go-getter'},
          {'badge': 'TEAM_PLAYER', 'label': 'Team player'},
          {'badge': 'INNOVATOR', 'label': 'Innovator'},
          {'badge': 'PROBLEM_SOLVER', 'label': 'Problem solver'},
          {'badge': 'STAR', 'label': 'Star'},
          {'badge': 'THANK_YOU', 'label': 'Thank you'},
        ],
      },
      'engagement/recognition/give/': {'id': 9, 'giver': _person(1, 'Priya', 'QS014'), 'receiver': _person(44, 'Amit', 'QS009'), 'badge': 'STAR', 'badge_label': 'Star', 'message': 'Thanks!'},
      'engagement/recognition/my/': {'received': [], 'given': [], 'received_count': 3, 'given_count': 1, 'badges': [{'badge': 'STAR', 'label': 'Star', 'count': 2}]},
      'engagement/recognition/leaderboard/': {
        'top_received': [{'employee': _person(44, 'Amit Kumar', 'QS009'), 'count': 7}, {'employee': _person(1, 'Priya Sharma', 'QS014'), 'count': 3}],
        'top_given': [{'employee': _person(45, 'Neha', 'QS020'), 'count': 9}],
        'total': 21,
      },
      'engagement/my/surveys/': [
        {'id': 4, 'kind': 'POLL', 'title': 'Team outing date', 'status': 'ACTIVE', 'is_anonymous': true, 'question_count': 1, 'answered': false, 'closes_at': '2026-12-20T18:00:00+05:30'},
        {'id': 3, 'kind': 'SURVEY', 'title': 'Workplace happiness survey for the second half of 2026', 'status': 'ACTIVE', 'question_count': 6, 'answered': true},
      ],
      'engagement/surveys/detail/': {
        'id': 4, 'kind': 'POLL', 'title': 'Team outing date', 'status': 'ACTIVE', 'is_anonymous': true, 'can_answer': true, 'answered': false,
        'questions': [
          {'id': 10, 'order': 1, 'text': 'Which Saturday works for you?', 'qtype': 'SINGLE', 'options': ['21 December', '4 January', '11 January'], 'required': true},
          {'id': 11, 'order': 2, 'text': 'How excited are you?', 'qtype': 'RATING', 'options': [], 'required': true},
          {'id': 12, 'order': 3, 'text': 'Anything else?', 'qtype': 'TEXT', 'options': [], 'required': false},
        ],
      },
      'engagement/surveys/submit/': {'id': 4, 'answered': true, 'can_see_results': true},
      'recruitment/interviews/my/': [
        {'id': 31, 'round_name': 'Round 2', 'scheduled_at': '2026-12-15T15:00:00+05:30', 'mode': 'VIDEO', 'applicant': {'id': 8, 'applicant_code': 'APP-08', 'name': 'Rohan Verma', 'position': 'UI Designer'}},
      ],
      'recruitment/interview-criteria/list/': [
        {'id': 1, 'name': 'Design skills', 'description': 'Portfolio and craft'},
        {'id': 2, 'name': 'Communication'},
        {'id': 3, 'name': 'Problem solving'},
      ],
      'recruitment/interviews/scorecard/': {'id': 31},
      'recruitment/referrals/my/': {
        'program': {'enabled': true, 'reward_amount': 10000, 'eligible_after_days': 90},
        'referrals': [
          {'applicant_id': 1, 'name': 'Sneha Patil', 'applied_on': '2026-08-02', 'stage': 'HIRED', 'status': 'HIRED', 'reward': {'id': 1, 'status': 'APPROVED', 'status_label': 'Approved', 'amount': 10000}},
          {'applicant_id': 2, 'name': 'Karan Joshi', 'applied_on': '2026-10-20', 'stage': 'HIRED', 'status': 'HIRED', 'reward': {'id': 2, 'status': 'PENDING', 'status_label': 'Pending', 'amount': 10000, 'eligible_on': '2027-02-14'}},
          {'applicant_id': 3, 'name': 'Arjun Rao', 'applied_on': '2026-12-01', 'stage': 'INTERVIEW', 'status': 'ACTIVE', 'reward': null},
        ],
      },
      'payroll/my/payslips/detail/': {
        'id': 7, 'payroll_month': 'Nov 2026', 'period_start': '2026-11-01', 'period_end': '2026-11-30', 'gross_earnings': 40580, 'net': 39000,
        'line_items': [
          {'component_code': 'BASIC', 'component_name': 'Basic', 'component_type': 'EARNING', 'amount': 25000},
          {'component_code': 'HRA', 'component_name': 'HRA', 'component_type': 'EARNING', 'amount': 12500},
          {
            'component_code': 'OFF_DAY_PAY', 'component_name': 'Off-day work pay', 'component_type': 'EARNING', 'amount': 3080,
            'calculation_details': {
              'explanation': 'Automatic, nothing to apply for.',
              'days': [
                {'date': '2026-11-09', 'day_type': 'WEEKLY_OFF', 'days': 1, 'multiplier': 1, 'amount': 1026.67},
                {'date': '2026-11-12', 'day_type': 'HOLIDAY', 'days': 1, 'multiplier': 2, 'amount': 2053.33},
              ],
            },
          },
        ],
      },
      'leave/types/list/': [
        {'id': 1, 'name': 'Casual leave', 'applies_to_me': true},
        {'id': 2, 'name': 'Maternity leave', 'applies_to_me': false},
        {'id': 3, 'name': 'Sick leave'},
      ],
    };

late Map<String, dynamic> _responses;
final Map<String, int> _status = {};
final List<(String, dynamic)> _calls = [];

class _FakeBackend implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final path = options.path.replaceFirst(RegExp(r'^https?://[^/]+/'), '').replaceFirst(RegExp(r'^/?(api/)?'), '');
    _calls.add((path, options.data is FormData ? {for (final f in (options.data as FormData).fields) f.key: f.value} : options.data));
    final keys = _responses.keys.where((k) => path.endsWith(k)).toList()..sort((a, b) => b.length.compareTo(a.length));
    final key = keys.firstOrNull;
    final data = key == null ? <dynamic>[] : _responses[key];
    final code = key == null ? 200 : (_status[key] ?? 200);
    final env = code >= 400 ? data as Map<String, dynamic> : <String, dynamic>{'status': true, 'message': 'Saved.', 'data': data};
    return ResponseBody.fromString(jsonEncode(env), code, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

dynamic _body(String endsWith) => _calls.lastWhere((c) => c.$1.endsWith(endsWith)).$2;
Map<String, dynamic> _json(dynamic b) => b is String ? jsonDecode(b) as Map<String, dynamic> : Map<String, dynamic>.from(b as Map);

Future<void> _pump(WidgetTester tester, double w, double scale, Widget page) async {
  tester.view.physicalSize = Size(w, 760) * 3;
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

/// Renders [make] at 320dp with 1.3x text and at 393dp with 1x text.
Future<void> _both(WidgetTester tester, String where, Widget Function(String key) make) async {
  for (final (w, s) in [(320.0, 1.3), (393.0, 1.0)]) {
    await _pump(tester, w, s, make('$where $w'));
    _check(tester, '$where $w');
  }
}

Future<void> _reach(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 150, scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await _reach(tester, find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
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

  testWidgets('My documents: acknowledge, expired, removed file', (tester) async {
    addTearDown(tester.view.reset);
    await _both(tester, 'documents', (k) => MyDocumentsPage(key: ValueKey(k)));
    expect(find.text('File removed (storage policy)'), findsOneWidget);
    expect(find.textContaining('Expired'), findsOneWidget);
    expect(find.textContaining('Acknowledged'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ack-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('confirm-dialog')), findsOneWidget);
    await tester.tap(find.text('Acknowledge').last);
    await tester.pumpAndSettle();
    expect(_json(_body('my-documents/acknowledge/'))['document_id'], 1);
  });

  testWidgets('My history timeline', (tester) async {
    addTearDown(tester.view.reset);
    await _both(tester, 'history', (k) => MyHistoryPage(key: ValueKey(k)));
    expect(find.text('Promoted to Designer II'), findsOneWidget);
    expect(find.text('View letter'), findsOneWidget);
    expect(find.textContaining('upcoming'), findsOneWidget);
  });

  testWidgets('Request a correction: groups, pending locked, review, proof needed, sends changes', (tester) async {
    addTearDown(tester.view.reset);
    await _both(tester, 'correction', (k) => CorrectionRequestPage(key: ValueKey(k)));
    expect(find.text('Personal'), findsOneWidget);
    expect(find.text('A request for this is with HR'), findsOneWidget);
    expect(find.text('With HR'), findsOneWidget);
    expect(find.text('Proof'), findsNWidgets(2));
    // The address parts show as one row.
    expect(find.textContaining('Flat 12, Shanti Niwas, Kothrud · Mulshi · Pune · Maharashtra · 411029'), findsOneWidget);
    // Nothing changed: review refuses.
    await tester.tap(find.byKey(const ValueKey('review-correction')));
    await tester.pumpAndSettle();
    expect(find.text('Change at least one field first.'), findsOneWidget);
    // Mobile needs no proof.
    await tester.tap(find.byKey(const ValueKey('field-mobile')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('edit-mobile')), '9820099999');
    await tester.pumpAndSettle();
    expect(find.text('1 change'), findsOneWidget);
    // Last name needs proof.
    await tester.tap(find.byKey(const ValueKey('field-last_name')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('edit-last_name')), 'Sharma');
    await tester.pumpAndSettle();
    expect(find.text('2 changes'), findsOneWidget);
    expect(find.text('Proof needed'), findsOneWidget);
    _check(tester, 'correction open');
    await tester.tap(find.byKey(const ValueKey('review-correction')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rv-mobile')), findsOneWidget);
    expect(find.byKey(const ValueKey('rv-last_name')), findsOneWidget);
    expect(find.textContaining('Proof needed for Last name'), findsOneWidget);
    _check(tester, 'correction review');
    await tester.enterText(find.byKey(const ValueKey('correction-reason')), 'New number');
    await tester.tap(find.byKey(const ValueKey('send-correction')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Attach a proof'), findsOneWidget);
    expect(_calls.where((c) => c.$1.endsWith('change-requests/create/')), isEmpty);
    // Back, undo the last name, and it goes out as JSON.
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    await _reach(tester, find.byKey(const ValueKey('field-last_name')));
    await tester.tap(find.byKey(const ValueKey('field-last_name')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('review-correction')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rv-last_name')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('send-correction')));
    await tester.pumpAndSettle();
    final sent = _json(_body('change-requests/create/'));
    expect(sent['changes'], {'mobile': '9820099999'});
    expect(sent['reason'], 'New number');
  });

  testWidgets('Address: 3 digits search; picking a locality fills everything, replaces the address line, closes the list', (tester) async {
    addTearDown(tester.view.reset);
    await _pump(tester, 320, 1.3, const CorrectionRequestPage());
    await _reach(tester, find.byKey(const ValueKey('field-address_block')));
    await tester.tap(find.byKey(const ValueKey('field-address_block')));
    await tester.pumpAndSettle();
    expect(find.text('Change address'), findsOneWidget);
    // Today's names are matched to the master.
    expect(find.text('Maharashtra'), findsOneWidget);
    expect(find.text('Mulshi'), findsOneWidget);
    _check(tester, 'address editor');
    await tester.enterText(find.byKey(const ValueKey('addr-pin')), '41');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(_calls.where((c) => c.$1.endsWith('pincode/search/') && _json(c.$2)['search'] == '41'), isEmpty);
    expect(find.byKey(const ValueKey('pin-areas')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('addr-pin')), '411');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(_json(_body('pincode/search/'))['search'], '411');
    expect(_calls.where((c) => c.$1.endsWith('pincode/lookup/')), isEmpty);
    // Just the localities: no office type, no count.
    expect(find.text('Kothrud'), findsOneWidget);
    expect(find.text('Kothrud Depot'), findsOneWidget);
    expect(find.textContaining('office'), findsNothing);
    expect(find.textContaining('Areas in'), findsNothing);
    _check(tester, 'pincode results');
    await tester.tap(find.byKey(const ValueKey('area-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pin-areas')), findsNothing);
    expect(find.text('Haveli'), findsOneWidget);
    final line = tester.widget<TextField>(find.descendant(of: find.byKey(const ValueKey('addr-line')), matching: find.byType(TextField)));
    expect(line.controller!.text, 'Kothrud');
    // Back in the pincode box without changing it: the list shows again.
    final searches = _calls.where((c) => c.$1.endsWith('pincode/search/')).length;
    await _reach(tester, find.byKey(const ValueKey('addr-pin')));
    await tester.tap(find.byKey(const ValueKey('addr-pin')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pin-areas')), findsOneWidget);
    expect(_json(_body('pincode/search/'))['search'], '411038');
    expect(_calls.where((c) => c.$1.endsWith('pincode/search/')).length, searches + 1);
    await tester.tap(find.byKey(const ValueKey('area-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pin-areas')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('addr-done')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Kothrud · Haveli · Pune · Maharashtra · 411038'), findsOneWidget);
    expect(find.text('3 changes'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('review-correction')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('correction-reason')), 'I moved');
    await tester.tap(find.byKey(const ValueKey('send-correction')));
    await tester.pumpAndSettle();
    expect(_json(_body('change-requests/create/'))['changes'], {'address': 'Kothrud', 'taluka': 'Haveli', 'pincode': '411038'});
  });

  testWidgets('Address: many localities scroll inside their own box', (tester) async {
    addTearDown(tester.view.reset);
    _responses['location_master/pincode/search/'] = [
      for (var i = 0; i < 25; i++)
        {'pincode': '4110${(10 + i)}', 'locality': 'Area $i', 'taluka': 'Haveli', 'district': 'Pune', 'state': 'Maharashtra', 'taluka_id': 4180, 'district_id': 521, 'state_id': 27},
    ];
    await _pump(tester, 393, 1.0, const AddressEditorPage(initial: AddressValue()));
    await tester.enterText(find.byKey(const ValueKey('addr-pin')), '411');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const ValueKey('pin-areas-list'))).height, lessThanOrEqualTo(264));
    expect(find.byKey(const ValueKey('loc-state')), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('area-24')), 100,
        scrollable: find.descendant(of: find.byKey(const ValueKey('pin-areas-list')), matching: find.byType(Scrollable)));
    await tester.tap(find.byKey(const ValueKey('area-24')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Area 24 · 411034'), findsOneWidget);
    _check(tester, 'many areas');
  });

  testWidgets('Address: area name search fills everything; a typed district works; new state clears below', (tester) async {
    addTearDown(tester.view.reset);
    await _pump(tester, 393, 1.0, const AddressEditorPage(initial: AddressValue()));
    expect(find.text('Pick the state first'), findsOneWidget);
    expect(find.text('By area name'), findsNothing);
    // The same box takes an area name.
    await tester.enterText(find.byKey(const ValueKey('addr-pin')), 'Kothr');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(_json(_body('pincode/search/'))['search'], 'Kothr');
    expect(find.text('411038'), findsOneWidget); // pincode beside each row while searching by name
    await tester.tap(find.byKey(const ValueKey('area-0')));
    await tester.pumpAndSettle();
    expect(find.text('Haveli'), findsOneWidget);
    expect(find.text('Pune'), findsOneWidget);
    expect(find.textContaining('Kothrud · 411038'), findsOneWidget);
    // A district typed by hand.
    await tester.tap(find.byKey(const ValueKey('loc-district')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('pick-search')), 'Newtown');
    await tester.pumpAndSettle();
    expect(find.text('No match for "Newtown".'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pick-typed')));
    await tester.pumpAndSettle();
    expect(find.text('Newtown'), findsOneWidget);
    expect(find.text('Pick a taluka'), findsOneWidget);
    // Another state clears district and taluka.
    await tester.tap(find.byKey(const ValueKey('loc-state')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-Goa')));
    await tester.pumpAndSettle();
    expect(find.text('Goa'), findsOneWidget);
    expect(find.text('Pick a district'), findsOneWidget);
    expect(find.text('Pick the district first'), findsOneWidget);
    _check(tester, 'area flow');
  });

  testWidgets('My requests: old to new, cancel while pending', (tester) async {
    addTearDown(tester.view.reset);
    await _both(tester, 'requests', (k) => MyCorrectionsPage(key: ValueKey(k)));
    expect(find.text('Cancel request'), findsOneWidget);
    expect(find.textContaining('Please attach the bill'), findsOneWidget);
    await tester.tap(find.text('Cancel request'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel request').last);
    await tester.pumpAndSettle();
    expect(_json(_body('change-requests/cancel/'))['request_id'], 7);
  });

  testWidgets('Profile shows the four links with the acknowledge badge', (tester) async {
    addTearDown(tester.view.reset);
    await _both(tester, 'links', (k) => Scaffold(body: ListView(children: [ProfileLinksCard(key: ValueKey(k))])));
    expect(find.text('My documents'), findsOneWidget);
    expect(find.text('Request a correction'), findsOneWidget);
    expect(find.text('1 to acknowledge'), findsOneWidget);
    expect(find.text('1 pending'), findsOneWidget);
  });

  testWidgets('Performance: cycle cards, goals, self review sends rating and progress', (tester) async {
    addTearDown(tester.view.reset);
    await _both(tester, 'performance', (k) => PerformancePage(key: ValueKey(k)));
    expect(find.text('H2 2026 cycle'), findsOneWidget);
    expect(find.text('Exceeds expectations'), findsOneWidget);
    await _both(tester, 'review', (k) => ReviewDetailPage(key: ValueKey(k), reviewId: 21));
    expect(find.text('+ Add goal'), findsOneWidget);
    expect(find.text('Progress 80%'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    // Self review form.
    final review = (await tester.runAsync(() => PerformanceService.instance.detail(21)))!.data!;
    await _both(tester, 'self', (k) => ReviewFormPage(key: ValueKey(k), review: review, manager: false));
    await tester.tap(find.byKey(const ValueKey('star-4')).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Exceeds expectations'), findsOneWidget);
    await _reach(tester, find.byKey(const ValueKey('submit-review')));
    await tester.tap(find.byKey(const ValueKey('submit-review')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit').last);
    await tester.pumpAndSettle();
    final sent = _json(_body('performance/reviews/self/'));
    expect(sent['rating'], 4);
    expect((sent['goals'] as List).length, 3);
    expect((sent['goals'] as List).first, {'goal_id': 1, 'progress': 80});
  });

  testWidgets('Done task: project head rates it; On time shows', (tester) async {
    addTearDown(tester.view.reset);
    await _both(tester, 'task', (k) => TaskDetailPage(key: ValueKey(k), taskId: 5));
    expect(find.text('On time'), findsOneWidget);
    expect(find.byKey(const ValueKey('rate-task')), findsOneWidget);
    await _reach(tester, find.byKey(const ValueKey('rate-task')));
    await _reach(tester, find.byKey(const ValueKey('star-5')));
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('rate-task')), matching: find.byKey(const ValueKey('star-5'))));
    await tester.pumpAndSettle();
    await _tapText(tester, 'Save rating');
    expect(_json(_body('projects/task/rate/')), {'task_id': 5, 'rating': 5});
  });

  testWidgets('Kudos: feed, mine, top, like, give', (tester) async {
    addTearDown(tester.view.reset);
    await _both(tester, 'kudos', (k) => KudosPage(key: ValueKey(k)));
    expect(find.textContaining('Go-getter'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('like-2')));
    await tester.pumpAndSettle();
    expect(_json(_body('recognition/like/'))['recognition_id'], 2);
    expect(find.text('6'), findsOneWidget);
    await tester.tap(find.text('Top'));
    await tester.pumpAndSettle();
    _check(tester, 'kudos top');
    expect(find.text('Most thanked'), findsOneWidget);
    await tester.tap(find.text('Mine'));
    await tester.pumpAndSettle();
    _check(tester, 'kudos mine');
    expect(find.text('Received'), findsWidgets);
    // Give kudos.
    await tester.tap(find.byKey(const ValueKey('give-kudos')));
    await tester.pumpAndSettle();
    _check(tester, 'give sheet');
    expect(find.text('2 of 5 left this month'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('kudos-to')));
    await tester.pumpAndSettle();
    _check(tester, 'person picker');
    expect(find.text('Type 2 letters to search the whole company, or tap a department.'), findsOneWidget);
    expect(_calls.where((c) => c.$1.endsWith('my-team/') || c.$1.contains('projects/')), isEmpty);
    // Search the whole company (batch 52), narrowed to a department.
    await tester.enterText(find.byKey(const ValueKey('colleague-search')), 'Ro');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(_json(_body('employees/colleagues/')), {'search': 'Ro', 'page': 1, 'page_size': 20});
    await tester.tap(find.byKey(const ValueKey('dept-3')));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(_json(_body('employees/colleagues/')), {'search': 'Ro', 'department_id': 3, 'page': 1, 'page_size': 20});
    _check(tester, 'person search');
    expect(find.text('QS022 · Developer · Engineering'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('person-61')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('badge-STAR')));
    await tester.enterText(find.widgetWithText(TextField, 'Message'), 'Thanks for the quick review!');
    await tester.pumpAndSettle();
    await _reach(tester, find.byKey(const ValueKey('send-kudos')));
    await tester.tap(find.byKey(const ValueKey('send-kudos')));
    await tester.pumpAndSettle();
    final sent = _json(_body('recognition/give/'));
    expect(sent, {'to_employee_id': 61, 'badge': 'STAR', 'message': 'Thanks for the quick review!', 'is_public': true});
  });

  testWidgets('Polls: list, answer every question type, results after', (tester) async {
    addTearDown(tester.view.reset);
    await _both(tester, 'surveys', (k) => SurveysPage(key: ValueKey(k)));
    expect(find.text('Vote'), findsOneWidget);
    expect(find.text('Answered'), findsOneWidget);
    // Tabs sit on the page, not in the header.
    expect(find.descendant(of: find.byType(AppHeader), matching: find.byType(SegmentTabs)), findsNothing);
    expect(find.byType(SegmentTabs), findsOneWidget);
    await _both(tester, 'poll', (k) => SurveyDetailPage(key: ValueKey(k), surveyId: 4));
    await tester.tap(find.byKey(const ValueKey('opt-10-1')));
    await tester.pumpAndSettle();
    // Rating is required.
    await _reach(tester, find.byKey(const ValueKey('submit-survey')));
    await tester.tap(find.byKey(const ValueKey('submit-survey')));
    await tester.pumpAndSettle();
    expect(find.textContaining('How excited'), findsWidgets);
    expect(_calls.where((c) => c.$1.endsWith('surveys/submit/')), isEmpty);
    await _reach(tester, find.byKey(const ValueKey('star-4')));
    await tester.tap(find.byKey(const ValueKey('star-4')));
    await tester.pumpAndSettle();
    // Results come back with the reloaded detail.
    _responses['engagement/surveys/detail/'] = {
      ..._responses['engagement/surveys/detail/'] as Map<String, dynamic>,
      'can_answer': false,
      'answered': true,
      'submitted_at': '2026-12-16T09:00:00+05:30',
      'my_answers': [
        {'question_id': 10, 'choices': [1]},
        {'question_id': 11, 'rating': 4},
      ],
      'results': {
        'questions': [
          {'question_id': 10, 'qtype': 'SINGLE', 'answered': 26, 'options': [
            {'index': 0, 'option': '21 December', 'count': 7, 'percent': 26.9},
            {'index': 1, 'option': '4 January', 'count': 15, 'percent': 57.7},
            {'index': 2, 'option': '11 January', 'count': 4, 'percent': 15.4},
          ]},
          {'question_id': 11, 'qtype': 'RATING', 'answered': 26, 'average': 4.2, 'distribution': [
            for (var i = 1; i <= 5; i++) {'rating': i, 'count': i * 2},
          ]},
        ],
      },
    };
    await _reach(tester, find.byKey(const ValueKey('submit-survey')));
    await tester.tap(find.byKey(const ValueKey('submit-survey')));
    await tester.pumpAndSettle();
    final sent = _json(_body('surveys/submit/'));
    expect(sent['survey_id'], 4);
    expect(sent['answers'], [
      {'question_id': 10, 'choices': [1]},
      {'question_id': 11, 'rating': 4},
    ]);
    _check(tester, 'poll results');
    expect(find.text('58%'), findsOneWidget);
    expect(find.text('4.2'), findsOneWidget);
  });

  testWidgets('My interviews and the scorecard', (tester) async {
    addTearDown(tester.view.reset);
    await _both(tester, 'interviews', (k) => MyInterviewsPage(key: ValueKey(k)));
    expect(find.textContaining('Rohan Verma'), findsOneWidget);
    await tester.tap(find.textContaining('Rohan Verma'));
    await tester.pumpAndSettle();
    _check(tester, 'scorecard');
    for (var row = 0; row < 3; row++) {
      await tester.tap(find.byKey(const ValueKey('star-4')).at(row));
    }
    await _reach(tester, find.byKey(const ValueKey('rec-YES')));
    await tester.tap(find.byKey(const ValueKey('rec-YES')));
    await tester.pumpAndSettle();
    await _reach(tester, find.byKey(const ValueKey('submit-scorecard')));
    await tester.tap(find.byKey(const ValueKey('submit-scorecard')));
    await tester.pumpAndSettle();
    final sent = _json(_body('interviews/scorecard/'));
    expect(sent['interview_id'], 31);
    expect(sent['recommendation'], 'YES');
    expect((sent['scores'] as List).first, {'criterion': 'Design skills', 'rating': 4});
  });

  testWidgets('Refer a friend', (tester) async {
    addTearDown(tester.view.reset);
    await _both(tester, 'referrals', (k) => ReferralsPage(key: ValueKey(k)));
    expect(find.textContaining('per hire'), findsOneWidget);
    expect(find.text('Reward approved'), findsOneWidget);
    expect(find.textContaining('Due'), findsOneWidget);
  });

  testWidgets('Payslip: off-day pay line opens its days', (tester) async {
    addTearDown(tester.view.reset);
    await _both(tester, 'payslip', (k) => PayslipDetailPage(key: ValueKey(k), payslipId: 7));
    await _reach(tester, find.byKey(const ValueKey('off-day-pay')));
    await tester.tap(find.byKey(const ValueKey('off-day-pay')));
    await tester.pumpAndSettle();
    _check(tester, 'off-day sheet');
    expect(find.textContaining('Weekly off'), findsOneWidget);
    expect(find.textContaining('× 2x'), findsOneWidget);
  });

  testWidgets('Login: company suspended shows the status card; hint says Username or email', (tester) async {
    addTearDown(tester.view.reset);
    ApiService.instance.accessToken = null;
    _responses['accounts/login/'] = {
      'status': false,
      'message': 'Your company account is deactivated. Contact your administrator.',
      'data': {
        'organization_status': {'id': 1, 'name': 'Quivonex Solutions', 'status': 'SUSPENDED', 'message': 'Your company account is deactivated. Contact your administrator.'},
      },
    };
    _status['accounts/login/'] = 403;
    await _pump(tester, 320, 1.3, const LoginPage());
    expect(find.text('Username or email'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'QS014');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await _reach(tester, find.text('Sign in').last);
    await tester.tap(find.text('Sign in').last);
    await tester.pumpAndSettle();
    _check(tester, 'login suspended');
    expect(find.byKey(const ValueKey('company-status')), findsOneWidget);
    expect(find.text('Company account suspended'), findsOneWidget);
  });

  test('A 403 with a suspended company signs out with the message', () async {
    String? expired;
    ApiService.instance.onSessionExpired = (m) => expired = m;
    ApiService.instance.resetSessionFlag();
    _responses['performance/my/reviews/'] = {
      'status': false,
      'message': 'Your company account is suspended.',
      'data': {'organization_status': {'status': 'SUSPENDED'}},
    };
    _status['performance/my/reviews/'] = 403;
    final r = await PerformanceService.instance.myReviews();
    expect(r.ok, isFalse);
    expect(expired, 'Your company account is suspended.');
    ApiService.instance.onSessionExpired = null;
  });

  testWidgets('Home: temporary password tip and attention cards', (tester) async {
    addTearDown(tester.view.reset);
    AuthService.instance.user = const UserModel({'id': 1, 'username': 'priya', 'password_is_temporary': true});
    TempPasswordBanner.dismissed = false;
    addTearDown(() => AuthService.instance.user = null);
    await _both(
      tester,
      'home cards',
      (k) => Scaffold(
        key: ValueKey(k),
        body: ListView(padding: const EdgeInsets.all(16), children: const [TempPasswordBanner(), NeedsAttention()]),
      ),
    );
    expect(find.text("You're using a temporary password"), findsOneWidget);
    expect(find.text('Needs your attention'), findsOneWidget);
    expect(find.text('1 document to acknowledge'), findsOneWidget);
    expect(find.text('Self review is open'), findsOneWidget);
    expect(find.textContaining('New poll'), findsOneWidget);
    expect(find.text('1 scorecard to fill'), findsOneWidget);
    expect(GrowthState.instance.hasInterviews, isTrue);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text("You're using a temporary password"), findsNothing);
  });

  test('Leave types for another job type are hidden', () async {
    _responses = _base();
    ApiService.instance.testAdapter = _FakeBackend();
    final r = await LeaveService.instance.types();
    expect(r.data!.map((t) => t.name), ['Casual leave', 'Sick leave']);
  });

  test('Notifications with no employee page open the message instead', () {
    expect(const AppNotification({'reference_type': 'organization'}).hasTarget, isFalse);
    expect(const AppNotification({'reference_type': 'survey', 'reference_id': 4}).hasTarget, isTrue);
  });

  test('New strings have Hindi and Marathi', () async {
    for (final s in [
      'My documents',
      'Request a correction',
      'Performance',
      'Kudos',
      'Polls and surveys',
      'Refer a friend',
      'My interviews',
      'Needs your attention',
      'File removed (storage policy)',
      'Username or email',
      'By area name',
      'Pick the district first',
      'Type 2 letters to search the whole company, or tap a department.',
    ]) {
      expect(hasTranslation(s), isTrue, reason: s);
    }
  });

  testWidgets('Stars pick a value', (tester) async {
    var v = 0;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeManager.instance.themeData,
      home: Scaffold(body: StatefulBuilder(builder: (c, set) => StarRating(value: v, onChanged: (x) => set(() => v = x)))),
    ));
    await tester.tap(find.byKey(const ValueKey('star-3')));
    await tester.pump();
    expect(v, 3);
  });
}
