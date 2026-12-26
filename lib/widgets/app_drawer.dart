import 'package:flutter/material.dart';

import '../core/navigation.dart';
import '../core/plan_access.dart';
import '../core/theme/app_theme.dart';
import '../pages/growth/hiring_pages.dart';
import '../pages/growth/kudos_page.dart';
import '../pages/growth/performance_page.dart';
import '../pages/growth/surveys_page.dart';
import '../pages/profile/profile_extras_pages.dart';
import '../services/growth_service.dart';
import '../pages/announcements/announcements_page.dart';
import '../pages/assets/my_assets_page.dart';
import '../pages/bonus/bonus_page.dart';
import '../pages/exit/resignation_page.dart';
import '../pages/gate_pass/gate_pass_page.dart';
import '../pages/helpdesk/helpdesk_page.dart';
import '../pages/holidays/holiday_calendar_page.dart';
import '../pages/id_card/id_card_page.dart';
import '../pages/loans/loans_page.dart';
import '../pages/payroll/salary_structure_page.dart';
import '../pages/profile/profile_page.dart';
import '../pages/projects/projects_page.dart';
import '../pages/reimbursements/reimbursements_page.dart';
import '../pages/settings/activity_log_page.dart';
import '../pages/settings/settings_page.dart';
import '../pages/shifts/my_shifts_page.dart';
import '../pages/shifts/shift_swaps_page.dart';
import '../pages/tax/tax_page.dart';
import '../pages/team/team_overview_page.dart';
import '../pages/team/team_structure_page.dart';
import '../pages/visitors/my_visitors_page.dart';
import '../pages/worklog/work_diary_page.dart';
import '../services/auth_service.dart';
import '../services/team_service.dart';
import 'common_widgets.dart';

/// One sidebar destination. Also used by Search.
class MenuEntry {
  const MenuEntry({
    required this.id,
    required this.section,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.page,
    this.tab,
    this.managerOnly = false,
    this.keywords = '',
    this.inSidebar = true,
  });
  final String id;
  final String section;
  final IconData icon;
  final String title;
  final String subtitle;

  /// Either a page opened from the menu, or a bottom tab.
  final Widget Function()? page;
  final int? tab;
  final bool managerOnly;
  final String keywords;

  /// False for pages folded into another page: Search still finds them.
  final bool inSidebar;

  /// The sidebar row to highlight for an entry folded into another page.
  String? get parentId => const {
        'optional_holidays': 'calendar',
        'shift_swaps': 'shifts',
        'salary': 'payslips',
        'activity': 'settings',
        'my_documents': 'profile',
        'my_history': 'profile',
        'corrections': 'profile',
      }[id];

  /// Opens the destination (closing the sidebar first if it is open).
  void open(BuildContext context) {
    if (tab != null) {
      ShellController.instance.goTo(tab!);
    } else if (id == 'approvals') {
      ShellController.instance.openApprovals();
    } else if (page != null) {
      openFromMenu(context, page!(), id: inSidebar ? id : parentId);
    }
  }
}

/// Every sidebar destination, in order, grouped by section.
const List<String> menuSections = [
  'Time and attendance',
  'Leave and holidays',
  'Pay and benefits',
  'Work',
  'Workplace',
  'Growth',
  'My team',
  'Account',
];

/// Destinations of modules in the company plan (batch 54).
List<MenuEntry> menuEntries() =>
    _allMenuEntries().where((e) => PlanAccess.menu(e.id)).toList();

