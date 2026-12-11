import 'package:flutter/material.dart';

import '../pages/announcements.dart';
import '../pages/assets.dart';
import '../pages/calendar.dart';
import '../pages/employee_id_card.dart';
import '../pages/bonus.dart';
import '../pages/exit_page.dart';
import '../pages/gate_pass.dart';
import '../pages/helpdesk.dart';
import '../pages/hubs.dart';
import '../pages/loans.dart';
import '../pages/my_team.dart';
import '../pages/optional_holidays.dart';
import '../pages/profile.dart';
import '../pages/projects.dart';
import '../pages/reimbursements.dart';
import '../pages/settings.dart';
import '../pages/shift_swaps.dart';
import '../pages/shifts.dart';
import '../pages/sign_in_activity.dart';
import '../pages/tax.dart';
import '../pages/team_approvals.dart';
import '../pages/visitors.dart';
import '../pages/worklog.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../services/team_service.dart';
import 'common_widgets.dart';
import 'navigation.dart';
import 'theme_manager.dart';

/// One entry of the "More" list and of the side menu. Defined once so the two
/// never drift apart.
class MenuEntry {
  const MenuEntry({
    required this.id,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.page,
  });
  final String id;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Widget Function() page;
}

List<MenuEntry> menuEntries(AppPalette p) => [
  MenuEntry(id: 'announcements', icon: Icons.campaign_rounded, title: 'Announcements', subtitle: 'News from your organization', color: p.danger, page: () => const AnnouncementsPage()),
  MenuEntry(id: 'reimbursements', icon: Icons.request_quote_rounded, title: 'Reimbursements', subtitle: 'Claim money you paid out of pocket', color: p.orange, page: () => const ReimbursementsPage()),
  MenuEntry(id: 'projects', icon: Icons.folder_copy_rounded, title: 'Projects & Tasks', subtitle: 'My projects and assigned tasks', color: p.info, page: () => const ProjectsPage()),
  MenuEntry(id: 'shifts', icon: Icons.schedule_rounded, title: 'My shifts', subtitle: 'Shift timings and grace periods', color: p.accent, page: () => const MyShiftsPage()),
  MenuEntry(id: 'worklog', icon: Icons.edit_note_rounded, title: 'Work diary', subtitle: 'Log the work you did each day', color: p.success, page: () => const WorkDiaryPage()),
  MenuEntry(id: 'shift_swaps', icon: Icons.swap_horiz_rounded, title: 'Shift swaps', subtitle: 'Swap a shift with a colleague', color: p.secondary, page: () => const ShiftSwapsPage()),
  MenuEntry(id: 'gate_pass', icon: Icons.exit_to_app_rounded, title: 'Gate pass', subtitle: 'Step out during work hours', color: p.orange, page: () => const GatePassPage()),
  MenuEntry(id: 'optional_holidays', icon: Icons.celebration_rounded, title: 'Optional holidays', subtitle: 'Choose your festival days off', color: p.accent, page: () => const OptionalHolidaysPage()),
  MenuEntry(id: 'loans', icon: Icons.account_balance_wallet_rounded, title: 'Loans & advances', subtitle: 'Request money, track recovery', color: p.warning, page: () => const LoansPage()),
  MenuEntry(id: 'bonus', icon: Icons.card_giftcard_rounded, title: 'My bonus', subtitle: 'Balance and payouts', color: p.success, page: () => const BonusPage()),
  MenuEntry(id: 'sign_in_activity', icon: Icons.shield_outlined, title: 'Login activity', subtitle: 'Review access to your account', color: p.info, page: () => const SignInActivityPage()),
  MenuEntry(id: 'tax', icon: Icons.request_page_rounded, title: 'Income tax', subtitle: 'Regime, declarations and TDS', color: p.primary, page: () => const TaxPage()),
  MenuEntry(id: 'exit', icon: Icons.logout_rounded, title: 'Resignation', subtitle: 'Submit and track your resignation', color: p.danger, page: () => const ExitPage()),
  MenuEntry(id: 'team_approvals', icon: Icons.approval_rounded, title: 'Team approvals', subtitle: 'Requests waiting for you', color: p.success, page: () => const TeamApprovalsPage()),
  MenuEntry(id: 'my_team', icon: Icons.groups_rounded, title: 'My team', subtitle: 'People who report to you', color: p.info, page: () => const MyTeamPage()),
  MenuEntry(id: 'calendar', icon: Icons.calendar_month_rounded, title: 'Calendar', subtitle: 'Working days, weekly offs, holidays', color: p.warning, page: () => const CalendarPage()),
  MenuEntry(id: 'assets', icon: Icons.devices_other_rounded, title: 'My assets', subtitle: 'Equipment issued to you', color: p.info, page: () => const MyAssetsPage()),
  MenuEntry(id: 'helpdesk', icon: Icons.support_agent_rounded, title: 'Helpdesk', subtitle: 'Raise and track support tickets', color: p.danger, page: () => const HelpdeskPage()),
  MenuEntry(id: 'visitors', icon: Icons.how_to_reg_rounded, title: 'My visitors', subtitle: 'Visitors you are hosting', color: p.success, page: () => const MyVisitorsPage()),
  MenuEntry(id: 'id_card', icon: Icons.badge_rounded, title: 'My ID card', subtitle: 'Employee ID with scannable barcode', color: p.success, page: () => const EmployeeIdCardPage()),
  MenuEntry(id: 'profile', icon: Icons.person_rounded, title: 'My profile', subtitle: 'Account and employee details', color: p.primary, page: () => const ProfilePage()),
  MenuEntry(id: 'settings', icon: Icons.settings_rounded, title: 'Settings', subtitle: 'Theme, security and organization', color: p.accent, page: () => const SettingsPage()),
];

