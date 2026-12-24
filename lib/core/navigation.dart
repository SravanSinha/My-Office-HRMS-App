import 'package:flutter/material.dart';

import '../widgets/common_widgets.dart' show TopLevelScope;
import 'plan_access.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Pushes a full-screen page using the platform transition.
Future<T?> pushPage<T>(BuildContext context, Widget page) {
  return Navigator.of(context)
      .push<T>(MaterialPageRoute<T>(builder: (_) => page));
}

/// Opens a page from the sidebar: it shows the menu icon and its own sidebar
/// instead of a back arrow. Replaces any page opened from the sidebar before.
///
/// From one sidebar page to another, the new page comes in over the old one
/// and the old one is removed after the animation, so the tab underneath
/// (Home, Payslips...) never flashes in between.
Future<void> openFromMenu(BuildContext context, Widget page,
    {String? id}) async {
  final nav = appNavigatorKey.currentState ?? Navigator.of(context);
  final route = MaterialPageRoute<void>(
      builder: (_) => TopLevelScope(menuId: id, child: page));
  final previous = _menuRoute;
  _menuRoute = route;
  if (previous != null && previous.isCurrent) {
    final done = nav.push<void>(route);
    void cleanUp(AnimationStatus s) {
      if (s != AnimationStatus.completed) return;
      route.animation?.removeStatusListener(cleanUp);
      if (previous.isActive) nav.removeRoute(previous);
    }

    route.animation?.addStatusListener(cleanUp);
    await done;
  } else {
    nav.popUntil((r) => r.isFirst);
    await nav.push<void>(route);
  }
  if (_menuRoute == route) _menuRoute = null;
}

Route<void>? _menuRoute;

/// Pages call [bump] after a successful write so the dashboard reloads.
class DataRefresh extends ChangeNotifier {
  DataRefresh._();
  static final DataRefresh instance = DataRefresh._();

  int version = 0;

  void bump() {
    version++;
    notifyListeners();
  }
}

/// Bottom navigation destinations.
class NavTab {
  const NavTab(this.label, this.icon, this.activeIcon);
  final String label;
  final IconData icon;
  final IconData activeIcon;

  static const int home = 0;
  static const int attendance = 1;
  static const int leave = 2;
  static const int payroll = 3;
  static const int inbox = 4;

  static const List<NavTab> all = [
    NavTab('Home', Icons.home_outlined, Icons.home_rounded),
    NavTab('Attendance', Icons.fingerprint_rounded, Icons.fingerprint_rounded),
    NavTab(
        'Leave', Icons.event_available_outlined, Icons.event_available_rounded),
    NavTab('Payroll', Icons.account_balance_wallet_outlined,
        Icons.account_balance_wallet_rounded),
    NavTab('Inbox', Icons.inbox_outlined, Icons.inbox_rounded),
  ];
}

/// Switches the selected tab from anywhere.
class ShellController {
  ShellController._();
  static final ShellController instance = ShellController._();

  final ValueNotifier<int> index = ValueNotifier<int>(0);

  /// Which Inbox segment to show: 0 notifications, 1 approvals, 2 announcements.
  final ValueNotifier<int> inboxSegment = ValueNotifier<int>(0);

  /// Bumped by "Apply leave" shortcuts: the Leave tab opens its apply sheet.
  final ValueNotifier<int> leaveApply = ValueNotifier<int>(0);

  /// Switches to the Leave tab and opens "Apply for leave".
  void applyLeave() {
    goTo(NavTab.leave);
    leaveApply.value++;
  }

  /// Key of the shell's Scaffold, which owns the sidebar.
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

  void openDrawer() => scaffoldKey.currentState?.openDrawer();

  void goTo(int tab) {
    appNavigatorKey.currentState?.popUntil((r) => r.isFirst);
    // A tab whose module is not in the plan is not shown: go Home instead.
    index.value = PlanAccess.tab(tab) ? tab : NavTab.home;
  }

  void openApprovals() {
    inboxSegment.value = 1;
    goTo(NavTab.inbox);
  }
}
