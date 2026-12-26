import 'package:my_office_hrms/widgets/fit_text.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/material.dart';

import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../models/dashboard_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/auth_service.dart';
import '../../services/dashboard_service.dart';
import '../../services/team_service.dart';
import '../../widgets/common_widgets.dart';
import '../announcements/announcements_page.dart';
import '../assets/my_assets_page.dart';
import '../gate_pass/gate_pass_page.dart';
import '../helpdesk/helpdesk_page.dart';
import '../holidays/holiday_calendar_page.dart';
import '../inbox/notifications_page.dart';
import '../projects/projects_page.dart';
import '../reimbursements/reimbursements_page.dart';
import '../search/search_page.dart';
import '../settings/settings_page.dart' show showOrganizationDetails;
import '../../widgets/app_drawer.dart' show OrgLogo;
import 'attention_cards.dart';
import '../gate/gate_pages.dart';
import 'home_sheets.dart';
import '../team/team_overview_page.dart';
import '../../core/plan_access.dart';

/// Home tab. ONE call (`reports/dashboard/`) fills everything; the server
/// decides which widgets the signed-in user may see, so only the widgets in
/// `available_widgets` are drawn. Order:
/// my_today, my_month, team_today + pending_approvals (managers), quick
/// actions, my_work, my_leave_balance / my_recent_leaves,
/// upcoming_holidays / celebrations, announcements.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  DashboardData? _data;
  String? _error;
  bool _loading = true;
  int _epoch = 0;
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<double> _offset = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _load();
    DataRefresh.instance.addListener(_onDataChanged);
    _scroll.addListener(
        () => _offset.value = _scroll.hasClients ? _scroll.offset : 0);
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
    } else {
      setState(() {
        _loading = false;
        if (_data == null) _error = res.message;
      });
      if (_data != null) showAppSnack(context, res.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final brand = ThemeManager.instance.headerStyle == HeaderStyle.brand;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: d != null && d.celebrations.count > 0
          ? _CelebrationFab(data: d.celebrations)
          : null,
      body: Stack(
        children: [
          LogoRefresh(
            top: top + 56,
            onRefresh: () => _load(silent: true),
            child: CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics()),
              slivers: [
                // Header and body share one Column so the body paints after
                // (on top of) the header: in a scroll view, earlier slivers
                // paint over later ones, which hid the card's top edge.
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HomeHeader(today: d?.today, brand: brand),
                      // Brand: the first card floats up into the gradient (the
                      // colour runs behind its top 30px). Transparent: a small,
                      // even gap under the shift chip.
                      Transform.translate(
                        offset: Offset(0, brand ? -44 : 0),
                        child: Padding(
                          padding: EdgeInsets.only(top: brand ? 14 : 10),
                          child: _body(context, d),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Frosted bar that slides in once the header scrolls away.
          ValueListenableBuilder<double>(
            valueListenable: _offset,
            builder: (context, off, _) {
              final t = ((off - 70) / 50).clamp(0.0, 1.0);
              if (t == 0) return const SizedBox.shrink();
              return Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Opacity(
                    opacity: t, child: _FrostedBar(title: tr('Home'))),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, DashboardData? d) {
    if (_loading && d == null) return const _HomeSkeleton();
    if (d == null) {
      return SizedBox(
          height: 420,
          child: ErrorView(
              message: _error ?? tr('Something went wrong'), onRetry: _load));
    }
    final team = TeamService.instance;
    final sections = <Widget>[
      if (TempPasswordBanner.shouldShow) const TempPasswordBanner(),
      if (LegalBanner.shouldShow) const LegalBanner(),
      if (d.today != null && PlanAccess.on('attendance'))
        _PunchCard(today: d.today!),
      const NeedsAttention(),
      if ((d.month != null && PlanAccess.on('attendance')) ||
          (d.balances.isNotEmpty && PlanAccess.on('leave')) ||
          (d.work != null && PlanAccess.on('projects')))
        _MonthRings(data: d),
      if (team.isManager && (d.team != null || d.approvals != null))
        _TeamStrip(team: d.team, approvals: d.approvals),
      if (_QuickActions.any) const _QuickActions(),
      if (d.work != null && _MyWork.any) _MyWork(work: d.work!),
      if ((d.balances.isNotEmpty || d.recentLeaves.isNotEmpty) &&
          PlanAccess.on('leave'))
        _LeaveSection(balances: d.balances, recent: d.recentLeaves),
      if (d.holidays.isNotEmpty) _UpcomingSection(holidays: d.holidays),
      if (d.announcements.isNotEmpty)
        _AnnouncementsSection(items: d.announcements),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sections.length; i++)
            FadeSlideIn(
              delay: Duration(milliseconds: 60 * math.min(i, 6)),
              // These two pad themselves: they draw nothing when not needed.
              child: sections[i] is NeedsAttention ||
                      sections[i] is TempPasswordBanner ||
                      sections[i] is LegalBanner
                  ? sections[i]
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: sections[i]),
            ),
        ],
      ),
    );
  }
}

// =============================================================================
// Header
// =============================================================================

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.today, required this.brand});
  final DashToday? today;
  final bool brand;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final top = MediaQuery.paddingOf(context).top;
    final user = AuthService.instance.user;
    final first = (user?.fullName ?? '').trim().split(' ').first;
    final fg = brand ? Colors.white : p.textPrimary;
    final shift = today?.shift;
    return HeaderScope(
      onBrand: brand,
      child: Container(
        decoration: BoxDecoration(gradient: brand ? p.header : null),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          children: [
            HeaderRibbon(
                color: brand
                    ? Colors.white.withValues(alpha: 0.14)
                    : p.primary.withValues(alpha: 0.08),
                top: top - 10,
                width: 280),
            Padding(
              // Gap from the shift chip to the first card: 20px on brand
              // (50 - 44 + 14), 14px on transparent (4 + 10).
              padding: EdgeInsets.fromLTRB(16, top + 8, 16, brand ? 50 : 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      HeaderIconButton(
                        onBrand: brand,
                        tooltip: tr('Menu'),
                        onTap: PageScaffold.menuHandler,
                        child: const BurgerIcon(color: Colors.white),
                      ),
                      const Spacer(),
                      HeaderIconButton(
                        onBrand: brand,
                        icon: Icons.search_rounded,
                        tooltip: tr('Search'),
                        onTap: () => pushPage(context, const MenuSearchPage()),
                      ),
                      const SizedBox(width: 8),
                      NotificationBell(onBrand: brand),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const _OrgLine(),
                  const SizedBox(height: 6),
                  Text(
                    first.isEmpty
                        ? tr(Fmt.greeting())
                        : '${tr(Fmt.greeting())}, $first',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.headlineSmall!
                        .copyWith(color: fg, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: brand
                          ? Colors.white.withValues(alpha: 0.16)
                          : p.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: brand
                              ? Colors.white.withValues(alpha: 0.24)
                              : p.primary.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.schedule_rounded,
                            size: 14, color: brand ? Colors.white : p.primary),
                        const SizedBox(width: 6),
                        Flexible(
                          child: FitText(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            shift == null
                                ? (today?.isDayOff ?? false
                                    ? tr('Day off')
                                    : tr('No shift assigned'))
                                : '${shift.name.isEmpty ? tr('Shift') : shift.name} · ${Fmt.clock(shift.start)} – ${Fmt.clock(shift.end)}',
                            style: context.tt.labelMedium!.copyWith(
                                color: brand ? Colors.white : p.primary,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Organization logo and name above the greeting. Tapping opens the
/// organization details; the arrow only shows for multi-organization users.
class _OrgLine extends StatelessWidget {
  const _OrgLine();

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final brand = HeaderScope.maybeOf(context)?.onBrand ?? false;
    return ListenableBuilder(
      listenable: AuthService.instance,
      builder: (context, _) {
        final auth = AuthService.instance;
        final org = auth.selectedOrganization;
        if (org == null) return const SizedBox.shrink();
        final multi = auth.organizations.length > 1;
        final color = brand ? Colors.white : p.textSecondary;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => showOrganizationDetails(context),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                      color: brand
                          ? Colors.white.withValues(alpha: 0.5)
                          : p.hairline),
                ),
                child: OrgLogo(name: org.name, url: org.logoUrl, size: 22),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  org.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.labelLarge!
                      .copyWith(color: color, fontWeight: FontWeight.w700),
                ),
              ),
              if (multi)
                Icon(Icons.expand_more_rounded, size: 18, color: color),
            ],
          ),
        );
      },
    );
  }
}

/// Compact frosted header shown after scrolling.
class _FrostedBar extends StatelessWidget {
  const _FrostedBar({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final top = MediaQuery.paddingOf(context).top;
    return HeaderScope(
      onBrand: false,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            padding: EdgeInsets.fromLTRB(16, top + 6, 16, 8),
            decoration: BoxDecoration(
              color: p.surface.withValues(alpha: 0.82),
              border: Border(bottom: BorderSide(color: p.hairline)),
            ),
            child: Row(
              children: [
                HeaderIconButton(
                    onBrand: false,
                    tooltip: tr('Menu'),
                    onTap: PageScaffold.menuHandler,
                    child: const BurgerIcon(color: Colors.white)),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(tr(title),
                        style: context.tt.titleMedium!
                            .copyWith(fontWeight: FontWeight.w800))),
                HeaderIconButton(
                    onBrand: false,
                    icon: Icons.search_rounded,
                    tooltip: tr('Search'),
                    onTap: () => pushPage(context, const MenuSearchPage())),
                const SizedBox(width: 8),
                const NotificationBell(onBrand: false),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        children: [
          SkeletonBox(height: 210, radius: AppRadius.lg),
          SizedBox(height: 14),
          SkeletonBox(height: 120, radius: AppRadius.lg),
          SizedBox(height: 14),
          SkeletonBox(height: 96, radius: AppRadius.lg),
          SizedBox(height: 14),
          SkeletonBox(height: 160, radius: AppRadius.lg),
        ],
      ),
    );
  }
}

// =============================================================================
// my_today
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
    if (t.isAfter(now.add(const Duration(minutes: 1))))
      t = t.subtract(const Duration(days: 1));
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
    final shiftName = shift == null
        ? tr('No shift assigned')
        : (shift.name.isEmpty ? 'Shift' : shift.name);
    final shiftTime = shift == null
        ? ''
        : '${Fmt.clock(shift.start)} – ${Fmt.clock(shift.end)}';

    // Left: ring + what is inside it. Right: details.
    double progress = 0;
    Color ring = p.primary;
    Widget center;
    String? hint;
    String button = tr('Open attendance');

    if (t.isOpen) {
      final start = _at(t.checkIn, now) ?? now;
      final elapsed = now.difference(start).isNegative
          ? Duration.zero
          : now.difference(start);
      final total = _shiftMinutes(shift);
      if (total != null && total > 0) {
        progress = elapsed.inMinutes / total;
        final rem = total - elapsed.inMinutes;
        hint = rem > 0
            ? '${Fmt.minutes(rem)} left in shift'
            : 'Shift done · ${Fmt.minutes(-rem)} extra';
        if (rem <= 0) ring = p.success;
      }
      center = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_hms(elapsed),
              style: context.tt.titleMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontWeight: FontWeight.w800)),
          Text(tr('worked'), style: context.tt.labelSmall),
        ],
      );
      button = tr('Check out');
    } else if (t.punchedIn) {
      progress = 1;
      ring = p.success;
      center = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(Fmt.minutes((t.workedHours * 60).round()),
              style: context.tt.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800)),
          Text(tr('worked'), style: context.tt.labelSmall),
        ],
      );
      hint = tr('Day complete');
    } else if (t.isDayOff) {
      final holiday = (t.dayType ?? '').toUpperCase().contains('HOLIDAY');
      ring = p.accent;
      center = Icon(holiday ? Icons.celebration_rounded : Icons.weekend_rounded,
          size: 32, color: p.accent);
      hint = holiday ? tr('Public holiday') : tr('Weekly off');
    } else if (!AttendanceMode.canPunch) {
      // Batch 59, manual mode: HR marks the day; nothing to punch.
      ring = p.info;
      center = Icon(Icons.event_note_rounded, size: 30, color: p.info);
      hint = tr('HR marks attendance at your company');
    } else {
      ring = p.orange;
      center = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ScanFaceIcon(size: 30, color: p.orange),
          Text(tr('Not in'), style: context.tt.labelSmall),
        ],
      );
      hint = shift == null ? null : 'Shift starts ${Fmt.clock(shift.start)}';
      button = tr('Check in now');
    }
    if (!AttendanceMode.canPunch) button = tr('Open attendance');

    final notPunched = t.status == 'NOT_PUNCHED';
    return GlassCard(
      radius: AppRadius.lg,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.today_rounded, size: 16, color: p.textMuted),
              const SizedBox(width: 6),
              Expanded(
                  child: Text(
                      '${tr('Today')} · ${Fmt.weekdayShort(now)}, ${Fmt.dayMonth(now)}',
                      style: context.tt.labelMedium)),
              StatusChip(
                  status: notPunched ? 'PENDING' : t.status,
                  label: notPunched
                      ? (AttendanceMode.canPunch
                          ? tr('Not punched')
                          : tr('Not marked yet'))
                      : null,
                  dense: true),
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
                        builder: (context, v, _) => CustomPaint(
                            painter: _RingPainter(v, ring, p.glassBorder)),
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
                    Text(shiftName,
                        style: context.tt.titleSmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    if (shiftTime.isNotEmpty)
                      Text(shiftTime, style: context.tt.bodySmall),
                    const SizedBox(height: 10),
                    _punchRow(
                        Icons.login_rounded, tr('In'), t.checkIn, p.success),
                    const SizedBox(height: 6),
                    _punchRow(
                        Icons.logout_rounded, tr('Out'), t.checkOut, p.orange),
                    if (hint != null) ...[
                      const SizedBox(height: 8),
                      Text(hint,
                          style: context.tt.labelSmall?.copyWith(color: ring),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                    ],
                    if (t.remote || t.lateMinutes > 0 || t.overtimeMinutes > 0) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (t.remote)
                            StatusChip(
                                status: 'REMOTE',
                                label: tr('Remote'),
                                kind: StatusKind.info,
                                dense: true),
                          if (t.lateMinutes > 0)
                            StatusChip(
                                status: 'LATE',
                                label: tr('Late {0}', [Fmt.minutes(t.lateMinutes)]),
                                kind: StatusKind.warning,
                                dense: true),
                          if (t.overtimeMinutes > 0)
                            StatusChip(
                                key: const ValueKey('today-overtime'),
                                status: 'OVERTIME',
                                label: tr('Overtime {0}', [Fmt.minutes(t.overtimeMinutes)]),
                                kind: StatusKind.success,
                                dense: true),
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
            leading: AttendanceMode.canPunch
                ? (c) => ScanFaceIcon(size: 20, color: c)
                : null,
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
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8)),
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
  bool shouldRepaint(covariant _RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

// =============================================================================
// my_month rings
// =============================================================================

class _MonthRings extends StatelessWidget {
  const _MonthRings({required this.data});
  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final m = data.month;
    final counted =
        m == null ? 0 : m.present + m.absent + m.onLeave + m.halfDays;
    final attendance = m == null || counted == 0
        ? 0.0
        : (m.present + m.halfDays * 0.5) / counted;
    final allocated = data.balances.fold<double>(0, (a, b) => a + b.allocated);
    final available = data.balances.fold<double>(0, (a, b) => a + b.available);
    final tasks = data.work?.tasksDue ?? const <DashTask>[];
    final overdue = tasks.where((t) => t.overdue).length;

    Widget ring(String label, double value, Color color, Widget center,
            VoidCallback onTap) =>
        SizedBox(
          width: 88,
          child: PressScale(
            onTap: onTap,
            child: Column(
              children: [
                ProgressRing(
                    value: value.clamp(0.0, 1.0),
                    size: 72,
                    stroke: 7,
                    color: color,
                    center: center),
                const SizedBox(height: 8),
                Text(tr(label),
                    style: context.tt.labelMedium, textAlign: TextAlign.center),
              ],
            ),
          ),
        );

    final big = context.tt.titleSmall!.copyWith(
        fontWeight: FontWeight.w800,
        fontFeatures: const [FontFeature.tabularFigures()]);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: SplitRow(
              left: Text(tr('This month'), style: context.tt.titleSmall),
              right: Text(tr('Tap for details'),
                  style: context.tt.labelSmall!.copyWith(color: p.textMuted)),
            ),
          ),
          LayoutBuilder(builder: (context, box) {
            final rings = <Widget>[
              if (m != null && PlanAccess.on('attendance'))
                ring(
                    'Attendance',
                    attendance,
                    p.success,
                    Text('${(attendance * 100).round()}%', style: big),
                    () => showAttendanceMonthSheet(context, m)),
              if (data.balances.isNotEmpty && PlanAccess.on('leave'))
                ring(
                    'Leave left',
                    allocated <= 0 ? 0 : available / allocated,
                    p.primary,
                    Text(Fmt.days(available).split(' ').first, style: big),
                    () => showLeaveBalanceSheet(
                        context, data.balances, data.recentLeaves)),
              if (data.work != null && PlanAccess.on('projects'))
                ring(
                    'Tasks due',
                    tasks.isEmpty ? 1 : 1 - overdue / tasks.length,
                    overdue > 0 ? p.danger : p.violet,
                    Text('${tasks.length}', style: big),
                    () => showTasksSheet(context, tasks)),
              if (m != null && m.lateDays > 0 && PlanAccess.on('attendance'))
                ring(
                    'Late days',
                    counted == 0 ? 0 : m.lateDays / counted,
                    p.warning,
                    Text('${m.lateDays}', style: big),
                    () => showAttendanceMonthSheet(context, m)),
              if (m != null &&
                  m.overtimeHours > 0 &&
                  PlanAccess.on('attendance'))
                ring(
                    'Overtime',
                    1,
                    p.info,
                    Text(
                        m.overtimeHours
                            .toStringAsFixed(m.overtimeHours % 1 == 0 ? 0 : 1),
                        style: big),
                    () => showAttendanceMonthSheet(context, m)),
            ];
            // Spread evenly when they fit; scroll sideways when there are more.
            if (rings.length * 88 <= box.maxWidth) {
              return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: rings);
            }
            return SingleChildScrollView(
                scrollDirection: Axis.horizontal, child: Row(children: rings));
          }),
        ],
      ),
    );
  }
}