List<MenuEntry> _allMenuEntries() => [
      MenuEntry(
          id: 'attendance',
          section: 'Time and attendance',
          icon: Icons.fingerprint_rounded,
          title: tr('Attendance'),
          subtitle: tr('Punch, history, corrections'),
          tab: NavTab.attendance,
          keywords: 'punch selfie correction missed'),
      MenuEntry(
          id: 'shifts',
          section: 'Time and attendance',
          icon: Icons.schedule_rounded,
          title: tr('My shifts'),
          subtitle: tr('Shift timings and grace periods'),
          page: () => const MyShiftsPage(),
          keywords: 'roster timing'),
      MenuEntry(
          id: 'shift_swaps',
          section: 'Time and attendance',
          icon: Icons.swap_horiz_rounded,
          title: tr('Shift swaps'),
          subtitle: tr('Swap a shift with a colleague'),
          page: () => const ShiftSwapsPage(),
          keywords: 'exchange',
          inSidebar: false),
      MenuEntry(
          id: 'gate_pass',
          section: 'Time and attendance',
          icon: Icons.door_front_door_outlined,
          title: tr('Gate pass'),
          subtitle: tr('Step out during work hours'),
          page: () => const GatePassPage(),
          keywords: 'outing exit pass'),
      MenuEntry(
          id: 'leave',
          section: 'Leave and holidays',
          icon: Icons.event_available_rounded,
          title: tr('Leave'),
          subtitle: tr('Balances, apply, history, comp off'),
          tab: NavTab.leave,
          keywords: 'holiday vacation sick casual comp off'),
      MenuEntry(
          id: 'calendar',
          section: 'Leave and holidays',
          icon: Icons.calendar_month_rounded,
          title: tr('Holidays'),
          subtitle: tr('Holiday calendar and optional holidays'),
          page: () => const CalendarPage(),
          keywords: 'festival weekly off holiday calendar optional'),
      MenuEntry(
          id: 'optional_holidays',
          section: 'Leave and holidays',
          icon: Icons.celebration_outlined,
          title: tr('Optional holidays'),
          subtitle: tr('Choose your festival days off'),
          page: () => const CalendarPage(initialTab: 1),
          keywords: 'festival',
          inSidebar: false),
      MenuEntry(
          id: 'payslips',
          section: 'Pay and benefits',
          icon: Icons.receipt_long_rounded,
          title: tr('Payslips'),
          subtitle: tr('Monthly payslips and PDF'),
          tab: NavTab.payroll,
          keywords: 'salary slip pay'),
      MenuEntry(
          id: 'salary',
          section: 'Pay and benefits',
          icon: Icons.account_balance_rounded,
          title: tr('Salary structure'),
          subtitle: tr('CTC and monthly gross'),
          page: () => const SalaryStructurePage(),
          keywords: 'ctc gross package',
          inSidebar: false),
      MenuEntry(
          id: 'reimbursements',
          section: 'Pay and benefits',
          icon: Icons.request_quote_outlined,
          title: tr('Reimbursements'),
          subtitle: tr('Claim money you paid'),
          page: () => const ReimbursementsPage(),
          keywords: 'expense claim bill receipt'),
      MenuEntry(
          id: 'loans',
          section: 'Pay and benefits',
          icon: Icons.savings_outlined,
          title: tr('Loans and advances'),
          subtitle: tr('Request money, track recovery'),
          page: () => const LoansPage(),
          keywords: 'advance emi'),
      MenuEntry(
          id: 'bonus',
          section: 'Pay and benefits',
          icon: Icons.card_giftcard_rounded,
          title: tr('Bonus'),
          subtitle: tr('Balance and payouts'),
          page: () => const BonusPage(),
          keywords: 'incentive'),
      MenuEntry(
          id: 'tax',
          section: 'Pay and benefits',
          icon: Icons.percent_rounded,
          title: tr('Income tax'),
          subtitle: tr('Regime, declarations, TDS'),
          page: () => const TaxPage(),
          keywords: 'tds form 16 declaration proof regime'),
      MenuEntry(
          id: 'projects',
          section: 'Work',
          icon: Icons.folder_open_rounded,
          title: tr('Projects and tasks'),
          subtitle: tr('My projects, tasks and chat'),
          page: () => const ProjectsPage(),
          keywords: 'task chat'),
      MenuEntry(
          id: 'worklog',
          section: 'Work',
          icon: Icons.menu_book_rounded,
          title: tr('Work diary'),
          subtitle: tr('Log the work you did each day'),
          page: () => const WorkDiaryPage(),
          keywords: 'worklog timesheet hours'),
      MenuEntry(
          id: 'announcements',
          section: 'Work',
          icon: Icons.campaign_outlined,
          title: tr('Announcements'),
          subtitle: tr('News from your organization'),
          page: () => const AnnouncementsPage(),
          keywords: 'news notice'),
      MenuEntry(
          id: 'performance',
          section: 'Growth',
          icon: Icons.track_changes_rounded,
          title: tr('Performance'),
          subtitle: tr('Goals and reviews'),
          page: () => const PerformancePage(),
          keywords: 'review appraisal goals rating kra'),
      MenuEntry(
          id: 'kudos',
          section: 'Growth',
          icon: Icons.emoji_events_outlined,
          title: tr('Kudos'),
          subtitle: tr('Thank your colleagues'),
          page: () => const KudosPage(),
          keywords: 'recognition thanks badge appreciation'),
      MenuEntry(
          id: 'surveys',
          section: 'Growth',
          icon: Icons.how_to_vote_outlined,
          title: tr('Polls and surveys'),
          subtitle: tr('Have your say'),
          page: () => const SurveysPage(),
          keywords: 'poll survey vote feedback'),
      MenuEntry(
          id: 'referrals',
          section: 'Growth',
          icon: Icons.handshake_outlined,
          title: tr('Refer a friend'),
          subtitle: tr('People you referred'),
          page: () => const ReferralsPage(),
          keywords: 'referral reward hire'),
      MenuEntry(
          id: 'interviews',
          section: 'Growth',
          icon: Icons.record_voice_over_outlined,
          title: tr('Assigned interviews'),
          subtitle: tr('Candidates you interview'),
          page: () => const MyInterviewsPage(),
          keywords: 'interview candidate scorecard panel result'),
      MenuEntry(
          id: 'helpdesk',
          section: 'Workplace',
          icon: Icons.support_agent_rounded,
          title: tr('Helpdesk'),
          subtitle: tr('Raise and track tickets'),
          page: () => const HelpdeskPage(),
          keywords: 'ticket support issue'),
      MenuEntry(
          id: 'assets',
          section: 'Workplace',
          icon: Icons.laptop_mac_rounded,
          title: tr('My assets'),
          subtitle: tr('Equipment issued to you'),
          page: () => const MyAssetsPage(),
          keywords: 'laptop device'),
      MenuEntry(
          id: 'visitors',
          section: 'Workplace',
          icon: Icons.badge_outlined,
          title: tr('My visitors'),
          subtitle: tr('Visitors you are hosting'),
          page: () => const MyVisitorsPage(),
          keywords: 'guest'),
      MenuEntry(
          id: 'id_card',
          section: 'Workplace',
          icon: Icons.qr_code_2_rounded,
          title: tr('My ID card'),
          subtitle: tr('Digital employee badge'),
          page: () => const EmployeeIdCardPage(),
          keywords: 'badge barcode identity'),
      MenuEntry(
          id: 'team_structure',
          section: 'Workplace',
          icon: Icons.account_tree_outlined,
          title: tr('Team structure'),
          subtitle: tr('Who reports to whom'),
          page: () => const TeamStructurePage(),
          keywords: 'org chart hierarchy reporting manager tree'),
      MenuEntry(
          id: 'my_team',
          section: 'My team',
          icon: Icons.groups_rounded,
          title: tr('Team overview'),
          subtitle: tr('Today\'s status of your reportees'),
          page: () => const MyTeamPage(),
          managerOnly: true,
          keywords: 'reportees'),
      MenuEntry(
          id: 'approvals',
          section: 'My team',
          icon: Icons.fact_check_outlined,
          title: tr('Approvals'),
          subtitle: tr('Requests waiting for you'),
          managerOnly: true,
          keywords: 'approve reject requests'),
      MenuEntry(
          id: 'profile',
          section: 'Account',
          icon: Icons.person_outline_rounded,
          title: tr('My profile'),
          subtitle: tr('Personal, job and bank details'),
          page: () => const ProfilePage(),
          keywords: 'documents bank'),
      MenuEntry(
          id: 'my_documents',
          section: 'Account',
          icon: Icons.folder_copy_outlined,
          title: tr('My documents'),
          subtitle: tr('Letters, policies, certificates'),
          page: () => const MyDocumentsPage(),
          keywords: 'letter policy certificate acknowledge',
          inSidebar: false),
      MenuEntry(
          id: 'my_history',
          section: 'Account',
          icon: Icons.timeline_rounded,
          title: tr('My history'),
          subtitle: tr('Joining, promotions, transfers'),
          page: () => const MyHistoryPage(),
          keywords: 'promotion transfer timeline',
          inSidebar: false),
      MenuEntry(
          id: 'corrections',
          section: 'Account',
          icon: Icons.edit_note_rounded,
          title: tr('Request a correction'),
          subtitle: tr('Fix your name, contact or bank details'),
          page: () => const MyCorrectionsPage(),
          keywords: 'change name email mobile bank wrong correction',
          inSidebar: false),
      MenuEntry(
          id: 'settings',
          section: 'Account',
          icon: Icons.settings_outlined,
          title: tr('Settings'),
          subtitle: tr('Theme, language, app lock'),
          page: () => const SettingsPage(),
          keywords: 'theme language password lock'),
      MenuEntry(
          id: 'activity',
          section: 'Account',
          icon: Icons.history_rounded,
          title: tr('Activity log'),
          subtitle: tr('Sign-ins and changes'),
          page: () => const SignInActivityPage(),
          keywords: 'audit login',
          inSidebar: false),
      MenuEntry(
          id: 'exit',
          section: 'Account',
          icon: Icons.logout_rounded,
          title: tr('Resignation'),
          subtitle: tr('Submit and track your resignation'),
          page: () => const ExitPage(),
          keywords: 'exit resign settlement'),
    ];

