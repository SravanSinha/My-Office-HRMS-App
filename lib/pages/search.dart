import 'package:flutter/material.dart';

import '../common/app_drawer.dart';
import '../common/common_widgets.dart';
import '../common/navigation.dart';
import '../common/theme_manager.dart';
import '../services/team_service.dart';
import 'settings.dart';

/// One thing the search can open.
class _Target {
  const _Target({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.keywords,
    required this.open,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  /// Extra words that should find this, lower case.
  final String keywords;
  final void Function(BuildContext context) open;

  bool matches(String q) {
    final hay = '${title.toLowerCase()} ${subtitle.toLowerCase()} $keywords';
    return q.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).every(hay.contains);
  }
}

/// Words people use for each option besides its title.
const Map<String, String> _keywords = {
  'announcements': 'news notice circular update',
  'reimbursements': 'claim expense bill refund',
  'projects': 'task work assigned',
  'shifts': 'timing roster schedule grace',
  'worklog': 'diary log daily report timesheet',
  'shift_swaps': 'swap exchange roster',
  'gate_pass': 'out pass step out permission',
  'optional_holidays': 'festival floating holiday',
  'loans': 'advance salary emi borrow',
  'bonus': 'incentive payout accrual',
  'sign_in_activity': 'audit login history password security',
  'tax': 'itr tds regime declaration 80c form 16',
  'exit': 'resign resignation notice fnf settlement',
  'team_approvals': 'approve reject pending manager',
  'my_team': 'reportees manager people',
  'calendar': 'holiday weekly off working days',
  'assets': 'laptop equipment device issued',
  'helpdesk': 'ticket support issue complaint',
  'visitors': 'guest visitor host',
  'id_card': 'badge barcode identity',
  'profile': 'account details photo name mobile',
  'settings': 'theme appearance organization preferences',
};

List<_Target> _targets(BuildContext context) {
  final p = context.pal;
  final manager = TeamService.instance.isManager;
  void goTab(BuildContext c, int tab) {
    Navigator.of(c).popUntil((r) => r.isFirst);
    ShellController.instance.goTo(tab);
  }

  final out = <_Target>[
    _Target(
      title: 'Home',
      subtitle: 'Dashboard',
      icon: Icons.home_rounded,
      color: p.primary,
      keywords: 'dashboard overview',
      open: (c) => goTab(c, NavTab.home),
    ),
    _Target(
      title: 'Attendance',
      subtitle: 'Punch in and out, records',
      icon: Icons.fingerprint_rounded,
      color: p.success,
      keywords: 'punch check in out present late correction regularize',
      open: (c) => goTab(c, NavTab.attendance),
    ),
    _Target(
      title: 'Leave',
      subtitle: 'Balance, apply, comp-off',
      icon: Icons.beach_access_rounded,
      color: p.accent,
      keywords: 'apply leave balance vacation sick comp off compensatory',
      open: (c) => goTab(c, NavTab.leave),
    ),
    _Target(
      title: 'Payroll',
      subtitle: 'Payslips and salary',
      icon: Icons.account_balance_wallet_rounded,
      color: p.warning,
      keywords: 'payslip salary ctc pay slip download',
      open: (c) => goTab(c, NavTab.payroll),
    ),
  ];
  for (final e in menuEntries(p)) {
    if ((e.id == 'team_approvals' || e.id == 'my_team') && !manager) continue;
    out.add(_Target(
      title: e.title,
      subtitle: e.subtitle,
      icon: e.icon,
      color: e.color,
      keywords: _keywords[e.id] ?? '',
      open: (c) => pushPage(c, e.page()),
    ));
  }
  out.add(_Target(
    title: 'Theme',
    subtitle: 'Change the app colours',
    icon: Icons.palette_rounded,
    color: p.accent,
    keywords: 'dark light appearance colour color',
    open: (c) => showThemeChooser(c),
  ));
  return out;
}

/// Search over every screen of the app. Works offline: it only reads the menu.
class MenuSearchPage extends StatefulWidget {
  const MenuSearchPage({super.key});

  @override
  State<MenuSearchPage> createState() => _MenuSearchPageState();
}

class _MenuSearchPageState extends State<MenuSearchPage> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final all = _targets(context);
    final q = _query.trim().toLowerCase();
    final shown = q.isEmpty ? all : all.where((t) => t.matches(q)).toList();
    return PageScaffold(
      title: 'Search',
      subtitle: 'Find any screen',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: AppTextField(
              controller: _controller,
              label: 'Search',
              hint: 'Payslip, loan, gate pass…',
              icon: Icons.search_rounded,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => _query = v),
              suffix: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: Icon(Icons.close_rounded, color: p.textMuted),
                      onPressed: () {
                        _controller.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'No match for "${_query.trim()}"',
                    message: 'Try another word, like payslip, leave or ticket.',
                  )
                : ListView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                    children: [
                      if (q.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                          child: Text(
                            'ALL SCREENS',
                            style: context.tt.labelMedium?.copyWith(color: p.textMuted, letterSpacing: 1.1, fontWeight: FontWeight.w800),
                          ),
                        ),
                      GlassCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (var i = 0; i < shown.length; i++) ...[
                              if (i > 0) Divider(height: 1, indent: 70, color: p.glassBorder),
                              _ResultRow(target: shown[i]),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.target});
  final _Target target;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = target;
    return Pressable(
      scale: 0.99,
      onTap: () => t.open(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: t.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
              child: Icon(t.icon, color: t.color, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.title, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(t.subtitle, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Icon(Icons.north_east_rounded, size: 18, color: p.textMuted),
          ],
        ),
      ),
    );
  }
}
