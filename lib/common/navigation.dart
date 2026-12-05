import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../pages/attendance.dart';
import '../pages/dashboard.dart';
import '../pages/leave.dart';
import '../pages/more.dart';
import '../pages/payroll.dart';
import 'app_drawer.dart';
import 'common_widgets.dart';
import 'theme_manager.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Pushes a full-screen page using the platform transition.
Future<T?> pushPage<T>(BuildContext context, Widget page) {
  return Navigator.of(context).push<T>(MaterialPageRoute<T>(builder: (_) => page));
}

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

/// Bottom navigation destinations (also used for quick links).
class NavTab {
  const NavTab(this.label, this.icon, this.activeIcon);
  final String label;
  final IconData icon;
  final IconData activeIcon;

  static const int home = 0;
  static const int attendance = 1;
  static const int leave = 2;
  static const int payroll = 3;
  static const int more = 4;

  static const List<NavTab> all = [
    NavTab('Home', Icons.home_outlined, Icons.home_rounded),
    NavTab('Attendance', Icons.fingerprint_rounded, Icons.fingerprint_rounded),
    NavTab('Leave', Icons.beach_access_outlined, Icons.beach_access_rounded),
    NavTab('Payroll', Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded),
    NavTab('More', Icons.grid_view_outlined, Icons.grid_view_rounded),
  ];
}

/// Switches the selected tab from anywhere.
class ShellController {
  ShellController._();
  static final ShellController instance = ShellController._();

  final ValueNotifier<int> index = ValueNotifier<int>(0);

  /// Key of the shell's Scaffold, which owns the side menu.
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

  void openDrawer() => scaffoldKey.currentState?.openDrawer();

  void goTo(int tab) => index.value = tab;
}

/// Signed-in shell: ambient background, tab pages and the bottom bar.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final ShellController _shell = ShellController.instance;
  final Set<int> _visited = {0};

  @override
  void initState() {
    super.initState();
    _shell.index.value = 0;
    _shell.index.addListener(_onTab);
    PageScaffold.menuHandler = _shell.openDrawer; // shows the burger icon on tab pages
  }

  @override
  void dispose() {
    _shell.index.removeListener(_onTab);
    PageScaffold.menuHandler = null;
    super.dispose();
  }

  void _onTab() {
    _visited.add(_shell.index.value);
    if (mounted) setState(() {});
  }

  Widget _page(int i) {
    switch (i) {
      case NavTab.home:
        return const DashboardPage();
      case NavTab.attendance:
        return const AttendancePage();
      case NavTab.leave:
        return const LeavePage();
      case NavTab.payroll:
        return const PayrollPage();
      default:
        return const MorePage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _shell.index.value;
    return PopScope(
      canPop: current == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _shell.goTo(0);
      },
      child: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground()),
          Scaffold(
            key: _shell.scaffoldKey,
            drawer: const AppDrawer(),
            backgroundColor: Colors.transparent,
            resizeToAvoidBottomInset: false,
            body: IndexedStack(
              index: current,
              children: [
                for (var i = 0; i < NavTab.all.length; i++)
                  _visited.contains(i)
                      ? AnimatedOpacity(
                          opacity: i == current ? 1 : 0,
                          duration: const Duration(milliseconds: 260),
                          child: _page(i),
                        )
                      : const SizedBox.shrink(),
              ],
            ),
            bottomNavigationBar: _BottomBar(current: current, onSelect: _shell.goTo),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.current, required this.onSelect});
  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SafeArea(
      top: false,
      child: Align(
        heightFactor: 1,
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  height: 68,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    color: p.isDark ? p.sheet.withValues(alpha: 0.78) : Colors.white.withValues(alpha: 0.8),
                    border: Border.all(color: p.glassBorder),
                    boxShadow: [BoxShadow(color: p.shadowDark, blurRadius: 24, offset: const Offset(0, 10))],
                  ),
                  child: Row(
                    children: [
                      for (var i = 0; i < NavTab.all.length; i++)
                        Expanded(
                          child: _BarItem(
                            tab: NavTab.all[i],
                            selected: i == current,
                            onTap: () {
                              if (i != current) HapticFeedback.selectionClick();
                              onSelect(i);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem({required this.tab, required this.selected, required this.onTap});
  final NavTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(horizontal: selected ? 14 : 8, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: selected ? p.brand : null,
            boxShadow: selected
                ? [BoxShadow(color: p.primary.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 5))]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? tab.activeIcon : tab.icon,
                size: 22,
                color: selected ? p.onPrimary : p.textMuted,
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: selected
                    ? Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          tab.label,
                          maxLines: 1,
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: p.onPrimary),
                        ),
                      )
                    : const SizedBox(height: 0, width: 0),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