/// Side menu opened by the burger icon on the tab pages.
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  /// Closes the drawer, then runs [action] on the app navigator.
  void _go(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  Future<void> _logout(BuildContext context) async {
    Navigator.of(context).pop();
    final ctx = appNavigatorKey.currentContext;
    if (ctx == null) return;
    final ok = await showConfirmDialog(
      ctx,
      title: 'Sign out?',
      message: 'You will need to sign in again to use the app.',
      confirmLabel: 'Sign out',
      destructive: true,
    );
    if (ok) await AuthService.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final shell = ShellController.instance;
    final topInset = MediaQuery.paddingOf(context).top; // read before padding is removed below
    return Drawer(
      // About 70% of the screen width (never narrower than 260 or wider than 316).
      width: (MediaQuery.sizeOf(context).width * 0.7).clamp(260.0, 316.0).toDouble(),
      backgroundColor: p.sheet,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: Radius.circular(28))),
      // Full height: the header runs under the status bar, only the footer
      // keeps clear of the system navigation bar.
      child: MediaQuery.removePadding(
        context: context,
        removeTop: true,
        child: ListenableBuilder(
          listenable: Listenable.merge([AuthService.instance, shell.index, NotificationCenter.instance, TeamService.instance]),
          builder: (context, _) {
            final auth = AuthService.instance;
            final user = auth.user;
            final org = auth.selectedOrganization;
            final byId = {for (final e in menuEntries(p)) e.id: e};

            Widget tab(int i) => _DrawerTile(
              icon: NavTab.all[i].activeIcon,
              label: NavTab.all[i].label,
              color: p.primary,
              selected: shell.index.value == i,
              onTap: () => _go(context, () {
                appNavigatorKey.currentState?.popUntil((r) => r.isFirst);
                shell.goTo(i);
              }),
            );

            Widget page(String id, {int badge = 0}) {
              final e = byId[id]!;
              return _DrawerTile(
                icon: e.icon,
                label: e.title,
                color: e.color,
                badge: badge,
                onTap: () => _go(context, () {
                  appNavigatorKey.currentState?.push(MaterialPageRoute<void>(builder: (_) => e.page()));
                }),
              );
            }

            Widget hubTile(Hub h) => _DrawerTile(
              icon: h.icon,
              label: h.title,
              color: h.color,
              badge: h.id == 'team' ? TeamService.instance.pending : 0,
              onTap: () => _go(context, () {
                appNavigatorKey.currentState?.push(MaterialPageRoute<void>(builder: (_) => HubPage(hubId: h.id)));
              }),
            );

            return Column(
              children: [
                // ---- header (same gradient as the login screen)
                GestureDetector(
                  onTap: () => _go(context, () => appNavigatorKey.currentState?.push(MaterialPageRoute<void>(builder: (_) => const ProfilePage()))),
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(16, topInset + 22, 14, 22),
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.only(bottomRight: Radius.circular(28)),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [p.accent, p.secondary, p.primary],
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2.5),
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                          child: AppAvatar(name: user?.fullName ?? '', imageUrl: user?.photoUrl, size: 46),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(user?.fullName ?? '', style: context.tt.titleMedium!.copyWith(color: Colors.white), maxLines: 2, overflow: TextOverflow.ellipsis),
                              if (user != null && user.email.isNotEmpty)
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(user.email, style: context.tt.bodySmall!.copyWith(color: Colors.white.withValues(alpha: 0.85)), maxLines: 1),
                                ),
                              if (org != null)
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _go(context, () {
                                    final ctx = appNavigatorKey.currentContext;
                                    if (ctx != null) showOrganizationDetails(ctx);
                                  }),
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.apartment_rounded, size: 15, color: Colors.white),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            org.name,
                                            style: context.tt.bodySmall!.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        Icon(Icons.chevron_right_rounded, size: 16, color: Colors.white.withValues(alpha: 0.85)),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // ---- items
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    children: [
                      tab(0),
                      tab(1),
                      tab(2),
                      tab(3),
                      const _Label('Services'),
                      for (final h in visibleHubs(p)) hubTile(h),
                      const _Label('Account'),
                      page('profile'),
                      page('settings'),
                      if (auth.organizations.length > 1)
                        _DrawerTile(
                          icon: Icons.apartment_rounded,
                          label: 'Switch organization',
                          color: p.success,
                          onTap: () => _go(context, () {
                            final ctx = appNavigatorKey.currentContext;
                            if (ctx != null) showOrganizationPicker(ctx);
                          }),
                        ),
                    ],
                  ),
                ),
                // ---- footer
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                    child: SoftButton(label: 'Sign out', icon: Icons.logout_rounded, danger: true, onPressed: () => _logout(context)),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
      child: Text(text.toUpperCase(), style: context.tt.bodySmall!.copyWith(color: context.pal.textMuted, letterSpacing: 1.1, fontWeight: FontWeight.w700)),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.selected = false,
    this.badge = 0,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool selected;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? color.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, size: 20, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: context.tt.titleSmall!.copyWith(fontWeight: selected ? FontWeight.w800 : FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (badge > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: p.danger, borderRadius: BorderRadius.circular(20)),
                    child: Text(badge > 99 ? '99+' : '$badge', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
