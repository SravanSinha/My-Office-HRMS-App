import 'package:my_office_hrms/widgets/fit_text.dart';
import 'package:flutter/material.dart';

import '../../../core/navigation.dart';
import '../../../core/network/api_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/attendance_model.dart';
import '../../../models/register_model.dart';
import '../../../services/attendance_service.dart';
import '../../../services/comp_off_service.dart';
import '../../../widgets/common_widgets.dart';
import '../../../widgets/filter_sheet.dart';
import '../../../widgets/month_grid.dart';
import '../../../widgets/period_picker.dart';
import 'attendance_common.dart';

// =============================================================================
// History tab + detail
// =============================================================================
typedef CorrectionOpener = Future<String?> Function(BuildContext context,
    {AttendanceRecord? record, DateTime? missedDate});

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key, required this.onCorrect});

  /// Opens the page's correction sheet for a record (or a missed day).
  final CorrectionOpener onCorrect;

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  /// Grid or list, kept while the app runs.
  static bool _gridView = false; // opens as a list

  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  FilterValue _filter = const FilterValue();
  int _epoch = 0;

  static final _statusGroup = FilterGroup(
    key: 'status',
    title: tr('Status'),
    options: [
      PickerOption(value: 'PRESENT', label: tr('Present')),
      PickerOption(value: 'HALF_DAY', label: tr('Half day')),
      PickerOption(value: 'ABSENT', label: tr('Absent')),
      PickerOption(value: 'ON_LEAVE', label: tr('Leave')),
      PickerOption(value: 'INCOMPLETE', label: tr('Incomplete')),
      PickerOption(value: 'PENDING_REVIEW', label: tr('Pending review')),
      PickerOption(value: 'HOLIDAY', label: tr('Holiday')),
      PickerOption(value: 'WEEKLY_OFF', label: tr('Week off')),
    ],
  );

  Future<void> _openFilter() async {
    final v = await showFilterSheet(context,
        groups: [_statusGroup], initial: _filter);
    if (v == null || !mounted) return;
    setState(() {
      _filter = v;
      if (v.count > 0) _gridView = false; // filters apply to the list
    });
  }

  Future<void> _openDay(
      DateTime day, RegisterDay? info, RegisterMonth reg) async {
    final changed = await showRegisterDaySheet(context,
        day: day,
        info: info,
        holidays: reg.holidays,
        onCorrect: widget.onCorrect);
    if (changed == true && mounted) setState(() => _epoch++);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final from = _month;
    final to = DateTime(_month.year, _month.month + 1, 0);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: MonthNavBar(
            month: _month,
            max: DateTime(now.year, now.month),
            onChanged: (m) => setState(() => _month = m),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FilterAction(count: _filter.count, onTap: _openFilter),
                const SizedBox(width: 6),
                _ViewSwitch(
                    grid: _gridView,
                    onChanged: (g) => setState(() => _gridView = g)),
              ],
            ),
          ),
        ),
        Expanded(
          child: ApiLoader<RegisterMonth>(
            reloadKey: '${Fmt.ymd(_month)}-$_epoch',
            loader: () => AttendanceService.instance.register(from,
                to.isAfter(now) ? DateTime(now.year, now.month, now.day) : to),
            builder: (context, reg, refresh) {
              final p = context.pal;
              final holidayDates = {
                for (final h in reg.holidays)
                  if (h.day != null) Fmt.ymd(h.day!)
              };
              final summary = Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in const [
                      'PRESENT',
                      'HALF_DAY',
                      'ABSENT',
                      'ON_LEAVE'
                    ])
                      _CountChip(
                          code: registerCode(s),
                          count: reg.total(s),
                          color: registerColor(p, s)),
                    if (reg.total('INCOMPLETE') > 0)
                      _CountChip(
                          code: 'I',
                          count: reg.total('INCOMPLETE'),
                          color: registerColor(p, 'INCOMPLETE')),
                  ],
                ),
              );
              if (_gridView) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    summary,
                    GlassCard(
                      padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
                      child: MonthGrid(
                        month: _month,
                        markFor: (d) {
                          final info = reg.days[Fmt.ymd(d)];
                          return DayMark(
                            code: info?.code,
                            color: info == null
                                ? null
                                : registerColor(p, info.status),
                            star: info?.manual ?? false,
                            dot: holidayDates.contains(Fmt.ymd(d)),
                          );
                        },
                        onTap: (d) => _openDay(d, reg.days[Fmt.ymd(d)], reg),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const RegisterLegend(),
                  ],
                );
              }
              final days = reg.days.values.where((d) {
                final st = _filter['status'];
                return (st == null || d.status == st) &&
                    _filter.matchesDate(d.day);
              }).toList()
                ..sort((a, b) => b.day.compareTo(a.day));
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  summary,
                  if (days.isEmpty)
                    SizedBox(
                      height: 300,
                      child: EmptyState(
                        icon: Icons.event_busy_rounded,
                        title: _filter.count > 0
                            ? 'Nothing matches'
                            : 'No attendance records',
                        message: _filter.count > 0
                            ? 'Try other filters.'
                            : 'Nothing recorded for ${Fmt.monthYear(_month)}.',
                      ),
                    ),
                  for (final d in days)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _DayRow(
                          info: d, onTap: () => _openDay(d.day, d, reg)),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip(
      {required this.code, required this.count, required this.color});
  final String code;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999)),
      child: Text('$count $code',
          style: context.tt.labelMedium!
              .copyWith(color: color, fontWeight: FontWeight.w800)),
    );
  }
}