// =============================================================================
// team_today + pending_approvals (reporting managers)
// =============================================================================

class _TeamStrip extends StatelessWidget {
  const _TeamStrip({this.team, this.approvals});
  final DashCounts? team;
  final DashApprovals? approvals;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = team;
    final pending = TeamService.instance.pending > 0
        ? TeamService.instance.pending
        : (approvals?.total ?? 0);
    Widget stat(String label, int v, Color c) => Expanded(
          child: Column(
            children: [
              Text('$v',
                  style: context.tt.titleMedium!
                      .copyWith(color: c, fontWeight: FontWeight.w800)),
              FitText(tr(label),
                  style: context.tt.labelSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        );
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(
                  icon: Icons.groups_2_rounded, color: p.primary, size: 34),
              const SizedBox(width: 10),
              Expanded(
                  child:
                      Text(tr('My team today'), style: context.tt.titleSmall)),
              TextButton(
                  onPressed: () => pushPage(context, const MyTeamPage()),
                  child: Text(tr('View team'))),
            ],
          ),
          if (t != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                stat('Present', t.present, p.success),
                stat('Late', t.late, p.warning),
                stat('On leave', t.onLeave, p.info),
                stat('Not in', t.notPunched + t.absent, p.danger),
              ],
            ),
          ],
          if (pending > 0) ...[
            const SizedBox(height: 12),
            PressScale(
              onTap: ShellController.instance.openApprovals,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.accent.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.pending_actions_rounded,
                        color: p.accent, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('$pending ${tr('requests waiting for you')}',
                          style: context.tt.bodyMedium!
                              .copyWith(fontWeight: FontWeight.w700)),
                    ),
                    Text(tr('Review'),
                        style: context.tt.labelLarge!.copyWith(
                            color: p.accent, fontWeight: FontWeight.w800)),
                    Icon(Icons.chevron_right_rounded, color: p.accent),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// Quick actions
// =============================================================================

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  static bool get any =>
      ['leave', 'expenses', 'gatepass', 'helpdesk'].any(PlanAccess.on);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget action(
            IconData icon, String label, Color color, VoidCallback onTap) =>
        Expanded(
          child: PressScale(
            onTap: onTap,
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.hairline),
                    boxShadow: p.cardShadows,
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(height: 8),
                Text(tr(label),
                    style: context.tt.labelMedium,
                    textAlign: TextAlign.center,
                    maxLines: 2),
              ],
            ),
          ),
        );
    // Only modules in the plan; the rest share the row evenly.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (PlanAccess.on('leave'))
          action(Icons.event_available_rounded, 'Apply leave', p.primary,
              ShellController.instance.applyLeave),
        if (PlanAccess.on('expenses'))
          action(Icons.receipt_long_rounded, 'Claim', p.success,
              () => pushPage(context, const ClaimFormPage())),
        if (PlanAccess.on('gatepass'))
          action(Icons.badge_outlined, 'Gate pass', p.accent,
              () => pushPage(context, const GatePassPage())),
        if (PlanAccess.on('helpdesk'))
          action(Icons.support_agent_rounded, 'Helpdesk', p.violet,
              () => pushPage(context, const TicketFormPage())),
      ],
    );
  }
}