/// Sidebar: profile header, organization switch, grouped sections.
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key, this.activeId});

  /// Highlights this entry (for pages opened from the sidebar).
  final String? activeId;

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
      title: '${tr('Sign out')}?',
      message: tr('You will need to sign in again to use the app.'),
      confirmLabel: tr('Sign out'),
      destructive: true,
    );
    if (ok) await AuthService.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final shell = ShellController.instance;
    final topInset = MediaQuery.paddingOf(context).top;
    return Drawer(
      width: (MediaQuery.sizeOf(context).width * 0.84)
          .clamp(270.0, 340.0)
          .toDouble(),
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
      child: MediaQuery.removePadding(
        context: context,
        removeTop: true,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            AuthService.instance,
            shell.index,
            TeamService.instance,
            GrowthState.instance
          ]),
          builder: (context, _) {
            final auth = AuthService.instance;
            final user = auth.user;
            final org = auth.selectedOrganization;
            final manager = TeamService.instance.isManager;
            final growth = GrowthState.instance;
            final entries = menuEntries()
                .where((e) =>
                    e.inSidebar &&
                    (manager || !e.managerOnly) &&
                    (e.id != 'interviews' || growth.hasInterviews))
                .toList();
            final onPageFromMenu = activeId != null;
            String? active = activeId;
            if (!onPageFromMenu) {
              const tabIds = {
                NavTab.attendance: 'attendance',
                NavTab.leave: 'leave',
                NavTab.payroll: 'payslips'
              };
              active = shell.index.value == NavTab.home
                  ? 'home'
                  : tabIds[shell.index.value];
            }
            return Column(
              children: [
                _Header(
                  topInset: topInset,
                  name: user?.fullName ?? '',
                  line: [user?.designationName, user?.employeeCode]
                      .whereType<String>()
                      .where((s) => s.isNotEmpty)
                      .join(' · '),
                  photo: user?.photoUrl,
                  orgName: org?.name,
                  orgLogo: org?.logoUrl,
                  canSwitch: auth.organizations.length > 1,
                  onProfile: () => _go(context, () {
                    final ctx = appNavigatorKey.currentContext;
                    if (ctx != null)
                      openFromMenu(ctx, const ProfilePage(), id: 'profile');
                  }),
                  onOrg: () => _go(context, () {
                    final ctx = appNavigatorKey.currentContext;
                    if (ctx == null) return;
                    showOrganizationDetails(ctx);
                  }),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(top: 8, bottom: 8),
                    children: [
                      _Item(
                        icon: Icons.home_rounded,
                        label: tr('Home'),
                        active: active == 'home',
                        onTap: () =>
                            _go(context, () => shell.goTo(NavTab.home)),
                      ),
                      for (final section in menuSections)
                        if (entries.any((e) => e.section == section)) ...[
                          _Group(tr(section)),
                          for (final e
                              in entries.where((e) => e.section == section))
                            _Item(
                              icon: e.icon,
                              label: tr(e.title),
                              active: active == e.id,
                              badge: switch (e.id) {
                                'approvals' => TeamService.instance.pending,
                                'interviews' => growth.interviewsDue,
                                'surveys' => growth.openSurveys,
                                'profile' => growth.documentsToAck,
                                'performance' =>
                                  growth.selfReviewDue == null ? 0 : 1,
                                _ => 0,
                              },
                              onTap: () => _go(context, () {
                                final ctx = appNavigatorKey.currentContext;
                                if (ctx != null) e.open(ctx);
                              }),
                            ),
                        ],
                      _Item(
                        icon: Icons.power_settings_new_rounded,
                        label: tr('Sign out'),
                        danger: true,
                        onTap: () => _logout(context),
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
                    decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: p.hairline))),
                    child: Row(
                      children: [
                        Image.asset('assets/icons/icon_foreground.png',
                            width: 22,
                            height: 22,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox(width: 22)),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(tr('Powered by My Office HRMS'),
                                style: context.tt.bodySmall)),
                      ],
                    ),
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

class _Header extends StatelessWidget {
  const _Header({
    required this.topInset,
    required this.name,
    required this.line,
    required this.photo,
    required this.orgName,
    required this.orgLogo,
    required this.canSwitch,
    required this.onProfile,
    required this.onOrg,
  });

  final double topInset;
  final String name;
  final String line;
  final String? photo;
  final String? orgName;
  final String? orgLogo;
  final bool canSwitch;
  final VoidCallback onProfile;
  final VoidCallback onOrg;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(gradient: p.header),
      clipBehavior: Clip.hardEdge,
      child: Stack(
        children: [
          HeaderRibbon(
              color: Colors.white.withValues(alpha: 0.16),
              top: topInset,
              right: -70,
              width: 230),
          Padding(
            padding: EdgeInsets.fromLTRB(18, topInset + 22, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: onProfile,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: const BoxDecoration(
                            shape: BoxShape.circle, color: Colors.white),
                        child: AppAvatar(name: name, imageUrl: photo, size: 52),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.tt.titleMedium!.copyWith(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800)),
                            if (line.isNotEmpty)
                              Text(line,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.tt.bodySmall!.copyWith(
                                      color: Colors.white
                                          .withValues(alpha: 0.85))),
                            const SizedBox(height: 4),
                            Text('${tr('View profile')} ›',
                                style: context.tt.labelMedium!.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (orgName != null) ...[
                  const SizedBox(height: 14),
                  GestureDetector(
                    onTap: onOrg,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(5, 5, 10, 5),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OrgLogo(name: orgName!, url: orgLogo, size: 22),
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 190),
                            child: Text(orgName!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.tt.labelMedium!.copyWith(
                                    color: const Color(0xFF0B1B33),
                                    fontWeight: FontWeight.w700)),
                          ),
                          if (canSwitch) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.swap_horiz_rounded,
                                size: 16, color: Color(0xFF0B1B33))
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Organization logo from the API, or its initials on a neutral tile.
class OrgLogo extends StatelessWidget {
  const OrgLogo({super.key, required this.name, this.url, this.size = 40});
  final String name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: const Color(0xFF0F3D3E),
          borderRadius: BorderRadius.circular(size * 0.27)),
      child: Text(Fmt.initials(name),
          style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: size * 0.4)),
    );
    if (url == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.27),
      child: Image.network(url!,
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => fallback),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Text(text,
          style: context.tt.labelSmall!.copyWith(
              color: context.pal.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700)),
    );
  }
}

/// Sidebar row. The active row is a tinted full-width band with a slim
/// left bar.
class _Item extends StatefulWidget {
  const _Item(
      {required this.icon,
      required this.label,
      required this.onTap,
      this.active = false,
      this.badge = 0,
      this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final int badge;
  final bool danger;

  @override
  State<_Item> createState() => _ItemState();
}

class _ItemState extends State<_Item> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fg =
        widget.danger ? p.danger : (widget.active ? p.primary : p.textPrimary);
    final iconColor =
        widget.danger ? p.danger : (widget.active ? p.primary : p.textMuted);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InkWell(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
          decoration: BoxDecoration(
            gradient: widget.active
                ? LinearGradient(
                    colors: [p.primarySoft, p.primarySoft.withValues(alpha: 0)],
                    stops: const [0.6, 1])
                : null,
            color: widget.active ? null : (_hover ? p.ground : null),
            border: Border(
                left: BorderSide(
                    color: widget.active ? p.primary : Colors.transparent,
                    width: 3)),
          ),
          child: Row(
            children: [
              Icon(widget.icon, size: 21, color: iconColor),
              const SizedBox(width: 14),
              Expanded(
                child: Text(widget.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.titleSmall!.copyWith(
                        color: fg,
                        fontWeight:
                            widget.active ? FontWeight.w700 : FontWeight.w600)),
              ),
              if (widget.badge > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: p.accentSoft,
                      borderRadius: BorderRadius.circular(8)),
                  child: Text('${widget.badge}',
                      style: TextStyle(
                          color: p.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w800)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
