// Batch 61: authenticator app, recovery codes, Continue with Google; and
// the per-language files.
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
import 'package:my_office_hrms/core/l10n/app_strings.dart';
import 'package:my_office_hrms/services/auth_service.dart';
import 'package:my_office_hrms/services/google_auth.dart';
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
  tearDown(() async {
    AuthService.instance.user = null;
    GoogleAuth.instance = GoogleAuth();
    await LanguageManager.instance.select('en');
  });

  Future<void> signInWithPassword(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).first, 'QS014');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await _reach(tester, find.text('Sign in').last);
    await tester.tap(find.text('Sign in').last);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('Authenticator sign-in: app hint, email instead, recovery code', (tester) async {
    addTearDown(tester.view.reset);
    ApiService.instance.accessToken = null;
    _responses['accounts/login/'] = {
      'two_factor_required': true,
      'challenge_token': 'ch-9',
      'channel': 'APP',
      'methods': ['APP', 'EMAIL', 'RECOVERY'],
      'email_sent': true,
      'expires_in_minutes': 10,
      'trust_device_days': 0,
    };
    _responses['accounts/login/resend-2fa/'] = {'channel': 'EMAIL', 'sent_to': 'pr***@acme.in', 'email_sent': true};
    _responses['accounts/login/verify-2fa/'] = {'status': false, 'message': 'Wrong code.', 'data': null};
    _status['accounts/login/verify-2fa/'] = 400;
    await _pump(tester, 320, 1.3, const LoginPage());
    await signInWithPassword(tester);
    expect(find.text('Enter the code from your authenticator app'), findsOneWidget);
    expect(find.byKey(const ValueKey('two-factor-resend')), findsNothing);
    _check(tester, 'app code step');

    // A recovery code goes with method RECOVERY.
    await _reach(tester, find.byKey(const ValueKey('two-factor-use-recovery')));
    await tester.tap(find.byKey(const ValueKey('two-factor-use-recovery')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('two-factor-recovery')).first, 'ab12-cd34');
    await _reach(tester, find.byKey(const ValueKey('two-factor-verify')));
    await tester.tap(find.byKey(const ValueKey('two-factor-verify')));
    await tester.pump(const Duration(milliseconds: 400));
    final v = _json(_body('verify-2fa/'));
    expect(v['method'], 'RECOVERY');
    expect(v['code'], 'ab12-cd34');
    expect(find.text('Wrong code.'), findsOneWidget);

    // Back to the app code, then "Send code by email instead".
    await _reach(tester, find.byKey(const ValueKey('two-factor-use-recovery')));
    await tester.tap(find.byKey(const ValueKey('two-factor-use-recovery')));
    await tester.pumpAndSettle();
    await _reach(tester, find.byKey(const ValueKey('two-factor-by-email')));
    await tester.tap(find.byKey(const ValueKey('two-factor-by-email')));
    await tester.pump(const Duration(milliseconds: 400));
    final r = _json(_body('resend-2fa/'));
    expect(r['method'], 'EMAIL');
    expect(r['challenge_token'], 'ch-9');
    expect(find.textContaining('pr***@acme.in'), findsOneWidget);
    expect(find.byKey(const ValueKey('two-factor-resend')), findsOneWidget);
    expect(find.byKey(const ValueKey('two-factor-by-email')), findsNothing);
    _check(tester, 'email after app');
    await tester.pump(const Duration(seconds: 61));
  });

  testWidgets('Code email could not be sent: the step says so', (tester) async {
    addTearDown(tester.view.reset);
    ApiService.instance.accessToken = null;
    _responses['accounts/login/'] = {
      'two_factor_required': true,
      'challenge_token': 'ch-2',
      'channel': 'EMAIL',
      'methods': ['EMAIL'],
      'sent_to': 'pr***@acme.in',
      'email_sent': false,
      'trust_device_days': 0,
    };
    await _pump(tester, 393, 1.0, const LoginPage());
    await signInWithPassword(tester);
    expect(find.textContaining('could not send the code'), findsOneWidget);
    expect(find.byKey(const ValueKey('two-factor-use-recovery')), findsNothing);
    await tester.pump(const Duration(seconds: 61));
  });

  testWidgets('Continue with Google: sends the id_token, shows a refusal', (tester) async {
    addTearDown(tester.view.reset);
    ApiService.instance.accessToken = null;
    final g = _FakeGoogle((idToken: 'google-id-token', email: 'priya@acme.in'));
    GoogleAuth.instance = g;
    _responses['accounts/login/google/'] = {
      'status': false,
      'message': 'No account uses this Google email. Ask your company admin to add you.',
      'data': {'reason': 'NO_ACCOUNT'},
    };
    _status['accounts/login/google/'] = 404;
    await _both(tester, 'login google', (k) => LoginPage(key: ValueKey(k)));
    await _reach(tester, find.byKey(const ValueKey('google-sign-in')));
    await tester.tap(find.byKey(const ValueKey('google-sign-in')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(g.calls, 1);
    expect(_json(_body('accounts/login/google/'))['id_token'], 'google-id-token');
    expect(find.textContaining('Ask your company admin'), findsOneWidget);
  });

  testWidgets('Closing the Google picker does nothing', (tester) async {
    addTearDown(tester.view.reset);
    ApiService.instance.accessToken = null;
    GoogleAuth.instance = _FakeGoogle(null);
    await _pump(tester, 393, 1.0, const LoginPage());
    await _reach(tester, find.byKey(const ValueKey('google-sign-in')));
    await tester.tap(find.byKey(const ValueKey('google-sign-in')));
    await tester.pumpAndSettle();
    expect(_calls.where((c) => c.$1.endsWith('login/google/')), isEmpty);
    expect(find.byType(ApiBanner), findsNothing);
  });

  testWidgets('Security page: set up the authenticator app and save the codes', (tester) async {
    addTearDown(tester.view.reset);
    _responses['accounts/security/my/'] = _security();
    _responses['accounts/security/my/app-2fa/setup/'] = {
      'otpauth_uri': 'otpauth://totp/MyOffice:priya?secret=JBSWY3DPEHPK3PXP&issuer=MyOffice',
      'secret': 'JBSWY3DPEHPK3PXP',
      'issuer': 'MyOffice',
      'account': 'priya',
      'expires_in_minutes': 15,
    };
    _responses['accounts/security/my/app-2fa/confirm/'] = {
      'method': 'APP',
      'recovery_codes': [for (var i = 0; i < 10; i++) 'code-${1000 + i}'],
      'recovery_codes_left': 10,
    };
    await _both(tester, 'security', (k) => SecurityPage(key: ValueKey(k)));
    expect(find.byKey(const ValueKey('security-tier')), findsOneWidget);
    expect(find.byKey(const ValueKey('google-remove')), findsOneWidget);
    await _reach(tester, find.byKey(const ValueKey('authenticator-setup')));
    await tester.tap(find.byKey(const ValueKey('authenticator-setup')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('confirm-password')).first, 'secret123');
    await tester.tap(find.byKey(const ValueKey('confirm-password-ok')));
    await tester.pumpAndSettle();
    expect(_json(_body('app-2fa/setup/'))['password'], 'secret123');
    expect(find.byKey(const ValueKey('authenticator-qr')), findsOneWidget);
    expect(find.text('JBSW Y3DP EHPK 3PXP'), findsOneWidget);
    _check(tester, 'setup page');
    await _reach(tester, find.byKey(const ValueKey('authenticator-code')));
    await tester.enterText(find.byKey(const ValueKey('authenticator-code')).first, '123 456');
    await _reach(tester, find.byKey(const ValueKey('authenticator-confirm')));
    await tester.tap(find.byKey(const ValueKey('authenticator-confirm')));
    await tester.pumpAndSettle();
    expect(_json(_body('app-2fa/confirm/'))['code'], '123456');
    expect(find.text('code-1000'), findsOneWidget);
    expect(find.text('code-1009'), findsOneWidget);
    _check(tester, 'recovery codes');
    _responses['accounts/security/my/'] = _security(app: true);
    await _reach(tester, find.byKey(const ValueKey('recovery-saved')));
    await tester.tap(find.byKey(const ValueKey('recovery-saved')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('authenticator-off')), findsOneWidget);
    expect(find.textContaining('8 recovery codes left'), findsOneWidget);
  });

  testWidgets('Signed up with Google: no password asked, cannot remove Google', (tester) async {
    addTearDown(tester.view.reset);
    _responses['accounts/security/my/'] = _security(app: true, password: false);
    _responses['accounts/security/my/recovery-codes/'] = {'recovery_codes': ['n-1', 'n-2'], 'recovery_codes_left': 2};
    await _pump(tester, 320, 1.3, const SecurityPage());
    await _reach(tester, find.byKey(const ValueKey('google-card')));
    expect(find.byKey(const ValueKey('google-remove')), findsNothing);
    expect(find.textContaining('Set a password first'), findsOneWidget);
    await _reach(tester, find.byKey(const ValueKey('recovery-new')));
    await tester.tap(find.byKey(const ValueKey('recovery-new')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make new codes').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('confirm-password')), findsNothing);
    expect(_json(_body('recovery-codes/')).containsKey('password'), isFalse);
    expect(find.text('n-1'), findsOneWidget);
    _check(tester, 'new codes');
  });

  testWidgets('Turn off the authenticator app sends password and code', (tester) async {
    addTearDown(tester.view.reset);
    _responses['accounts/security/my/'] = _security(app: true);
    await _pump(tester, 393, 1.0, const SecurityPage());
    await _reach(tester, find.byKey(const ValueKey('authenticator-off')));
    await tester.tap(find.byKey(const ValueKey('authenticator-off')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('disable-password')).first, 'secret123');
    await tester.enterText(find.byKey(const ValueKey('disable-code')).first, '654321');
    await tester.tap(find.byKey(const ValueKey('disable-ok')));
    await tester.pumpAndSettle();
    final b = _json(_body('app-2fa/disable/'));
    expect(b['password'], 'secret123');
    expect(b['code'], '654321');
  });

  testWidgets('Hindi: screens, months and the Google button are translated', (tester) async {
    addTearDown(tester.view.reset);
    await LanguageManager.instance.select('hi');
    expect(Fmt.date(DateTime(2026, 12, 24)), '24 दिस 2026');
    ApiService.instance.accessToken = null;
    GoogleAuth.instance = _FakeGoogle(null);
    await _both(tester, 'login hi', (k) => LoginPage(key: ValueKey(k)));
    expect(find.text('Google से जारी रखें'), findsOneWidget);
    ApiService.instance.accessToken = 'token';
    _responses['accounts/security/my/'] = _security(app: true);
    await _both(tester, 'security hi', (k) => SecurityPage(key: ValueKey(k)));
    expect(find.text('ऑथेंटिकेटर ऐप'), findsOneWidget);
    await LanguageManager.instance.select('mr');
    await _pump(tester, 320, 1.3, const SecurityPage(key: ValueKey('mr')));
    _check(tester, 'security mr');
    expect(find.text('ऑथेंटिकेटर अ‍ॅप'), findsOneWidget);
  });
}