// =============================================================================
// my_work
// =============================================================================

class _MyWork extends StatelessWidget {
  const _MyWork({required this.work});

  static bool get any => ['projects', 'helpdesk', 'assets'].any(PlanAccess.on);
  final DashWork work;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget tile(IconData icon, String label, int value, Color color,
            VoidCallback onTap) =>
        Expanded(
          child: GlassCard(
            onTap: onTap,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconTile(icon: icon, color: color, size: 32),
                const SizedBox(height: 10),
                CountUpText(
                    value: value.toDouble(),
                    format: (v) => '${v.round()}',
                    style: context.tt.titleLarge!
                        .copyWith(fontWeight: FontWeight.w800)),
                FitText(tr(label),
                    style: context.tt.labelSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        );
    final tasks = work.tasksDue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: tr('My work')),
        Row(
          children: [
            for (final t in [
              if (PlanAccess.on('projects'))
                tile(
                    Icons.task_alt_rounded,
                    'Tasks due',
                    work.tasksDue.length,
                    p.primary,
                    () => pushPage(context, const ProjectsPage(initialTab: 1))),
              if (PlanAccess.on('helpdesk'))
                tile(
                    Icons.support_agent_rounded,
                    'Open tickets',
                    work.openTickets,
                    p.violet,
                    () => pushPage(context, const HelpdeskPage())),
              if (PlanAccess.on('assets'))
                tile(Icons.devices_other_rounded, 'Assets', work.assetsHeld,
                    p.accent, () => pushPage(context, const MyAssetsPage())),
            ].indexed) ...[
              if (t.$1 > 0) const SizedBox(width: 10),
              t.$2,
            ],
          ],
        ),
        if (tasks.isNotEmpty && PlanAccess.on('projects')) ...[
          const SizedBox(height: 10),
          _Expandable(
            total: tasks.length,
            builder: (shown) => GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < shown; i++) ...[
                    if (i > 0) Divider(height: 1, color: p.hairline),
                    InkWell(
                      onTap: () => pushPage(
                          context, TaskDetailPage(taskId: tasks[i].id)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Container(
                                width: 4,
                                height: 32,
                                decoration: BoxDecoration(
                                    color:
                                        tasks[i].overdue ? p.danger : p.primary,
                                    borderRadius: BorderRadius.circular(4))),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(tasks[i].title,
                                      style: context.tt.bodyMedium!.copyWith(
                                          fontWeight: FontWeight.w600),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis),
                                  Text(tasks[i].project,
                                      style: context.tt.bodySmall,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                            Text(
                              tasks[i].overdue
                                  ? tr('Overdue')
                                  : Fmt.dayMonth(tasks[i].dueDate),
                              style: context.tt.labelMedium!.copyWith(
                                  color:
                                      tasks[i].overdue ? p.danger : p.textMuted,
                                  fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// =============================================================================
// my_leave_balance / my_recent_leaves
// =============================================================================

class _LeaveSection extends StatelessWidget {
  const _LeaveSection({required this.balances, required this.recent});
  final List<DashLeaveBalance> balances;
  final List<DashRecentLeave> recent;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final colors = [p.primary, p.success, p.accent, p.violet, p.info];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
            title: tr('Leave balance'),
            action: tr('Apply'),
            onAction: ShellController.instance.applyLeave),
        if (balances.isNotEmpty)
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: balances.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final b = balances[i];
                final c = colors[i % colors.length];
                return SizedBox(
                  width: 150,
                  child: GlassCard(
                    onTap: () => ShellController.instance.goTo(NavTab.leave),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        ProgressRing(
                          value: b.allocated <= 0
                              ? 0
                              : (b.available / b.allocated).clamp(0.0, 1.0),
                          size: 48,
                          stroke: 5,
                          color: c,
                          center: Text(Fmt.days(b.available).split(' ').first,
                              style: context.tt.labelLarge!
                                  .copyWith(fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 70),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(b.leaveType,
                                      style: context.tt.labelLarge,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis),
                                  Text('${tr('of')} ${Fmt.days(b.allocated)}',
                                      style: context.tt.labelSmall),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        if (recent.isNotEmpty) ...[
          const SizedBox(height: 10),
          _Expandable(
            total: recent.length,
            builder: (shown) => GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < shown; i++) ...[
                    if (i > 0) Divider(height: 1, color: p.hairline),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(recent[i].leaveType,
                                    style: context.tt.bodyMedium!
                                        .copyWith(fontWeight: FontWeight.w600)),
                                Text(
                                    '${Fmt.dayMonth(recent[i].from)} – ${Fmt.dayMonth(recent[i].to)} · ${Fmt.days(recent[i].days)}',
                                    style: context.tt.bodySmall),
                              ],
                            ),
                          ),
                          StatusChip(status: recent[i].status, dense: true),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// =============================================================================
// upcoming_holidays / celebrations
// =============================================================================

class _UpcomingSection extends StatelessWidget {
  const _UpcomingSection({required this.holidays});
  final List<DashHoliday> holidays;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
            title: tr('Upcoming'),
            action: tr('Calendar'),
            onAction: () => pushPage(context, const CalendarPage())),
        if (holidays.isNotEmpty)
          _Expandable(
            total: holidays.length,
            builder: (shown) => GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < shown; i++) ...[
                    if (i > 0) Divider(height: 1, color: p.hairline),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                                color: p.accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12)),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('${holidays[i].day?.day ?? ''}',
                                    style: context.tt.titleSmall!.copyWith(
                                        color: p.accent,
                                        fontWeight: FontWeight.w800,
                                        height: 1)),
                                Text(
                                    holidays[i].day == null
                                        ? ''
                                        : Fmt.monthShort(holidays[i].day!.month)
                                            .toUpperCase(),
                                    style: context.tt.labelSmall!.copyWith(
                                        color: p.accent,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(holidays[i].name,
                                    style: context.tt.bodyMedium!
                                        .copyWith(fontWeight: FontWeight.w600)),
                                Text(
                                    holidays[i].day == null
                                        ? ''
                                        : Fmt.weekdayShort(holidays[i].day!),
                                    style: context.tt.bodySmall),
                              ],
                            ),
                          ),
                          if (holidays[i].isOptional)
                            StatusChip(
                                status: 'OPTIONAL',
                                label: tr('Optional'),
                                kind: StatusKind.info,
                                dense: true),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _CelebrationSheet extends StatelessWidget {
  const _CelebrationSheet({required this.data});
  final DashCelebrations data;

  @override
  Widget build(BuildContext context) {
    Widget person(DashPerson e, {required bool anniversary}) {
      final line =
          [e.designation, e.department].where((x) => x.isNotEmpty).join(' · ');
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
                  Text(e.name,
                      style: context.tt.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  if (line.isNotEmpty)
                    Text(line,
                        style: context.tt.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            if (anniversary)
              StatusChip(
                  status: 'YEARS',
                  label: e.years == 1 ? '1 year' : '${e.years} years',
                  kind: StatusKind.info,
                  dense: true)
            else
              Icon(Icons.cake_rounded,
                  color: const Color(0xFFFF5FA2), size: 22),
          ],
        ),
      );
    }

    Widget group(String title, IconData icon, Color color,
        List<DashPerson> list, bool anniversary) {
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
                  group(tr('Birthdays'), Icons.cake_rounded,
                      const Color(0xFFFF5FA2), data.birthdays, false),
                  group(
                      tr('Work anniversaries'),
                      Icons.workspace_premium_rounded,
                      const Color(0xFFFFC857),
                      data.anniversaries,
                      true),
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
// announcements
// =============================================================================

class _AnnouncementsSection extends StatelessWidget {
  const _AnnouncementsSection({required this.items});
  final List<DashAnnouncement> items;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
            title: tr('Announcements'),
            action: tr('View all'),
            onAction: () => pushPage(context, const AnnouncementsPage())),
        _Expandable(
          total: items.length,
          builder: (shown) => Column(
            children: [
              for (final a in items.take(shown))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    onTap: () =>
                        pushPage(context, AnnouncementsPage(focusId: a.id)),
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        IconTile(
                          icon: a.isPinned
                              ? Icons.push_pin_rounded
                              : Icons.campaign_rounded,
                          color: a.priority == 'HIGH' || a.priority == 'URGENT'
                              ? p.danger
                              : p.primary,
                          size: 36,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Text(a.title,
                                style: context.tt.bodyMedium!
                                    .copyWith(fontWeight: FontWeight.w600),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis)),
                        if (a.priority == 'HIGH' || a.priority == 'URGENT')
                          StatusChip(
                              status: a.priority,
                              kind: StatusKind.danger,
                              dense: true),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Shows the first [initial] rows, with "Show all (n)" / "Show less" below
/// when there are more, so Home works for any number of items.
class _Expandable extends StatefulWidget {
  const _Expandable({required this.total, required this.builder});
  final int total;
  static const int initial = 3;
  final Widget Function(int shown) builder;

  @override
  State<_Expandable> createState() => _ExpandableState();
}

class _ExpandableState extends State<_Expandable> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final more = widget.total > _Expandable.initial;
    final shown = _all || !more ? widget.total : _Expandable.initial;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: widget.builder(shown)),
        if (more)
          Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _all = !_all),
              icon: Icon(
                  _all ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  color: p.primary,
                  size: 18),
              label: Text(
                  _all
                      ? tr('Show less')
                      : '${tr('Show all')} (${widget.total})',
                  style: context.tt.labelLarge!
                      .copyWith(color: p.primary, fontWeight: FontWeight.w700)),
            ),
          ),
      ],
    );
  }
}

/// Floating celebrations button (birthdays and work anniversaries today).
/// Shows the count until opened once today, then shrinks to a small dot.
class _CelebrationFab extends StatefulWidget {
  const _CelebrationFab({required this.data});
  final DashCelebrations data;

  @override
  State<_CelebrationFab> createState() => _CelebrationFabState();
}

class _CelebrationFabState extends State<_CelebrationFab> {
  bool _seen = false;

  String get _key {
    final n = DateTime.now();
    return 'celebrations_seen_${n.year}-${n.month}-${n.day}';
  }

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => _seen = prefs.getBool(_key) ?? false);
    });
  }

  Future<void> _open() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
    if (!mounted) return;
    setState(() => _seen = true);
    await showAppSheet<void>(
      context,
      title: tr('Celebrations today'),
      subtitle: Fmt.date(DateTime.now()),
      builder: (_) => _CelebrationSheet(data: widget.data),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    const pink = Color(0xFFE9579A);
    final size = _seen ? 44.0 : 54.0;
    return Tooltip(
      message: tr('Celebrations today'),
      child: PressScale(
        onTap: _open,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: p.surface,
            shape: BoxShape.circle,
            border: Border.all(color: pink.withValues(alpha: 0.35), width: 1.5),
            boxShadow: [
              BoxShadow(
                  color: pink.withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 6))
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Center(
                  child: Icon(Icons.cake_rounded,
                      size: _seen ? 20 : 24, color: pink)),
              Positioned(
                top: -2,
                right: -2,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _seen
                      ? Container(
                          key: const ValueKey('dot'),
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                              color: pink,
                              shape: BoxShape.circle,
                              border: Border.all(color: p.surface, width: 2)),
                        )
                      : Container(
                          key: const ValueKey('count'),
                          constraints: const BoxConstraints(minWidth: 20),
                          height: 20,
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: pink,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: p.surface, width: 2)),
                          child: Text('${widget.data.count}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800)),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
