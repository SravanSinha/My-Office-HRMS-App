import 'package:my_office_hrms/widgets/fit_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/navigation.dart';
import '../../core/plan_access.dart';
import '../../services/auth_service.dart';
import '../../core/theme/app_theme.dart';
import '../../services/notification_service.dart';
import '../../services/team_service.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/common_widgets.dart';
import '../attendance/attendance_page.dart';
import '../home/home_page.dart';
import '../inbox/inbox_page.dart';
import '../leave/leave_page.dart';
import '../payroll/payroll_page.dart';
import '../profile/profile_extras_pages.dart';
import '../settings/change_password_page.dart';

/// Signed-in shell: sidebar, tab pages and the bottom bar.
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
    PageScaffold.menuHandler = _shell.openDrawer;
    // One-time photo for face attendance, when the account has none yet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = appNavigatorKey.currentContext;
      if (mounted && ctx != null) maybeAskForPhoto(ctx);
      _checkPassword();
    });
    AuthService.instance.addListener(_checkPassword);
  }

  bool _askedPassword = false;

  /// Batch 57: the company wants a new password: open Change password once.
  void _checkPassword() {
    if (_askedPassword ||
        !mounted ||
        !AuthService.instance.passwordChangeRequired) return;
    _askedPassword = true;
    final ctx = appNavigatorKey.currentContext;
    if (ctx != null)
      pushPage<void>(ctx, const ChangePasswordPage(required: true));
  }

  @override
  void dispose() {
    _shell.index.removeListener(_onTab);
    AuthService.instance.removeListener(_checkPassword);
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
        return const HomePage();
      case NavTab.attendance:
        return const AttendancePage();
      case NavTab.leave:
        return const LeavePage();
      case NavTab.payroll:
        return const PayrollPage();
      default:
        return const InboxPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _shell.index.value;
    final p = context.pal;
    return PopScope(
      canPop: current == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _shell.goTo(0);
      },
      child: Scaffold(
        key: _shell.scaffoldKey,
        drawer: const AppDrawer(),
        drawerEdgeDragWidth: 28,
        backgroundColor: p.ground,
        resizeToAvoidBottomInset: false,
        body: IndexedStack(
          index: current,
          children: [
            for (var i = 0; i < NavTab.all.length; i++)
              _visited.contains(i)
                  ? AnimatedOpacity(
                      opacity: i == current ? 1 : 0,
                      duration: const Duration(milliseconds: 220),
                      child: _page(i),
                    )
                  : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar:
            _BottomBar(current: current, onSelect: _shell.goTo),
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
    return ListenableBuilder(
      listenable: Listenable.merge([
        NotificationCenter.instance,
        TeamService.instance,
        AuthService.instance
      ]),
      builder: (context, _) {
        final inboxBadge = NotificationCenter.instance.unread +
            (TeamService.instance.isManager ? TeamService.instance.pending : 0);
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(top: BorderSide(color: p.hairline)),
          ),
          child: SafeArea(
            top: false,
            child: Align(
              heightFactor: 1,
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: SizedBox(
                  height: 64,
                  child: Row(
                    children: [
                      for (var i = 0; i < NavTab.all.length; i++)
                        if (PlanAccess.tab(i))
                          Expanded(
                            child: _BarItem(
                              tab: NavTab.all[i],
                              selected: i == current,
                              badge: i == NavTab.inbox ? inboxBadge : 0,
                              onTap: () {
                                if (i != current)
                                  HapticFeedback.selectionClick();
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
        );
      },
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem(
      {required this.tab,
      required this.selected,
      required this.onTap,
      this.badge = 0});
  final NavTab tab;
  final bool selected;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = selected ? p.primary : p.textMuted;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            width: selected ? 28 : 0,
            height: 3,
            decoration: BoxDecoration(
                color: p.primary,
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(3))),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedScale(
                      scale: selected ? 1.08 : 1,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(selected ? tab.activeIcon : tab.icon,
                          size: 23, color: color),
                    ),
                    if (badge > 0)
                      Positioned(
                        right: -10,
                        top: -5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          constraints:
                              const BoxConstraints(minWidth: 17, minHeight: 17),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: p.accent,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: p.surface, width: 1.5)),
                          child: Text(badge > 99 ? '99+' : '$badge',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                FitText(
                  tr(tab.label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
