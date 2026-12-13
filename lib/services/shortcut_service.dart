import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:quick_actions/quick_actions.dart';

import '../core/navigation.dart';
import '../pages/announcements/announcements_page.dart';
import '../pages/inbox/notifications_page.dart';
import '../pages/projects/projects_page.dart';
import '../pages/reimbursements/reimbursements_page.dart';
import '../pages/shifts/my_shifts_page.dart';
import 'auth_service.dart';

/// Long-press shortcuts on the app icon (Android App Shortcuts, iOS Home
/// Screen Quick Actions).
///
/// Android and iOS show at most 4. Keep the 4 you want in [_items] and comment
/// out the rest. The first ones in the list are shown first.
///
/// [icon] is the name of a drawable in android/app/src/main/res/drawable
/// (the ic_shortcut_*.xml files). On iOS it is an asset-catalog image name; an
/// unknown name simply shows no icon.
class ShortcutService {
  ShortcutService._();
  static final ShortcutService instance = ShortcutService._();

  static const List<ShortcutItem> _items = [
    ShortcutItem(type: 'punch', localizedTitle: 'Punch in / out', icon: 'ic_shortcut_punch'),
    ShortcutItem(type: 'leave', localizedTitle: 'Apply leave', icon: 'ic_shortcut_leave'),
    ShortcutItem(type: 'notifications', localizedTitle: 'Notifications', icon: 'ic_shortcut_bell'),
    ShortcutItem(type: 'payslips', localizedTitle: 'Payslips', icon: 'ic_shortcut_payslip'),
    // ShortcutItem(type: 'tasks', localizedTitle: 'My tasks', icon: 'ic_shortcut_tasks'),
    // ShortcutItem(type: 'announcements', localizedTitle: 'Announcements', icon: 'ic_shortcut_announce'),
    // ShortcutItem(type: 'shifts', localizedTitle: 'My shifts', icon: 'ic_shortcut_punch'),
    // ShortcutItem(type: 'reimburse', localizedTitle: 'Reimbursements', icon: 'ic_shortcut_payslip'),
  ];

  String? _pending;
  bool _started = false;

  bool get _supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// Call once at startup.
  void initialize() {
    if (!_supported || _started) return;
    _started = true;
    try {
      const QuickActions()
        ..initialize(_handle)
        ..setShortcutItems(_items);
    } catch (e) {
      debugPrint('Shortcuts unavailable: $e');
    }
  }

  void _handle(String type) {
    if (AuthService.instance.status == AuthStatus.signedIn) {
      // Give the shell a moment to be on screen (cold start).
      Future<void>.delayed(const Duration(milliseconds: 600), () => _open(type));
    } else {
      _pending = type; // opened after sign in
    }
  }

  /// Call right after the user signs in.
  void flushPending() {
    final t = _pending;
    if (t == null) return;
    _pending = null;
    Future<void>.delayed(const Duration(milliseconds: 600), () => _open(t));
  }

  void _open(String type) {
    final nav = appNavigatorKey.currentState;
    if (nav == null) return;
    void tab(int i) {
      nav.popUntil((r) => r.isFirst);
      ShellController.instance.goTo(i);
    }

    void push(Widget page) {
      nav.popUntil((r) => r.isFirst);
      nav.push(MaterialPageRoute<void>(builder: (_) => page));
    }

    switch (type) {
      case 'punch':
        tab(NavTab.attendance);
      case 'leave':
        tab(NavTab.leave);
      case 'payslips':
        tab(NavTab.payroll);
      case 'notifications':
        push(const NotificationsPage());
      case 'tasks':
        push(const ProjectsPage(initialTab: 1));
      case 'announcements':
        push(const AnnouncementsPage());
      case 'shifts':
        push(const MyShiftsPage());
      case 'reimburse':
        push(const ReimbursementsPage());
    }
  }
}