/// Grid / list toggle.
class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.grid, required this.onChanged});
  final bool grid;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget seg(IconData icon, bool on, bool value) => GestureDetector(
          onTap: () => onChanged(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: on ? p.primarySoft : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 18, color: on ? p.primary : p.textMuted),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.hairline)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
              label: tr('Calendar'),
              button: true,
              child: seg(Icons.grid_view_rounded, grid, true)),
          Semantics(
              label: tr('List'),
              button: true,
              child: seg(Icons.view_agenda_outlined, !grid, false)),
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.info, required this.onTap});
  final RegisterDay info;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = registerColor(p, info.status);
    final times = info.checkIn != null || info.checkOut != null
        ? '${info.checkIn ?? '—'} to ${info.checkOut ?? '—'}'
        : null;
    final title = switch (info.status) {
      'HOLIDAY' => info.holidayName ?? tr('Holiday'),
      'WEEKLY_OFF' => tr('Week off'),
      'ON_LEAVE' => info.leaveType ?? tr('On leave'),
      _ => times ?? StatusChip.resolve(info.status).$1,
    };
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 46,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
                color: c.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                Text('${info.day.day}',
                    style: context.tt.titleMedium!
                        .copyWith(color: c, fontWeight: FontWeight.w800)),
                Text(tr(Fmt.weekdayShort(info.day)).toUpperCase(),
                    style: context.tt.labelSmall!
                        .copyWith(fontSize: 9.5, color: c)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.titleSmall),
                if (info.workedOnDayOff)
                  Text(tr('Worked on a day off'),
                      style: context.tt.bodySmall!.copyWith(color: p.accent))
                else if (info.manual)
                  Text(tr('Manual entry'), style: context.tt.bodySmall),
              ],
            ),
          ),
          // Long labels ("Pending review") shrink instead of overflowing.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: StatusChip(status: info.status, dense: true)),
          ),
        ],
      ),
    );
  }
}

/// The day popup: status, times, punches, and the actions that fit the day
/// (full details, request correction, request a missed day, request comp off).
/// Returns true when something was submitted.
Future<bool?> showRegisterDaySheet(
  BuildContext context, {
  required DateTime day,
  required RegisterDay? info,
  List<RegisterHoliday> holidays = const [],
  CorrectionOpener? onCorrect,
}) {
  final holiday = holidays
      .where((h) => h.day != null && DateUtils.isSameDay(h.day, day))
      .firstOrNull;
  return showAppSheet<bool>(
    context,
    title: '${tr(Fmt.weekdayShort(day))}, ${Fmt.date(day)}',
    subtitle: holiday?.name,
    builder: (ctx) => _DaySheet(day: day, info: info, onCorrect: onCorrect),
  );
}

