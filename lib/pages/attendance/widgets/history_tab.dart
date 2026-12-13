
import 'package:flutter/material.dart';

import '../../../core/navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/attendance_model.dart';
import '../../../services/attendance_service.dart';
import '../../../widgets/common_widgets.dart';
import 'attendance_common.dart';

// =============================================================================
// History tab + detail
// =============================================================================
typedef CorrectionOpener = Future<String?> Function(BuildContext context, {AttendanceRecord? record});

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key, required this.onCorrect});

  /// Opens the page's correction sheet for a record.
  final CorrectionOpener onCorrect;

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  bool get _isCurrentMonth {
    final n = DateTime.now();
    return _month.year == n.year && _month.month == n.month;
  }

  void _shift(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              AppIconButton(
                  icon: Icons.chevron_left_rounded,
                  size: 40,
                  onTap: () => _shift(-1)),
              Expanded(
                child: Text(Fmt.monthYear(_month),
                    textAlign: TextAlign.center, style: context.tt.titleMedium),
              ),
              Opacity(
                opacity: _isCurrentMonth ? 0.35 : 1,
                child: AppIconButton(
                    icon: Icons.chevron_right_rounded,
                    size: 40,
                    onTap: _isCurrentMonth ? null : () => _shift(1)),
              ),
            ],
          ),
        ),
        Expanded(
          child: ApiLoader<List<AttendanceRecord>>(
            reloadKey: _month,
            loader: () => AttendanceService.instance.myAttendance(
              fromDate: Fmt.ymd(_month),
              toDate: Fmt.ymd(DateTime(_month.year, _month.month + 1, 0)),
            ),
            builder: (context, list, refresh) {
              if (list.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: 360,
                      child: EmptyState(
                        icon: Icons.event_busy_rounded,
                        title: 'No attendance records',
                        message:
                        'Nothing recorded for ${Fmt.monthYear(_month)}.',
                      ),
                    ),
                  ],
                );
              }
              final sorted = [...list]..sort((a, b) =>
                  (b.workDate ?? DateTime(2000))
                      .compareTo(a.workDate ?? DateTime(2000)));
              final counts = <String, int>{};
              for (final r in sorted) {
                counts.update(r.status.toUpperCase(), (v) => v + 1,
                    ifAbsent: () => 1);
              }
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  MonthSummary(
                    present: counts['PRESENT'] ?? 0,
                    half: counts['HALF_DAY'] ?? 0,
                    absent: counts['ABSENT'] ?? 0,
                    total: sorted.length,
                  ),
                  if (counts.keys.any((k) => k != 'PRESENT' && k != 'HALF_DAY' && k != 'ABSENT')) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final e in counts.entries)
                          if (e.key != 'PRESENT' && e.key != 'HALF_DAY' && e.key != 'ABSENT')
                            StatusChip(
                                status: e.key,
                                label: '${e.value} ${StatusChip.resolve(e.key).$1}'),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  for (final r in sorted)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassCard(
                        onTap: () => pushPage(
                            context, AttendanceDetailPage(attendanceId: r.id, onCorrect: widget.onCorrect)),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 52,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                  color: p.primary.withValues(alpha: 0.13),
                                  borderRadius: BorderRadius.circular(14)),
                              child: Column(
                                children: [
                                  Text('${r.workDate?.day ?? ''}',
                                      style: context.tt.titleMedium),
                                  Text(
                                      r.workDate == null
                                          ? ''
                                          : Fmt.weekdayShort(r.workDate!),
                                      style: context.tt.labelSmall),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${Fmt.time(r.checkIn)}  →  ${Fmt.time(r.checkOut)}',
                                          style: context.tt.titleSmall,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      StatusChip(status: r.status, dense: true),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      if (r.shiftName.isNotEmpty) r.shiftName,
                                      'Worked ${Fmt.minutes(r.netWorkMinutes)}',
                                    ].join('  ·  '),
                                    style: context.tt.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded,
                                color: p.textMuted),
                          ],
                        ),
                      ),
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

class AttendanceDetailPage extends StatefulWidget {
  const AttendanceDetailPage({super.key, required this.attendanceId, this.onCorrect});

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
      title: 'Attendance details',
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
                    if (rec.shiftName.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${rec.shiftName}  ·  ${Fmt.time(rec.scheduledStart)} – ${Fmt.time(rec.scheduledEnd)}',
                        style: context.tt.bodySmall,
                      ),
                    ],
                    const SizedBox(height: 8),
                    InfoRow(
                        label: 'Check in',
                        value: Fmt.time(rec.checkIn),
                        icon: Icons.login_rounded),
                    InfoRow(
                        label: 'Check out',
                        value: Fmt.time(rec.checkOut),
                        icon: Icons.logout_rounded),
                    InfoRow(
                        label: 'Net work',
                        value: Fmt.minutes(rec.netWorkMinutes),
                        icon: Icons.timer_rounded),
                    if (rec.breakMinutesDeducted > 0)
                      InfoRow(
                          label: 'Break deducted',
                          value: Fmt.minutes(rec.breakMinutesDeducted),
                          icon: Icons.free_breakfast_rounded),
                    if (rec.overtimeMinutes > 0)
                      InfoRow(
                          label: 'Overtime',
                          value: Fmt.minutes(rec.overtimeMinutes),
                          icon: Icons.more_time_rounded),
                    if (rec.lateMinutes > 0)
                      InfoRow(
                          label: 'Late by',
                          value: Fmt.minutes(rec.lateMinutes),
                          icon: Icons.schedule_rounded,
                          valueColor: p.warning),
                    if (rec.earlyDepartureMinutes > 0)
                      InfoRow(
                          label: 'Left early by',
                          value: Fmt.minutes(rec.earlyDepartureMinutes),
                          icon: Icons.exit_to_app_rounded,
                          valueColor: p.warning),
                  ],
                ),
              ),
              if (rec.punches.isNotEmpty) ...[
                const SectionHeader(title: 'Punches'),
                for (final pu in rec.punches) PunchTile(punch: pu),
              ],
              const SizedBox(height: 16),
              SoftButton(
                  label: 'Request correction',
                  icon: Icons.edit_calendar_rounded,
                  onPressed: () => _correct(rec)),
            ],
          );
        },
      ),
    );
  }
}

