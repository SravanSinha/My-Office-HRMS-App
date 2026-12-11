import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../common/common_widgets.dart';
import '../common/navigation.dart';
import '../common/theme_manager.dart';
import '../models/dashboard_model.dart';
import '../services/auth_service.dart';
import '../services/dashboard_service.dart';
import '../services/team_service.dart';
import 'announcements.dart';
import 'calendar.dart';
import 'gate_pass.dart';
import 'helpdesk.dart';
import 'notifications.dart';
import 'profile.dart';
import 'settings.dart';
import 'projects.dart';
import 'reimbursements.dart';
import 'search.dart';
import 'team_approvals.dart';

/// Home tab. ONE call (`reports/dashboard/`) fills everything; the server
/// decides which widgets the signed-in user may see, so the layout below only
/// draws what `available_widgets` contains.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  DashboardData? _data;
  String? _error;
  bool _loading = true;
  int _epoch = 0;

  // Celebrations: minimised state is remembered per day.
  bool _minimized = false;
  String? _minKeyLoaded;

  // Scroll position drives the pinned top bar (menu button stays reachable).
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<double> _offset = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _load();
    DataRefresh.instance.addListener(_onDataChanged);
    _scroll.addListener(() => _offset.value = _scroll.hasClients ? _scroll.offset : 0);
  }

  @override
  void dispose() {
    DataRefresh.instance.removeListener(_onDataChanged);
    _scroll.dispose();
    _offset.dispose();
    super.dispose();
  }

  void _onDataChanged() {
    if (mounted) _load(silent: true);
  }

  Future<void> _load({bool silent = false}) async {
    final epoch = ++_epoch;
    if (!silent && _data == null) setState(() => _loading = true);
    final res = await DashboardService.instance.load();
    if (!mounted || epoch != _epoch) return;
    if (res.ok && res.data != null) {
      setState(() {
        _data = res.data;
        _error = null;
        _loading = false;
      });
      _loadMinimized(res.data!);
    } else {
      setState(() {
        _loading = false;
        if (_data == null) {
          _error = res.message;
        }
      });
      if (_data != null) showAppSnack(context, res.message, error: true);
    }
  }

  // ------------------------------------------------------------ celebrations

  String _minKey(DashboardData d) {
    final day = d.celebrations.raw['date']?.toString() ?? Fmt.ymd(DateTime.now());
    return 'celebration_minimized_$day';
  }

  Future<void> _loadMinimized(DashboardData d) async {
    final key = _minKey(d);
    if (_minKeyLoaded == key) return;
    _minKeyLoaded = key;
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getBool(key) ?? false;
      if (mounted && v != _minimized) setState(() => _minimized = v);
    } catch (_) {}
  }

  Future<void> _setMinimized(bool v) async {
    setState(() => _minimized = v);
    final d = _data;
    if (d == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_minKey(d), v);
    } catch (_) {}
  }

  Future<void> _openCelebrations(DashboardData d) async {
    await showAppSheet<void>(
      context,
      title: 'Celebrations today',
      subtitle: Fmt.date(DateTime.now()),
      builder: (ctx) => _CelebrationSheet(data: d.celebrations),
    );
    // Closing the pop-up shrinks the party button to a small dot for today.
    if (mounted) await _setMinimized(true);
  }

  // ------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final d = _data;
    final showFab = d != null && d.has('celebrations') && d.celebrations.count > 0;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: showFab
          ? _CelebrationFab(
        count: d.celebrations.count,
        minimized: _minimized,
        onTap: () => _openCelebrations(d),
      )
          : null,
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: () => _load(silent: true),
            color: p.primary,
            backgroundColor: p.sheet,
            edgeOffset: MediaQuery.paddingOf(context).top,
            child: ListView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                // Header and the quick-action card scroll together with the page.
                FadeSlideIn(
                  child: Stack(
                    children: [
                      // Room under the header so the white card can overlap it.
                      const Padding(padding: EdgeInsets.only(bottom: 54), child: _Header()),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 0,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 688),
                            child: SizedBox(height: 108, child: _quickActions()),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_loading && d == null) ..._skeleton()
                          else if (d == null) _errorCard(_error ?? 'Could not load the dashboard.')
                          else ..._content(d),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(top: 0, left: 0, right: 0, child: _PinnedBar(offset: _offset)),
          if (PageScaffold.menuHandler != null)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 10,
              left: 16,
              child: AppIconButton(
                icon: Icons.menu_rounded,
                size: 40,
                color: p.primary,
                tooltip: 'Menu',
                onTap: PageScaffold.menuHandler,
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ quick actions

  Widget _quickActions() {
    final p = context.pal;
    Widget item(IconData icon, String label, Color color, VoidCallback onTap) {
      return Expanded(
        child: Pressable(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, size: 26, color: color),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: context.tt.labelMedium!.copyWith(color: p.textPrimary), maxLines: 1),
              ),
            ],
          ),
        ),
      );
    }

    return GlassCard(
      radius: AppRadius.lg,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          item(Icons.event_available_rounded, 'Attendance', p.secondary, () => ShellController.instance.goTo(NavTab.attendance)),
          item(Icons.eco_rounded, 'Leave', p.accent, () => ShellController.instance.goTo(NavTab.leave)),
          item(Icons.task_alt_rounded, 'Tasks', p.primary, () => pushPage(context, const ProjectsPage(initialTab: 1))),
          item(Icons.account_balance_wallet_rounded, 'Payroll', p.warning, () => ShellController.instance.goTo(NavTab.payroll)),
        ],
      ),
    );
  }

  List<Widget> _skeleton() => const [
    SkeletonBox(height: 84, radius: AppRadius.lg),
    SizedBox(height: 12),
    SkeletonBox(height: 220, radius: AppRadius.xl),
    SizedBox(height: 12),
    SkeletonBox(height: 160, radius: AppRadius.lg),
  ];

  Widget _errorCard(String message) => GlassCard(
    child: Row(
      children: [
        Icon(Icons.cloud_off_rounded, color: context.pal.textMuted),
        const SizedBox(width: 12),
        Expanded(child: Text(message, style: context.tt.bodyMedium)),
        TextButton(onPressed: _load, child: const Text('Retry')),
      ],
    ),
  );

  Widget _failedCard(String title) => GlassCard(
    child: Row(
      children: [
        Icon(Icons.error_outline_rounded, size: 20, color: context.pal.textMuted),
        const SizedBox(width: 10),
        Expanded(child: Text('Could not load $title.', style: context.tt.bodyMedium)),
        TextButton(onPressed: () => _load(silent: true), child: const Text('Retry')),
      ],
    ),
  );

  /// Header + card for one widget; skipped when the user has no access, and a
  /// small "Could not load" card when only that widget failed.
  List<Widget> _section(
      DashboardData d,
      String key,
      String title,
      Widget? Function() build, {
        String? action,
        VoidCallback? onAction,
        bool header = true,
      }) {
    if (!d.has(key)) return const [];
    final Widget? body = d.failedOf(key) ? _failedCard(title) : (d.loaded(key) ? build() : null);
    if (body == null) return const [];
    return [
      if (header) SectionHeader(title: title, action: action, onAction: onAction) else const SizedBox(height: 12),
      body,
    ];
  }

  List<Widget> _content(DashboardData d) {
    return [
      const SectionHeader(title: 'At a glance'),
      FadeSlideIn(delay: const Duration(milliseconds: 40), child: _kpiRow(d)),
      if (d.has('my_today')) ...[
        const SizedBox(height: 12),
        FadeSlideIn(
          delay: const Duration(milliseconds: 80),
          child: d.failedOf('my_today')
              ? _failedCard("today's attendance")
              : (d.today == null ? const SizedBox.shrink() : _PunchCard(today: d.today!)),
        ),
        const SizedBox(height: 16),
        const FadeSlideIn(delay: Duration(milliseconds: 120), child: _QuickActions()),
      ],
      _AttentionCard(data: d),
      ..._section(d, 'team_today', 'My team today', () => _teamCard(d.team!, 'team members')),
      ..._section(d, 'org_today', 'Organisation today', () => _teamCard(d.org!, 'employees')),
      ..._section(d, 'attendance_trend', 'Attendance · last 30 days', () => _trendCard(d.trend!)),
      ..._section(d, 'my_month', 'This month', () => _monthCard(d.month!)),
      ..._section(d, 'my_leave_balance', 'Leave balance', () => _balances(d.balances),
          action: 'Apply', onAction: () => ShellController.instance.goTo(NavTab.leave)),
      ..._section(d, 'my_work', 'My work', () => _work(d.work!),
          action: 'View all', onAction: () => pushPage(context, const ProjectsPage(initialTab: 1))),
      ..._overview(d),
      ..._section(d, 'upcoming_holidays', 'Upcoming holidays', () => _holidays(d.holidays),
          action: 'Calendar', onAction: () => pushPage(context, const CalendarPage())),
      ..._section(d, 'my_recent_leaves', 'Recent leave', () => _recentLeaves(d.recentLeaves)),
    ];
  }

  // ---------------------------------------------------------------- KPI strip

  Widget _kpiRow(DashboardData d) {
    final p = context.pal;
    final tiles = <Widget>[];
    final m = d.month;
    if (m != null) {
      tiles.add(_KpiTile(
        icon: Icons.check_circle_rounded,
        label: 'Present',
        value: m.present.toDouble(),
        color: p.success,
        onTap: () => ShellController.instance.goTo(NavTab.attendance),
      ));
      tiles.add(_KpiTile(
        icon: Icons.alarm_rounded,
        label: 'Late days',
        value: m.lateDays.toDouble(),
        color: p.warning,
        onTap: () => ShellController.instance.goTo(NavTab.attendance),
      ));
    }
    if (d.has('my_leave_balance') && d.loaded('my_leave_balance')) {
      final left = d.balances.fold<double>(0, (s, b) => s + b.available);
      tiles.add(_KpiTile(
        icon: Icons.beach_access_rounded,
        label: 'Leave left',
        value: left,
        color: p.info,
        onTap: () => ShellController.instance.goTo(NavTab.leave),
      ));
    }
    final w = d.work;
    if (w != null) {
      tiles.add(_KpiTile(
        icon: Icons.task_alt_rounded,
        label: 'Tasks due',
        value: w.tasksDue.length.toDouble(),
        color: p.accent,
        onTap: () => pushPage(context, const ProjectsPage(initialTab: 1)),
      ));
    }
    final team = d.team;
    if (team != null) {
      tiles.add(_KpiTile(
        icon: Icons.groups_rounded,
        label: 'Team in',
        value: team.present.toDouble(),
        suffix: '/${team.total}',
        color: p.primary,
      ));
    }
    final ap = d.approvals;
    if (ap != null) {
      tiles.add(_KpiTile(
        icon: Icons.pending_actions_rounded,
        label: 'Approvals',
        value: ap.total.toDouble(),
        color: p.orange,
      ));
    }
    final org = d.org;
    if (org != null) {
      tiles.add(_KpiTile(
        icon: Icons.apartment_rounded,
        label: 'In office',
        value: org.present.toDouble(),
        suffix: '/${org.total}',
        color: p.primary,
      ));
      tiles.add(_KpiTile(
        icon: Icons.person_off_rounded,
        label: 'Absent',
        value: org.absent.toDouble(),
        color: p.danger,
      ));
    }
    if (tiles.isEmpty) return const SizedBox.shrink();
    // Two tiles per row; every tile shares the row width.
    final cols = tiles.length == 1 ? 1 : 2;
    return LayoutBuilder(builder: (context, c) {
      const gap = 10.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final t in tiles) SizedBox(width: w, child: t)],
      );
    });
  }

  // ------------------------------------------------------------ announcements

  // ----------------------------------------------------------- team / org bar

  Widget _teamCard(DashCounts c, String noun) {
    final p = context.pal;
    final parts = <_Part>[
      _Part('Present', c.present, p.success),
      _Part('On leave', c.onLeave, p.info),
      _Part('Absent', c.absent, p.danger),
      _Part('Day off', c.dayOff, p.accent),
      _Part('Not punched', c.notPunched, p.textMuted),
    ];
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _AnimatedCount(value: c.present.toDouble(), style: context.tt.headlineMedium),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('of ${c.total} $noun in', style: context.tt.bodyMedium),
              ),
              const Spacer(),
              if (c.late > 0)
                StatusChip(status: 'LATE', label: '${c.late} late', kind: StatusKind.warning, dense: true),
            ],
          ),
          const SizedBox(height: 12),
          _SplitBar(parts: parts),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final s in parts.where((e) => e.value > 0))
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 9, height: 9, decoration: BoxDecoration(color: s.color, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text('${s.label} ${s.value}', style: context.tt.bodySmall),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget? _trendCard(DashChart chart) {
    if (chart.isEmpty) return null;
    final p = context.pal;
    // Only the two lines that matter on a phone.
    final wanted = <String, Color>{'Present': p.success, 'Absent': p.danger};
    final lines = [
      for (final s in chart.series)
        if (wanted.containsKey(s.name)) _Line(s.name, s.data, wanted[s.name]!),
    ];
    if (lines.isEmpty) return null;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 110, width: double.infinity, child: CustomPaint(painter: _TrendPainter(lines, p.glassBorder))),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(chart.labels.first, style: context.tt.labelSmall),
              const Spacer(),
              for (final l in lines) ...[
                Container(width: 9, height: 9, decoration: BoxDecoration(color: l.color, shape: BoxShape.circle)),
                const SizedBox(width: 5),
                Text(l.name, style: context.tt.labelSmall),
                const SizedBox(width: 12),
              ],
              Text(chart.labels.last, style: context.tt.labelSmall),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- my month

  Widget _monthCard(DashMonth m) {
    final p = context.pal;
    final series = m.chart.series.firstOrNull?.data ?? const <double>[];
    final labels = m.chart.labels;
    const maxBars = 10;
    final from = math.max(0, series.length - maxBars);
    final values = series.sublist(from);
    final days = [for (var i = from; i < series.length && i < labels.length; i++) labels[i].split(' ').first];
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _MiniStat(label: 'Present', value: '${m.present}', color: p.success),
              _MiniStat(label: 'Half day', value: '${m.halfDays}', color: p.orange),
              _MiniStat(label: 'Absent', value: '${m.absent}', color: p.danger),
              _MiniStat(label: 'On leave', value: '${m.onLeave}', color: p.info),
            ],
          ),
          if (m.overtimeHours > 0 || m.lateMinutes > 0) ...[
            const SizedBox(height: 10),
            Text(
              [
                if (m.lateMinutes > 0) 'Late ${Fmt.minutes(m.lateMinutes)}',
                if (m.overtimeHours > 0) 'Overtime ${m.overtimeHours.toStringAsFixed(1)} h',
              ].join('  ·  '),
              style: context.tt.bodySmall,
            ),
          ],
          if (values.isNotEmpty && days.length == values.length) ...[
            const SizedBox(height: 14),
            Text('Hours worked · last ${values.length} days', style: context.tt.labelMedium),
            const SizedBox(height: 10),
            MiniBarChart(values: values, labels: days, height: 64, highlightIndex: values.length - 1),
          ],
        ],
      ),
    );
  }

  Widget? _balances(List<DashLeaveBalance> list) {
    final p = context.pal;
    if (list.isEmpty) return GlassCard(child: Text('No leave balances yet.', style: context.tt.bodyMedium));
    final shown = list.take(4).toList();
    return GlassCard(
      onTap: () => ShellController.instance.goTo(NavTab.leave),
      child: Column(
        children: [
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: Text(shown[i].leaveType, style: context.tt.titleSmall)),
                Text('${Fmt.days(shown[i].available)} left of ${Fmt.days(shown[i].allocated)}', style: context.tt.labelMedium),
              ],
            ),
            const SizedBox(height: 7),
            AppProgress(
              value: shown[i].allocated <= 0 ? 0 : (shown[i].used + shown[i].pending) / shown[i].allocated,
              color: p.primary,
              height: 6,
            ),
          ],
          if (list.length > shown.length) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: Text('+${list.length - shown.length} more', style: context.tt.labelSmall),
            ),
          ],
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- my work

  Widget _work(DashWork w) {
    final p = context.pal;
    final tasks = w.tasksDue.take(3).toList();
    return GlassCard(
      child: Column(
        children: [
          Row(
            children: [
              _MiniStat(label: 'Open tickets', value: '${w.openTickets}', color: p.warning),
              if (w.assignedTickets > 0) _MiniStat(label: 'Assigned to me', value: '${w.assignedTickets}', color: p.orange),
              _MiniStat(label: 'Assets held', value: '${w.assetsHeld}', color: p.accent),
            ],
          ),
          if (tasks.isNotEmpty) ...[
            const SizedBox(height: 12),
            Divider(color: p.glassBorder, height: 1),
            for (final t in tasks)
              Pressable(
                onTap: () => pushPage(context, TaskDetailPage(taskId: t.id)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: p.textMuted.withValues(alpha: 0.7), width: 1.5),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text(
                              '${t.project}${t.dueDate == null ? '' : '  ·  ${t.overdue ? 'Overdue' : 'Due'} ${Fmt.dayMonth(t.dueDate)}'}',
                              style: context.tt.bodySmall!.copyWith(color: t.overdue ? p.danger : null),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusChip(status: t.status, dense: true),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------- admin-style overview tiles

  List<Widget> _overview(DashboardData d) {
    final p = context.pal;
    final tiles = <Widget>[];
    void add(String key, Widget? Function() build) {
      if (!d.has(key)) return;
      if (d.failedOf(key)) {
        tiles.add(_OverviewTile(icon: Icons.error_outline_rounded, label: Fmt.humanize(key), value: '—', caption: 'Could not load', color: p.textMuted));
        return;
      }
      final w = build();
      if (w != null) tiles.add(w);
    }

    add('headcount', () {
      final h = d.headcount;
      if (h == null) return null;
      return _OverviewTile(
        icon: Icons.badge_rounded,
        label: 'Employees',
        value: '${h.total}',
        caption: '+${h.joined} joined · ${h.exited} left',
        color: p.primary,
      );
    });
    add('recent_leave_requests', () {
      final r = d.leaveRequests;
      if (r == null) return null;
      return _OverviewTile(icon: Icons.beach_access_rounded, label: 'Leave requests', value: '${r.pending}', caption: 'pending', color: p.info);
    });
    add('pending_approvals', () => null);
    add('helpdesk', () {
      final h = d.helpdesk;
      if (h == null) return null;
      return _OverviewTile(icon: Icons.support_agent_rounded, label: 'Helpdesk', value: '${h.open}', caption: '${h.unassigned} unassigned', color: p.warning);
    });
    add('assets', () {
      final a = d.assets;
      if (a == null) return null;
      return _OverviewTile(
        icon: Icons.devices_rounded,
        label: 'Assets',
        value: '${a.total}',
        caption: a.warrantyEnding > 0 ? '${a.warrantyEnding} warranty ending' : 'all in order',
        color: p.accent,
      );
    });
    add('visitors_today', () {
      final v = d.visitors;
      if (v == null) return null;
      return _OverviewTile(icon: Icons.badge_outlined, label: 'Visitors today', value: '${v.total}', caption: '${v.inside} inside now', color: p.secondary);
    });
    add('projects', () {
      final pr = d.projects;
      if (pr == null) return null;
      return _OverviewTile(
        icon: Icons.folder_copy_rounded,
        label: 'Open tasks',
        value: '${pr.openTasks}',
        caption: '${pr.overdue} overdue · ${pr.dueThisWeek} this week',
        color: pr.overdue > 0 ? p.orange : p.info,
      );
    });
    add('recruitment_pipeline', () {
      final r = d.recruitment;
      if (r == null) return null;
      return _OverviewTile(icon: Icons.person_search_rounded, label: 'Applicants', value: '${r.openApplicants}', caption: '${r.joiningThisMonth} joining this month', color: p.primary);
    });
    add('payroll_summary', () {
      final pay = d.payroll;
      if (pay == null || !pay.hasRun) return null;
      return _OverviewTile(
        icon: Icons.payments_rounded,
        label: 'Last payroll',
        value: Fmt.money(pay.net),
        caption: '${pay.employees} employees · ${Fmt.humanize(pay.status)}',
        color: p.success,
      );
    });
    add('receivables', () {
      final r = d.receivables;
      if (r == null) return null;
      return _OverviewTile(icon: Icons.account_balance_wallet_rounded, label: 'Outstanding', value: Fmt.money(r.outstanding), caption: '${Fmt.money(r.overdue)} overdue', color: p.orange);
    });
    add('expenses', () {
      final e = d.expenses;
      if (e == null) return null;
      return _OverviewTile(icon: Icons.receipt_long_rounded, label: 'Expenses', value: Fmt.money(e.total), caption: '${Fmt.money(e.unpaid)} unpaid', color: p.danger);
    });

    if (tiles.isEmpty) return const [];
    return [
      const SectionHeader(title: 'Overview'),
      LayoutBuilder(builder: (context, c) {
        final w = (c.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      }),
    ];
  }

  // -------------------------------------------------------------- lists

  Widget? _holidays(List<DashHoliday> list) {
    final p = context.pal;
    if (list.isEmpty) return GlassCard(child: Text('No upcoming holidays.', style: context.tt.bodyMedium));
    final shown = list.take(3).toList();
    return GlassCard(
      child: Column(
        children: [
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) Divider(color: p.glassBorder, height: 20),
            Row(
              children: [
                Container(
                  width: 48,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(color: p.accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    children: [
                      Text('${shown[i].day?.day ?? ''}', style: context.tt.titleMedium),
                      Text(shown[i].day == null ? '' : Fmt.monthShort(shown[i].day!.month), style: context.tt.labelSmall),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(shown[i].name, style: context.tt.titleSmall),
                      Text(
                        [
                          if (shown[i].day != null) Fmt.weekdayShort(shown[i].day!),
                          if (shown[i].holidayType.isNotEmpty) Fmt.humanize(shown[i].holidayType),
                        ].join(' · '),
                        style: context.tt.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (shown[i].isOptional) const StatusChip(status: 'OPTIONAL', label: 'Optional', kind: StatusKind.info, dense: true),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget? _recentLeaves(List<DashRecentLeave> list) {
    final p = context.pal;
    if (list.isEmpty) return null;
    final shown = list.take(3).toList();
    return GlassCard(
      onTap: () => ShellController.instance.goTo(NavTab.leave),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) Divider(color: p.glassBorder, height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(shown[i].leaveType, style: context.tt.titleSmall),
                        Text(
                          '${Fmt.dayMonth(shown[i].from)}${shown[i].to == shown[i].from ? '' : ' – ${Fmt.dayMonth(shown[i].to)}'}  ·  ${Fmt.days(shown[i].days)} day(s)',
                          style: context.tt.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  StatusChip(status: shown[i].status, dense: true),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// Header
// =============================================================================

/// Slim bar that fades in once the page is scrolled, so the menu button, bell
/// and profile stay in reach while the big header has scrolled away.
class _PinnedBar extends StatelessWidget {
  const _PinnedBar({required this.offset});
  final ValueNotifier<double> offset;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final top = MediaQuery.paddingOf(context).top;
    return ValueListenableBuilder<double>(
      valueListenable: offset,
      builder: (context, y, _) {
        final t = ((y - 70) / 50).clamp(0.0, 1.0).toDouble();
        if (t <= 0) return const SizedBox.shrink();
        return Opacity(
          opacity: t,
          child: ListenableBuilder(
            listenable: AuthService.instance,
            builder: (context, _) {
              final user = AuthService.instance.user;
              final name = user?.firstName.isNotEmpty == true ? user!.firstName : (user?.fullName ?? 'Welcome');
              return Container(
                padding: EdgeInsets.fromLTRB(16, top + 10, 16, 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [p.accent, p.secondary, p.primary],
                  ),
                  boxShadow: [BoxShadow(color: p.shadowDark, blurRadius: 14, offset: const Offset(0, 4))],
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Row(
                      children: [
                        if (PageScaffold.menuHandler != null) const SizedBox(width: 50),
                        Expanded(
                          child: Text(
                            'Hi, $name',
                            style: context.tt.titleMedium!.copyWith(color: Colors.white),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const NotificationBell(),
                        const SizedBox(width: 8),
                        Pressable(
                          onTap: () => pushPage(context, const ProfilePage()),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                            child: AppAvatar(name: user?.fullName ?? '', imageUrl: user?.photoUrl, size: 34),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final top = MediaQuery.paddingOf(context).top;
    const onHeader = Colors.white;
    return ListenableBuilder(
      listenable: AuthService.instance,
      builder: (context, _) {
        final auth = AuthService.instance;
        final user = auth.user;
        final org = auth.selectedOrganization;
        final multi = auth.organizations.length > 1;
        final now = DateTime.now();
        final name = user?.firstName.isNotEmpty == true ? user!.firstName : (user?.fullName ?? 'Welcome');
        final top1 = Row(
          children: [
            // The menu button itself is drawn by the page (always on top), so it
            // stays put while this header scrolls away. This only keeps the room.
            if (PageScaffold.menuHandler != null) const SizedBox(width: 50),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hi, $name \u{1F44B}',
                    style: context.tt.headlineSmall!.copyWith(color: onHeader, fontSize: 21),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Good to see you back!',
                    style: context.tt.bodyMedium!.copyWith(color: onHeader.withValues(alpha: 0.85)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            AppIconButton(
              icon: Icons.search_rounded,
              size: 42,
              tooltip: 'Search',
              onTap: () => pushPage(context, const MenuSearchPage()),
            ),
            const SizedBox(width: 8),
            const NotificationBell(),
            const SizedBox(width: 8),
            Pressable(
              onTap: () => pushPage(context, const ProfilePage()),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                child: AppAvatar(name: user?.fullName ?? '', imageUrl: user?.photoUrl, size: 42),
              ),
            ),
          ],
        );
        Widget pill({required IconData icon, required String text, bool chevron = false, VoidCallback? onTap}) {
          return Pressable(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: onHeader),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      text,
                      style: context.tt.titleSmall!.copyWith(color: onHeader),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (chevron) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.chevron_right_rounded, size: 18, color: onHeader),
                  ],
                ],
              ),
            ),
          );
        }

        // Same wavy bottom edge as the login screen.
        return ClipPath(
            clipper: _HeaderWaveClipper(),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(16, top + 10, 16, 68),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [p.accent, p.secondary, p.primary],
                ),
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      top1,
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          pill(icon: Icons.calendar_month_rounded, text: '${Fmt.weekdayShort(now)}, ${Fmt.date(now)}'),
                          if (org != null)
                            pill(
                              icon: Icons.apartment_rounded,
                              text: multi ? '${org.name} · Switch' : org.name,
                              chevron: true,
                              onTap: () => showOrganizationDetails(context),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ));
      },
    );
  }
}

/// Soft wave along the bottom edge of the dashboard header.
class _HeaderWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..lineTo(0, h - 26)
      ..cubicTo(w * 0.22, h + 2, w * 0.45, h - 40, w * 0.68, h - 14)
      ..cubicTo(w * 0.82, h - 0, w * 0.93, h - 20, w, h - 34)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

// =============================================================================
// Punch card with a live "worked today" timer
// =============================================================================

class _PunchCard extends StatefulWidget {
  const _PunchCard({required this.today});
  final DashToday today;

  @override
  State<_PunchCard> createState() => _PunchCardState();
}

class _PunchCardState extends State<_PunchCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _PunchCard old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.today.isOpen) {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// "HH:MM" -> today's DateTime (yesterday when that would be in the future,
  /// e.g. a night shift punched in before midnight).
  DateTime? _at(String? hm, DateTime now) {
    if (hm == null || hm.length < 4) return null;
    final parts = hm.split(':');
    final h = int.tryParse(parts[0]);
    final m = parts.length > 1 ? int.tryParse(parts[1]) : null;
    if (h == null || m == null) return null;
    var t = DateTime(now.year, now.month, now.day, h, m);
    if (t.isAfter(now.add(const Duration(minutes: 1)))) t = t.subtract(const Duration(days: 1));
    return t;
  }

  int? _shiftMinutes(DashShift? s) {
    if (s == null) return null;
    int? mins(String v) {
      final x = v.split(':');
      if (x.length < 2) return null;
      final h = int.tryParse(x[0]), m = int.tryParse(x[1]);
      return h == null || m == null ? null : h * 60 + m;
    }

    final a = mins(s.start), b = mins(s.end);
    if (a == null || b == null) return null;
    return b > a ? b - a : b + 1440 - a;
  }

  String _hms(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
    return '${Fmt.two(h)}:${Fmt.two(m)}:${Fmt.two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = widget.today;
    final now = DateTime.now();
    final shift = t.shift;
    final shiftName = shift == null ? 'No shift assigned' : (shift.name.isEmpty ? 'Shift' : shift.name);
    final shiftTime = shift == null ? '' : '${Fmt.clock(shift.start)} – ${Fmt.clock(shift.end)}';

    // Left: ring + what is inside it. Right: details.
    double progress = 0;
    Color ring = p.primary;
    Widget center;
    String? hint;
    String button = 'Open attendance';

    if (t.isOpen) {
      final start = _at(t.checkIn, now) ?? now;
      final elapsed = now.difference(start).isNegative ? Duration.zero : now.difference(start);
      final total = _shiftMinutes(shift);
      if (total != null && total > 0) {
        progress = elapsed.inMinutes / total;
        final rem = total - elapsed.inMinutes;
        hint = rem > 0 ? '${Fmt.minutes(rem)} left in shift' : 'Shift done · ${Fmt.minutes(-rem)} extra';
        if (rem <= 0) ring = p.success;
      }
      center = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_hms(elapsed),
              style: context.tt.titleMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()], fontWeight: FontWeight.w800)),
          Text('worked', style: context.tt.labelSmall),
        ],
      );
      button = 'Check out';
    } else if (t.punchedIn) {
      progress = 1;
      ring = p.success;
      center = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(Fmt.minutes((t.workedHours * 60).round()), style: context.tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          Text('worked', style: context.tt.labelSmall),
        ],
      );
      hint = 'Day complete';
    } else if (t.isDayOff) {
      final holiday = (t.dayType ?? '').toUpperCase().contains('HOLIDAY');
      ring = p.accent;
      center = Icon(holiday ? Icons.celebration_rounded : Icons.weekend_rounded, size: 32, color: p.accent);
      hint = holiday ? 'Public holiday' : 'Weekly off';
    } else {
      ring = p.orange;
      center = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.fingerprint_rounded, size: 30, color: p.orange),
          Text('Not in', style: context.tt.labelSmall),
        ],
      );
      hint = shift == null ? null : 'Shift starts ${Fmt.clock(shift.start)}';
      button = 'Check in now';
    }

    final notPunched = t.status == 'NOT_PUNCHED';
    return GlassCard(
      radius: AppRadius.xl,
      padding: const EdgeInsets.all(14),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [p.primary.withValues(alpha: 0.26), p.secondary.withValues(alpha: 0.10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.today_rounded, size: 16, color: p.textMuted),
              const SizedBox(width: 6),
              Expanded(child: Text('Today · ${Fmt.weekdayShort(now)}, ${Fmt.dayMonth(now)}', style: context.tt.labelMedium)),
              StatusChip(status: notPunched ? 'PENDING' : t.status, label: notPunched ? 'Not punched' : null, dense: true),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 108,
                height: 108,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => CustomPaint(painter: _RingPainter(v, ring, p.glassBorder)),
                      ),
                    ),
                    center,
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(shiftName, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (shiftTime.isNotEmpty) Text(shiftTime, style: context.tt.bodySmall),
                    const SizedBox(height: 10),
                    _punchRow(Icons.login_rounded, 'In', t.checkIn, p.success),
                    const SizedBox(height: 6),
                    _punchRow(Icons.logout_rounded, 'Out', t.checkOut, p.orange),
                    if (hint != null) ...[
                      const SizedBox(height: 8),
                      Text(hint, style: context.tt.labelSmall?.copyWith(color: ring), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                    if (t.remote || t.lateMinutes > 0) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (t.remote) const StatusChip(status: 'REMOTE', label: 'Remote', kind: StatusKind.info, dense: true),
                          if (t.lateMinutes > 0)
                            StatusChip(status: 'LATE', label: 'Late ${Fmt.minutes(t.lateMinutes)}', kind: StatusKind.warning, dense: true),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GradientButton(
            label: button,
            icon: Icons.fingerprint_rounded,
            height: 44,
            onPressed: () => ShellController.instance.goTo(NavTab.attendance),
          ),
        ],
      ),
    );
  }

  Widget _punchRow(IconData icon, String label, String? hm, Color color) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 14, color: color),
        ),
        const SizedBox(width: 8),
        Text(label, style: context.tt.bodySmall),
        const Spacer(),
        Text(hm == null ? '—' : Fmt.clock(hm), style: context.tt.titleSmall),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color, this.track);
  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    canvas.drawArc(
      arc,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (value <= 0) return;
    canvas.drawArc(
      arc,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: math.pi * 2,
          colors: [color.withValues(alpha: 0.55), color],
          transform: const GradientRotation(-math.pi / 2),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value || old.color != color || old.track != track;
}

// =============================================================================
// Celebrations: glowing FAB + pop-up
// =============================================================================

class _CelebrationFab extends StatefulWidget {
  const _CelebrationFab({required this.count, required this.minimized, required this.onTap});
  final int count;
  final bool minimized;
  final VoidCallback onTap;

  @override
  State<_CelebrationFab> createState() => _CelebrationFabState();
}

class _CelebrationFabState extends State<_CelebrationFab> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final small = widget.minimized;
    final size = small ? 40.0 : 58.0;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
        final colors = [
          const Color(0xFFFF5FA2),
          const Color(0xFFFFC857),
          p.accent,
          p.secondary,
          const Color(0xFFFF5FA2),
        ];
        return Pressable(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutBack,
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(colors: colors, transform: GradientRotation(t * 2 * math.pi)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF5FA2).withValues(alpha: small ? 0.18 : 0.35 + 0.3 * pulse),
                  blurRadius: small ? 8 : 14 + 14 * pulse,
                  spreadRadius: small ? 0 : 1 + 3 * pulse,
                ),
                BoxShadow(
                  color: const Color(0xFFFFC857).withValues(alpha: small ? 0.1 : 0.2 + 0.2 * (1 - pulse)),
                  blurRadius: small ? 6 : 22,
                  spreadRadius: small ? 0 : 1,
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, color: p.sheet),
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    Icon(Icons.celebration_rounded, size: small ? 18 : 28, color: const Color(0xFFFFC857)),
                    if (!small)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: const Color(0xFFFF5FA2), borderRadius: BorderRadius.circular(10)),
                          child: Text('${widget.count}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CelebrationSheet extends StatelessWidget {
  const _CelebrationSheet({required this.data});
  final DashCelebrations data;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget person(DashPerson e, {required bool anniversary}) {
      final line = [e.designation, e.department].where((x) => x.isNotEmpty).join(' · ');
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            AppAvatar(name: e.name, imageUrl: e.photoUrl, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.name, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (line.isNotEmpty) Text(line, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            if (anniversary)
              StatusChip(status: 'YEARS', label: e.years == 1 ? '1 year' : '${e.years} years', kind: StatusKind.info, dense: true)
            else
              Icon(Icons.cake_rounded, color: const Color(0xFFFF5FA2), size: 22),
          ],
        ),
      );
    }

    Widget group(String title, IconData icon, Color color, List<DashPerson> list, bool anniversary) {
      if (list.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 8),
                Text(title, style: context.tt.titleMedium),
              ],
            ),
          ),
          for (final e in list) person(e, anniversary: anniversary),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  group('Birthdays', Icons.cake_rounded, const Color(0xFFFF5FA2), data.birthdays, false),
                  group('Work anniversaries', Icons.workspace_premium_rounded, const Color(0xFFFFC857), data.anniversaries, true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Small building blocks
// =============================================================================

class _AnimatedCount extends StatelessWidget {
  const _AnimatedCount({required this.value, this.style, this.suffix});
  final double value;
  final TextStyle? style;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) {
        final whole = value % 1 == 0;
        final text = whole ? v.round().toString() : v.toStringAsFixed(1);
        return Text('$text${suffix ?? ''}', style: style);
      },
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({required this.icon, required this.label, required this.value, required this.color, this.suffix, this.onTap});
  final IconData icon;
  final String label;
  final double value;
  final String? suffix;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // No fixed height: the tile sizes itself to its content, so larger system
    // fonts can never overflow it.
    return GlassCard(
      onTap: onTap,
      radius: AppRadius.md,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 21, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: _AnimatedCount(value: value, suffix: suffix, style: context.tt.titleLarge),
                ),
                Text(label, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: context.tt.titleLarge?.copyWith(color: color)),
          const SizedBox(height: 2),
          Text(label, style: context.tt.labelSmall, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _OverviewTile extends StatelessWidget {
  const _OverviewTile({required this.icon, required this.label, required this.value, required this.caption, required this.color});
  final IconData icon;
  final String label;
  final String value;
  final String caption;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 92,
      child: GlassCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Expanded(child: Text(label, style: context.tt.labelMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: context.tt.titleLarge)),
            Text(caption, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class _Part {
  const _Part(this.label, this.value, this.color);
  final String label;
  final int value;
  final Color color;
}

/// One horizontal bar split by share; replaces a donut/bar chart.
class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.parts});
  final List<_Part> parts;

  @override
  Widget build(BuildContext context) {
    final shown = parts.where((e) => e.value > 0).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 10,
        child: shown.isEmpty
            ? ColoredBox(color: context.pal.glassBorder)
            : Row(
          children: [
            for (final s in shown) Expanded(flex: s.value, child: ColoredBox(color: s.color)),
          ],
        ),
      ),
    );
  }
}

class _Line {
  const _Line(this.name, this.data, this.color);
  final String name;
  final List<double> data;
  final Color color;
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.lines, this.grid);
  final List<_Line> lines;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    var maxV = 1.0;
    var n = 0;
    for (final l in lines) {
      n = math.max(n, l.data.length);
      for (final v in l.data) {
        if (v > maxV) maxV = v;
      }
    }
    if (n < 2) return;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    for (final l in lines) {
      final path = Path();
      for (var i = 0; i < l.data.length; i++) {
        final x = size.width * i / (n - 1);
        final y = size.height - (l.data[i] / maxV) * (size.height - 4) - 2;
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      if (l == lines.first) {
        final area = Path.from(path)
          ..lineTo(size.width * (l.data.length - 1) / (n - 1), size.height)
          ..lineTo(0, size.height)
          ..close();
        canvas.drawPath(area, Paint()..color = l.color.withValues(alpha: 0.12));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = l.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) => old.lines != lines || old.grid != grid;
}


// =============================================================================
// Quick actions and "Needs your attention"
// =============================================================================

/// Shortcuts to the requests people raise most. Plain navigation, no API call.
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final items = <(IconData, String, Color, VoidCallback)>[
      (Icons.beach_access_rounded, 'Apply leave', p.accent, () => ShellController.instance.goTo(NavTab.leave)),
      (Icons.exit_to_app_rounded, 'Gate pass', p.orange, () => pushPage(context, const GatePassPage())),
      (Icons.request_quote_rounded, 'Claim', p.success, () => pushPage(context, const ReimbursementsPage())),
      (Icons.support_agent_rounded, 'Ticket', p.info, () => pushPage(context, const HelpdeskPage())),
    ];
    return Row(
      children: [
        for (final it in items)
          Expanded(
            child: Pressable(
              onTap: it.$4,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [it.$3.withValues(alpha: 0.28), it.$3.withValues(alpha: 0.10)],
                      ),
                    ),
                    child: Icon(it.$1, color: it.$3, size: 24),
                  ),
                  const SizedBox(height: 7),
                  Text(it.$2, style: context.tt.labelMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// What needs the person's attention, read from the dashboard response only
/// (plus the manager's pending-approvals count the app already keeps).
class _AttentionCard extends StatelessWidget {
  const _AttentionCard({required this.data});
  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListenableBuilder(
      listenable: TeamService.instance,
      builder: (context, _) {
        final d = data;
        final rows = <(IconData, Color, String, String?, VoidCallback)>[];

        final team = TeamService.instance;
        if (team.isManager && team.pending > 0) {
          rows.add((
          Icons.approval_rounded,
          p.warning,
          '${team.pending} request${team.pending == 1 ? '' : 's'} waiting for you',
          'Open team approvals',
              () => pushPage(context, const TeamApprovalsPage()),
          ));
        }

        if (d.has('my_recent_leaves')) {
          final waiting = d.recentLeaves.where((l) => l.status.toUpperCase() == 'PENDING').length;
          if (waiting > 0) {
            rows.add((
            Icons.hourglass_top_rounded,
            p.info,
            waiting == 1 ? 'Leave request pending approval' : '$waiting leave requests pending approval',
            null,
                () => ShellController.instance.goTo(NavTab.leave),
            ));
          }
        }

        if (d.has('announcements') && d.announcements.isNotEmpty) {
          final list = d.announcements;
          int rank(DashAnnouncement a) => a.priority == 'URGENT' ? 2 : (a.priority == 'HIGH' ? 1 : 0);
          final top = ([...list]..sort((a, b) {
            final r = rank(b) - rank(a);
            return r != 0 ? r : (b.isPinned ? 1 : 0) - (a.isPinned ? 1 : 0);
          }))
              .first;
          rows.add((
          Icons.campaign_rounded,
          rank(top) > 0 ? p.danger : p.primary,
          list.length == 1 ? '1 announcement' : '${list.length} announcements',
          top.title,
              () => pushPage(context, const AnnouncementsPage()),
          ));
        }

        if (rows.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: GlassCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Needs your attention', style: context.tt.titleSmall),
                const SizedBox(height: 4),
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: p.glassBorder),
                  Pressable(
                    scale: 0.99,
                    onTap: rows[i].$5,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(color: rows[i].$2.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
                            child: Icon(rows[i].$1, color: rows[i].$2, size: 19),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(rows[i].$3, style: context.tt.titleSmall?.copyWith(fontSize: 13.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                                if (rows[i].$4 != null)
                                  Text(rows[i].$4!, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: p.textMuted),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