class _DaySheet extends StatefulWidget {
  const _DaySheet(
      {required this.day, required this.info, required this.onCorrect});
  final DateTime day;
  final RegisterDay? info;
  final CorrectionOpener? onCorrect;

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  Future<ApiResult<AttendanceRecord>>? _detail;
  bool _compOffOn = false;
  bool _compOffAsked = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final id = widget.info?.recordId;
    if (id != null) _detail = AttendanceService.instance.detail(id);
    if (widget.info?.workedOnDayOff ?? false) _checkCompOff();
  }

  Future<void> _checkCompOff() async {
    final r = await CompOffService.instance.mine();
    if (!mounted || !r.ok || r.data == null) return;
    final asked = r.data!.requests.any((q) =>
        q.workDate != null &&
        DateUtils.isSameDay(q.workDate, widget.day) &&
        q.status != 'CANCELLED' &&
        q.status != 'REJECTED');
    setState(() {
      _compOffOn = r.data!.summary.enabled;
      _compOffAsked = asked;
    });
  }

  Future<void> _requestCompOff() async {
    setState(() => _busy = true);
    final r =
        await CompOffService.instance.request(workDate: Fmt.ymd(widget.day));
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _correct(AttendanceRecord? rec) async {
    final open = widget.onCorrect;
    if (open == null) return;
    final nav = Navigator.of(context);
    final Future<String?> pending = rec == null
        ? open(context, missedDate: widget.day)
        : open(context, record: rec);
    final msg = await pending;
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      DataRefresh.instance.bump();
      nav.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final info = widget.info;
    final now = DateTime.now();
    final past = !widget.day.isAfter(DateTime(now.year, now.month, now.day));
    final dayOff = info != null &&
        (info.status == 'HOLIDAY' || info.status == 'WEEKLY_OFF') &&
        info.recordId == null;
    final canMissed = widget.onCorrect != null &&
        past &&
        info?.recordId == null &&
        !dayOff &&
        info?.status != 'ON_LEAVE';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (info != null)
              StatusChip(status: info.status)
            else
              StatusChip(
                  status: 'NONE',
                  label: tr('Nothing recorded'),
                  kind: StatusKind.neutral),
            if (info?.leaveType != null) ...[
              const SizedBox(width: 8),
              Flexible(
                  child: Text(info!.leaveType!,
                      style: context.tt.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis)),
            ],
            if (info?.manual ?? false) ...[
              const SizedBox(width: 8),
              Text(tr('Manual entry'), style: context.tt.bodySmall),
            ],
          ],
        ),
        if (info?.workedOnDayOff ?? false) ...[
          const SizedBox(height: 10),
          ApiBanner(
            message: info!.dayOff == 'HOLIDAY'
                ? tr('You worked on a holiday.')
                : tr('You worked on your week off.'),
          ),
        ],
        const SizedBox(height: 12),
        if (_detail != null)
          FutureBuilder<ApiResult<AttendanceRecord>>(
            future: _detail,
            builder: (context, snap) {
              if (!snap.hasData) {
                // A ListView skeleton cannot sit inside the sheet's scroll view.
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(height: 54),
                      SizedBox(height: 10),
                      SkeletonBox(height: 14, width: 180),
                      SizedBox(height: 8),
                      SkeletonBox(height: 14, width: 120),
                    ],
                  ),
                );
              }
              final r = snap.data!;
              if (!r.ok || r.data == null)
                return Text(r.message, style: context.tt.bodySmall);
              final rec = r.data!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _Fact(
                          label: tr('Check in'), value: Fmt.time(rec.checkIn)),
                      const SizedBox(width: 8),
                      _Fact(
                          label: tr('Check out'),
                          value: Fmt.time(rec.checkOut)),
                      const SizedBox(width: 8),
                      _Fact(
                          label: tr('Worked'),
                          value: Fmt.minutes(rec.netWorkMinutes),
                          color: p.success),
                    ],
                  ),
                  if (rec.lateMinutes > 0 || rec.overtimeMinutes > 0) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (rec.lateMinutes > 0)
                          _Fact(
                              label: tr('Late by'),
                              value: Fmt.minutes(rec.lateMinutes),
                              color: p.warning),
                        if (rec.lateMinutes > 0 && rec.overtimeMinutes > 0)
                          const SizedBox(width: 8),
                        if (rec.overtimeMinutes > 0)
                          _Fact(
                              label: tr('Overtime'),
                              value: Fmt.minutes(rec.overtimeMinutes),
                              color: p.primary),
                      ],
                    ),
                  ],
                  if (rec.punches.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    for (final pu in rec.punches) PunchTile(punch: pu),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: SoftButton(
                          label: tr('Full details'),
                          icon: Icons.visibility_outlined,
                          onPressed: () {
                            // Keep the navigator: the sheet's context is gone after pop.
                            final nav = Navigator.of(context);
                            nav.pop();
                            nav.push(MaterialPageRoute<void>(
                              builder: (_) => AttendanceDetailPage(
                                  attendanceId: rec.id,
                                  onCorrect: widget.onCorrect),
                            ));
                          },
                        ),
                      ),
                      if (widget.onCorrect != null) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: GradientButton(
                            label: tr('Request correction'),
                            icon: Icons.edit_calendar_rounded,
                            height: 46,
                            fontSize: 13.5,
                            horizontalPadding: 8,
                            onPressed: () => _correct(rec),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              );
            },
          )
        else if (info?.status == 'HOLIDAY' || info?.status == 'WEEKLY_OFF')
          Text(
              info!.status == 'HOLIDAY'
                  ? '${info.holidayName ?? tr('Holiday')}${info.payType == null ? '' : ' · ${Fmt.humanize(info.payType!)}'}'
                  : tr('Week off'),
              style: context.tt.bodyMedium)
        else if (info?.status == 'ON_LEAVE')
          Text(tr('Approved leave'), style: context.tt.bodyMedium)
        else
          Text(
              past
                  ? tr('No check in or check out on this day.')
                  : tr('This day has not come yet.'),
              style: context.tt.bodyMedium),
        if (canMissed) ...[
          const SizedBox(height: 14),
          GradientButton(
              label: tr('Request missed day'),
              icon: Icons.edit_calendar_rounded,
              onPressed: () => _correct(null)),
        ],
        if (_compOffOn) ...[
          const SizedBox(height: 10),
          if (_compOffAsked)
            Text(tr('Comp off already requested for this day.'),
                textAlign: TextAlign.center, style: context.tt.bodySmall)
          else
            SoftButton(
                label: tr('Request comp off'),
                icon: Icons.more_time_rounded,
                onPressed: _busy ? null : _requestCompOff),
        ],
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
            color: p.ground,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.hairline)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FitText(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tt.titleSmall!.copyWith(
                    color: color ?? p.textPrimary,
                    fontWeight: FontWeight.w800)),
            Text(label,
                style: context.tt.labelSmall!.copyWith(color: p.textMuted)),
          ],
        ),
      ),
    );
  }
}

