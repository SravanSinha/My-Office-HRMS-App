import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'common/common_widgets.dart';
import 'common/navigation.dart';
import 'common/theme_manager.dart';
import 'pages/login.dart';
import 'pages/notifications.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'services/push_service.dart';
import 'services/shortcut_service.dart';
import 'services/team_service.dart';

/// Root application: theme, messenger, and login / shell switching.
class OfficeApp extends StatelessWidget {
  const OfficeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeManager.instance,
      builder: (context, _) {
        final theme = ThemeManager.instance.themeData;
        final dark = ThemeManager.instance.current.palette.isDark;
        return MaterialApp(
          title: 'Office Management',
          debugShowCheckedModeBanner: false,
          navigatorKey: appNavigatorKey,
          scaffoldMessengerKey: appMessengerKey,
          theme: theme,
          themeAnimationDuration: const Duration(milliseconds: 380),
          themeAnimationCurve: Curves.easeInOutCubic,
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              // Every screen opens with a coloured gradient header.
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            ),
            child: child ?? const SizedBox.shrink(),
          ),
          home: const _Root(),
        );
      },
    );
  }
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
      openNotificationTarget(type: t.type, id: t.id);
    });
  }

  @override
  void dispose() {
    PushService.instance.onOpen = null;
    _auth.removeListener(_onAuth);
    super.dispose();
  }

  /// When the session ends, close any page pushed on top of the shell.
  void _onAuth() {
    if (_last == AuthStatus.signedIn && _auth.status == AuthStatus.signedOut) {
      appNavigatorKey.currentState?.popUntil((r) => r.isFirst);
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
