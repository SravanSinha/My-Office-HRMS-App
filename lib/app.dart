import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/l10n/app_strings.dart';
import 'core/navigation.dart';
import 'core/security/app_lock_service.dart';
import 'core/theme/app_theme.dart';
import 'pages/auth/app_lock_page.dart';
import 'pages/gate/gate_pages.dart';
import 'pages/auth/login_page.dart';
import 'pages/inbox/notifications_page.dart';
import 'pages/search/search_page.dart';
import 'pages/shell/main_shell.dart';
import 'services/app_gate.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'services/push_service.dart';
import 'services/shortcut_service.dart';
import 'services/team_service.dart';
import 'widgets/app_drawer.dart';
import 'widgets/common_widgets.dart';

/// Root application: theme, language, text size, app lock and the
/// login / shell switch.
class OfficeApp extends StatelessWidget {
  const OfficeApp({super.key});

  static void registerChrome() {
    PageScaffold.drawer = (activeId) => AppDrawer(activeId: activeId);
    PageScaffold.searchPage = () => const MenuSearchPage();
    PageScaffold.bell = (onBrand) => NotificationBell(onBrand: onBrand);
  }

  @override
  Widget build(BuildContext context) {
    registerChrome();
    return ListenableBuilder(
      listenable: Listenable.merge([ThemeManager.instance, LanguageManager.instance]),
      builder: (context, _) {
        final tm = ThemeManager.instance;
        final dark = tm.brightness == Brightness.dark;
        return MaterialApp(
          title: 'My Office HRMS',
          debugShowCheckedModeBanner: false,
          navigatorKey: appNavigatorKey,
          scaffoldMessengerKey: appMessengerKey,
          theme: tm.themeData,
          locale: LanguageManager.instance.locale,
          supportedLocales: const [Locale('en'), Locale('hi'), Locale('mr')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          themeAnimationDuration: const Duration(milliseconds: 320),
          themeAnimationCurve: Curves.easeInOutCubic,
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            final base = mq.textScaler.scale(1).clamp(0.85, 1.3);
            return MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(base * tm.textScale)),
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
                  statusBarBrightness: dark ? Brightness.dark : Brightness.light,
                  systemNavigationBarColor: Colors.transparent,
                  systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
                ),
                child: _LockGate(child: child ?? const SizedBox.shrink()),
              ),
            );
          },
          home: const _Root(),
        );
      },
    );
  }
}

/// Puts the lock screen over everything while the app is locked.
class _LockGate extends StatelessWidget {
  const _LockGate({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppLockService.instance, AuthService.instance, AppGate.instance]),
      builder: (context, _) {
        final lock = AppLockService.instance;
        // While signing out from the lock screen it stays up until the
        // sign-in screen has faded in, so Home never shows in between.
        final show = lock.locked && (AuthService.instance.status == AuthStatus.signedIn || lock.signingOut);
        final gate = AppGate.instance;
        final signedIn = AuthService.instance.status == AuthStatus.signedIn;
        return Stack(
          children: [
            child,
            // Batch 62: terms to accept first, then the app lock on top.
            if (signedIn && gate.legalBlocking && gate.updateRequired == null)
              const Positioned.fill(child: _GateNavigator(child: LegalAcceptPage(blocking: true))),
            if (show) const Positioned.fill(child: AppLockPage()),
            // Too old: nothing else can be used.
            if (gate.updateRequired != null)
              Positioned.fill(child: _GateNavigator(child: UpdateRequiredPage(update: gate.updateRequired!))),
          ],
        );
      },
    );
  }
}

/// Gives a gate page its own Navigator / Overlay (it sits above the app's).
class _GateNavigator extends StatelessWidget {
  const _GateNavigator({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Navigator(
        onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (_, __, ___) => child),
      );
}

class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  final AuthService _auth = AuthService.instance;
  AuthStatus _last = AuthStatus.unknown;

  @override
  void initState() {
    super.initState();
    _last = _auth.status;
    _auth.addListener(_onAuth);
    PushService.instance.onOpen = _onPushOpen;
    ShortcutService.instance.initialize();
    if (_auth.status == AuthStatus.signedIn) _startNotifications();
    AppGate.instance.addListener(_onGate);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onGate());
  }

  /// "Update available" once, when the check says so.
  void _onGate() {
    final u = AppGate.instance.optionalUpdate;
    final ctx = appNavigatorKey.currentContext;
    if (u == null || ctx == null || AppGate.instance.updateRequired != null) return;
    showOptionalUpdate(ctx, u);
  }

  void _startNotifications() {
    NotificationCenter.instance.start();
    TeamService.instance.start();
    PushService.instance.onSignedIn();
  }

  /// A push was tapped: go to its screen and mark it read.
  void _onPushOpen(PushTarget t) {
    if (_auth.status != AuthStatus.signedIn) return;
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      final nid = t.notificationId;
      if (nid != null) NotificationService.instance.markRead([nid]).then((_) => NotificationCenter.instance.refresh());
      openNotificationTarget(type: t.type, id: t.id, event: t.event);
    });
  }

  @override
  void dispose() {
    PushService.instance.onOpen = null;
    AppGate.instance.removeListener(_onGate);
    _auth.removeListener(_onAuth);
    super.dispose();
  }

  /// When the session ends, close any page pushed on top of the shell.
  void _onAuth() {
    if (_last == AuthStatus.signedIn && _auth.status == AuthStatus.signedOut) {
      appNavigatorKey.currentState?.popUntil((r) => r.isFirst);
      AppLockService.instance.clearLock();
    }
    if (_last != AuthStatus.signedIn && _auth.status == AuthStatus.signedIn) {
      _startNotifications();
      PushService.instance.flushPending();
      ShortcutService.instance.flushPending();
    }
    if (_last == AuthStatus.signedIn && _auth.status != AuthStatus.signedIn) {
      NotificationCenter.instance.stop();
      TeamService.instance.stop();
      PushService.instance.onSignedOut();
    }
    _last = _auth.status;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _auth,
      builder: (context, _) {
        final signedIn = _auth.status == AuthStatus.signedIn;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 380),
          switchInCurve: Curves.easeOutCubic,
          child: signedIn
              ? KeyedSubtree(key: ValueKey('shell_${_auth.orgEpoch}'), child: const AppShell())
              : const LoginPage(key: ValueKey('login')),
        );
      },
    );
  }
}