class AttendanceDetailPage extends StatefulWidget {
  const AttendanceDetailPage(
      {super.key, required this.attendanceId, this.onCorrect});

  /// When null, the "Request correction" action is hidden.
  final CorrectionOpener? onCorrect;
  final int attendanceId;

  @override
  State<AttendanceDetailPage> createState() => _AttendanceDetailPageState();
}

class _AttendanceDetailPageState extends State<AttendanceDetailPage> {
  int _epoch = 0;

  Future<void> _correct(AttendanceRecord rec) async {
    final open = widget.onCorrect;
    if (open == null) return;
    final msg = await open(context, record: rec);
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Attendance details'),
      child: ApiLoader<AttendanceRecord>(
        reloadKey: _epoch,
        loader: () => AttendanceService.instance.detail(widget.attendanceId),
        builder: (context, rec, refresh) {
          final p = context.pal;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              GlassCard(
                radius: AppRadius.xl,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            rec.workDate == null
                                ? rec.workDateText
                                : '${Fmt.weekdayShort(rec.workDate!)}, ${Fmt.date(rec.workDate)}',
                            style: context.tt.titleLarge,
                          ),
                        ),
                        StatusChip(status: rec.status),
                      ],
                    ),
                    if (rec.markedByHr) ...[
                      const SizedBox(height: 6),
                      MarkedByHrNote(record: rec),
                    ],
                    if (rec.shiftName.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${rec.shiftName}  ·  ${Fmt.time(rec.scheduledStart)} – ${Fmt.time(rec.scheduledEnd)}',
                        style: context.tt.bodySmall,
                      ),
                    ],
                    const SizedBox(height: 8),
                    InfoRow(
                        label: tr('Check in'),
                        value: Fmt.time(rec.checkIn),
                        icon: Icons.login_rounded),
                    InfoRow(
                        label: tr('Check out'),
                        value: Fmt.time(rec.checkOut),
                        icon: Icons.logout_rounded),
                    InfoRow(
                        label: tr('Net work'),
                        value: Fmt.minutes(rec.netWorkMinutes),
                        icon: Icons.timer_rounded),
                    if (rec.breakMinutesDeducted > 0)
                      InfoRow(
                          label: tr('Break deducted'),
                          value: Fmt.minutes(rec.breakMinutesDeducted),
                          icon: Icons.free_breakfast_rounded),
                    if (rec.overtimeMinutes > 0)
                      InfoRow(
                          label: tr('Overtime'),
                          value: Fmt.minutes(rec.overtimeMinutes),
                          icon: Icons.more_time_rounded),
                    if (rec.lateMinutes > 0)
                      InfoRow(
                          label: tr('Late by'),
                          value: Fmt.minutes(rec.lateMinutes),
                          icon: Icons.schedule_rounded,
                          valueColor: p.warning),
                    if (rec.earlyDepartureMinutes > 0)
                      InfoRow(
                          label: tr('Left early by'),
                          value: Fmt.minutes(rec.earlyDepartureMinutes),
                          icon: Icons.exit_to_app_rounded,
                          valueColor: p.warning),
                  ],
                ),
              ),
              if (rec.punches.isNotEmpty) ...[
                SectionHeader(title: tr('Punches')),
                for (final pu in rec.punches) PunchTile(punch: pu),
              ],
              const SizedBox(height: 16),
              SoftButton(
                  label: tr('Request correction'),
                  icon: Icons.edit_calendar_rounded,
                  onPressed: () => _correct(rec)),
            ],
          );
        },
      ),
    );
  }
}
