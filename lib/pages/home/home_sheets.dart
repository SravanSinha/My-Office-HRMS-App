import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../models/dashboard_model.dart';
import '../../widgets/common_widgets.dart';
import '../projects/projects_page.dart';

// Sheets opened from the "This month" rings on Home. They only use the
// dashboard response, so they open instantly.

String _hm(int minutes) {
  if (minutes <= 0) return '0m';
  final h = minutes ~/ 60, m = minutes % 60;
  return h == 0 ? '${m}m' : (m == 0 ? '${h}h' : '${h}h ${m}m');
}

/// Attendance ring (also Late days / Overtime): every my_month number and
/// the worked-hours chart from `my_month.chart`.
Future<void> showAttendanceMonthSheet(BuildContext context, DashMonth m) {
  final now = DateTime.now();
  return showAppSheet<void>(
    context,
    title: Fmt.monthYear(now),
    subtitle: tr('Attendance this month'),
    builder: (ctx) {
      final p = ctx.pal;
      final counted = m.present + m.absent + m.onLeave + m.halfDays;
      final pct = counted == 0 ? 0 : ((m.present + m.halfDays * 0.5) / counted * 100).round();
      final chart = m.chart;
      final series = chart.series.isEmpty ? const <double>[] : chart.series.first.data;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: StatusChip(status: 'PRESENT', label: '$pct% ${tr('present')}', kind: StatusKind.success),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.3,
            children: [
              _Stat(value: '${m.present}', label: 'Present', color: p.success),
              _Stat(value: '${m.halfDays}', label: 'Half days', color: p.warning),
              _Stat(value: '${m.absent}', label: 'Absent', color: p.danger),
              _Stat(value: '${m.onLeave}', label: 'On leave', color: p.violet),
              _Stat(value: '${m.lateDays}', label: 'Late days', color: p.accent),
              _Stat(value: _hm(m.lateMinutes), label: 'Late time', color: p.textPrimary),
            ],
          ),
          if (!chart.isEmpty && series.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.hairline)),
              child: WorkedHoursChart(labels: chart.labels, values: series, title: chart.series.first.name),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SoftButton(
                  label: '${tr('Overtime')} ${m.overtimeHours.toStringAsFixed(m.overtimeHours % 1 == 0 ? 0 : 1)} h',
                  icon: Icons.more_time_rounded,
                  onPressed: null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GradientButton(
                  label: tr('Open attendance'),
                  height: 46,
                  fontSize: 14,
                  horizontalPadding: 8,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    ShellController.instance.goTo(NavTab.attendance);
                  },
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color});
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: p.ground, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.hairline)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value, style: context.tt.titleLarge!.copyWith(color: color, fontWeight: FontWeight.w800)),
            Text(tr(label), maxLines: 1, style: context.tt.labelSmall!.copyWith(color: p.textMuted)),
          ],
        ),
      ),
    );
  }
}

/// Bar chart of hours per day with a dashed 8-hour line. Tap a bar to see it.
class WorkedHoursChart extends StatefulWidget {
  const WorkedHoursChart({super.key, required this.labels, required this.values, this.title = '', this.target = 8});
  final List<String> labels;
  final List<double> values;
  final String title;
  final double target;

  @override
  State<WorkedHoursChart> createState() => _WorkedHoursChartState();
}

class _WorkedHoursChartState extends State<WorkedHoursChart> {
  int? _sel;

  String _dayLabel(int i) {
    final raw = i < widget.labels.length ? widget.labels[i] : '${i + 1}';
    final d = DateTime.tryParse(raw);
    if (d != null) return '${d.day}';
    final digits = RegExp(r'\d+').firstMatch(raw)?.group(0);
    return digits == null ? raw : '${int.parse(digits)}';
  }

  String _fullLabel(int i) {
    final raw = i < widget.labels.length ? widget.labels[i] : '';
    final d = DateTime.tryParse(raw);
    return d == null ? raw : '${tr(Fmt.weekdayShort(d))}, ${Fmt.dayMonth(d)}';
  }

  String _hours(double h) {
    final mins = (h * 60).round();
    return _hm(mins);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final v = widget.values;
    final worked = v.where((x) => x > 0).toList();
    final avg = worked.isEmpty ? 0.0 : worked.reduce((a, b) => a + b) / worked.length;
    final maxV = math.max(widget.target + 1, v.fold<double>(0, math.max));
    final step = v.length > 16 ? 2 : 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(widget.title.isEmpty ? tr('Worked hours') : tr(widget.title), style: context.tt.titleSmall),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              _sel == null ? '${tr('Avg')} ${_hours(avg)} ${tr('on worked days')}' : '${_fullLabel(_sel!)} · ${_hours(v[_sel!])}',
              style: context.tt.labelSmall!.copyWith(color: _sel == null ? p.textMuted : p.primary, fontWeight: FontWeight.w700),
            ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 120,
          child: LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth / math.max(1, v.length);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) {
                final i = (d.localPosition.dx / w).floor().clamp(0, v.length - 1);
                setState(() => _sel = _sel == i ? null : i);
              },
              child: CustomPaint(
                size: Size(box.maxWidth, 120),
                painter: _BarsPainter(
                  values: v,
                  max: maxV,
                  target: widget.target,
                  bar: p.primary,
                  empty: p.hairline,
                  line: p.accent,
                  selected: _sel,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (var i = 0; i < v.length; i++)
              Expanded(
                child: Text(
                  i % step == 0 ? _dayLabel(i) : '',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: context.tt.labelSmall!.copyWith(fontSize: 9.5, color: _sel == i ? p.primary : p.textMuted),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.values,
    required this.max,
    required this.target,
    required this.bar,
    required this.empty,
    required this.line,
    required this.selected,
  });
  final List<double> values;
  final double max;
  final double target;
  final Color bar;
  final Color empty;
  final Color line;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final w = size.width / values.length;
    final bw = math.min(14.0, w * 0.55);
    for (var i = 0; i < values.length; i++) {
      final x = i * w + (w - bw) / 2;
      final v = values[i];
      final h = v <= 0 ? 3.0 : math.max(4.0, v / max * size.height);
      final paint = Paint()
        ..color = v <= 0 ? empty : (selected == null || selected == i ? bar : bar.withValues(alpha: 0.35));
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, size.height - h, bw, h),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        paint,
      );
    }
    // Dashed target line.
    final y = size.height - target / max * size.height;
    final dash = Paint()
      ..color = line
      ..strokeWidth = 1.4;
    for (double x = 0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), dash);
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) =>
      old.values != values || old.selected != selected || old.bar != bar || old.max != max;
}

/// Leave left ring: each leave type with used / pending / left, the latest
/// applications and Apply leave.
Future<void> showLeaveBalanceSheet(BuildContext context, List<DashLeaveBalance> balances, List<DashRecentLeave> recent) {
  final allocated = balances.fold<double>(0, (a, b) => a + b.allocated);
  final available = balances.fold<double>(0, (a, b) => a + b.available);
  return showAppSheet<void>(
    context,
    title: tr('Leave balance'),
    subtitle: '${Fmt.days(available)} ${tr('of')} ${Fmt.days(allocated)} ${tr('left')}',
    builder: (ctx) {
      final p = ctx.pal;
      final colors = [p.primary, p.success, p.violet, p.accent, p.info, p.warning];
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < balances.length; i++) ...[
            Row(
              children: [
                Expanded(
                  child: Text(balances[i].leaveType, maxLines: 1, overflow: TextOverflow.ellipsis, style: ctx.tt.titleSmall),
                ),
                const SizedBox(width: 8),
                Text(
                  '${Fmt.days(balances[i].available).split(' ').first} ${tr('left')}',
                  style: ctx.tt.labelLarge!.copyWith(fontWeight: FontWeight.w800, color: colors[i % colors.length]),
                ),
              ],
            ),
            const SizedBox(height: 6),
            AppProgress(
              value: balances[i].allocated <= 0 ? 0 : (balances[i].available / balances[i].allocated).clamp(0.0, 1.0),
              color: colors[i % colors.length],
              height: 7,
            ),
            const SizedBox(height: 4),
            Text(
              [
                '${tr('of')} ${Fmt.days(balances[i].allocated)}',
                '${Fmt.days(balances[i].used).split(' ').first} ${tr('used')}',
                if (balances[i].pending > 0) '${Fmt.days(balances[i].pending).split(' ').first} ${tr('pending')}',
              ].join(' · '),
              style: ctx.tt.labelSmall!.copyWith(color: p.textMuted),
            ),
            const SizedBox(height: 14),
          ],
          if (recent.isNotEmpty) ...[
            Text(tr('Recent applications'), style: ctx.tt.labelLarge!.copyWith(color: p.textMuted)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: p.ground, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.hairline)),
              child: Column(
                children: [
                  for (var i = 0; i < math.min(3, recent.length); i++) ...[
                    if (i > 0) Divider(height: 1, color: p.hairline),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${recent[i].leaveType} · ${Fmt.days(recent[i].days)}', style: ctx.tt.titleSmall),
                                Text('${Fmt.dayMonth(recent[i].from)} – ${Fmt.dayMonth(recent[i].to)}', style: ctx.tt.bodySmall),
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
            const SizedBox(height: 14),
          ],
          GradientButton(
            label: tr('Apply leave'),
            icon: Icons.add_rounded,
            onPressed: () {
              Navigator.of(ctx).pop();
              ShellController.instance.applyLeave();
            },
          ),
        ],
      );
    },
  );
}

/// Tasks due ring: the due list and a link to all tasks.
Future<void> showTasksSheet(BuildContext context, List<DashTask> tasks) {
  return showAppSheet<void>(
    context,
    title: tr('Tasks due'),
    subtitle: '${tasks.length} ${tr('open')} · ${tasks.where((t) => t.overdue).length} ${tr('overdue')}',
    builder: (ctx) {
      final p = ctx.pal;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(tr('Nothing due. Nice work.'), textAlign: TextAlign.center, style: ctx.tt.bodyMedium),
            ),
          for (final t in tasks)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.ground,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.overdue ? p.danger.withValues(alpha: 0.4) : p.hairline),
                ),
                child: Row(
                  children: [
                    Icon(t.overdue ? Icons.error_outline_rounded : Icons.radio_button_unchecked_rounded, size: 20, color: t.overdue ? p.danger : p.textMuted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ctx.tt.titleSmall),
                          Text(t.project, style: ctx.tt.bodySmall),
                        ],
                      ),
                    ),
                    Text(
                      t.dueDate == null ? '' : Fmt.dayMonth(t.dueDate),
                      style: ctx.tt.labelMedium!.copyWith(color: t.overdue ? p.danger : p.textSecondary, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          GradientButton(
            label: tr('Open my tasks'),
            onPressed: () {
              Navigator.of(ctx).pop();
              pushPage(context, const ProjectsPage(initialTab: 1));
            },
          ),
        ],
      );
    },
  );
}
