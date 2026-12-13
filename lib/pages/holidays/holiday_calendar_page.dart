import 'package:flutter/material.dart';

import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/calendar_model.dart';
import '../../models/register_model.dart';
import '../../services/attendance_service.dart';
import '../../services/calendar_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/month_grid.dart';
import '../../widgets/period_picker.dart';
import '../attendance/attendance_page.dart' show showCorrectionSheet;
import '../attendance/widgets/history_tab.dart' show showRegisterDaySheet;
import 'optional_holidays_page.dart';

/// Holidays: the month calendar (with an optional overlay of my attendance)
/// and the optional holidays of the year, as two tabs.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Holidays',
      subtitle: 'Holiday calendar and optional holidays',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SegmentTabs(
              labels: const ['Calendar', 'Optional holidays'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: _tab == 0 ? const _MonthTab() : const OptionalHolidaysPage(embedded: true),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthData {
  const _MonthData(this.days, this.register);
  final List<CalendarDay> days;
  final RegisterMonth? register;
}

// =============================================================================
// Month grid
// =============================================================================

class _MonthTab extends StatefulWidget {
  const _MonthTab();

  @override
  State<_MonthTab> createState() => _MonthTabState();
}

class _MonthTabState extends State<_MonthTab> {
  /// "Show my attendance", kept while the app runs.
  static bool _overlay = false;

  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selected = DateUtils.dateOnly(DateTime.now());
  int _epoch = 0;

  Future<ApiResult<_MonthData>> _load() async {
    final from = _month;
    final to = DateTime(_month.year, _month.month + 1, 0);
    final now = DateUtils.dateOnly(DateTime.now());
    final cal = CalendarService.instance.range(from, to);
    final wantRegister = _overlay && !from.isAfter(now);
    final reg = wantRegister ? AttendanceService.instance.register(from, to.isAfter(now) ? now : to) : null;
    final c = await cal;
    if (!c.ok) return ApiResult.failure(c.message, statusCode: c.statusCode);
    final r = reg == null ? null : await reg;
    return ApiResult(ok: true, statusCode: 200, message: c.message, data: _MonthData(c.data ?? const [], r?.ok == true ? r!.data : null));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: MonthNavBar(
            month: _month,
            onChanged: (m) => setState(() {
              _month = m;
              _selected = null;
            }),
          ),
        ),
        Expanded(
          child: ApiLoader<_MonthData>(
            reloadKey: '${Fmt.ymd(_month)}-$_overlay-$_epoch',
            loader: _load,
            builder: (context, data, refresh) {
              final byDate = {for (final d in data.days) if (d.day != null) Fmt.ymd(d.day!): d};
              final reg = data.register;
              final holidays = data.days.where((d) => d.isHoliday && d.day != null).toList()..sort((a, b) => a.day!.compareTo(b.day!));
              final nonHoliday = data.days.where((d) => !d.isHoliday).toList();
              final noShift = nonHoliday.isNotEmpty && nonHoliday.every((d) => d.dayType == 'NO_SHIFT_ASSIGNED');
              final sel = _selected;
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 32,
                        height: 32,
                        child: Checkbox(
                          value: _overlay,
                          onChanged: (v) => setState(() => _overlay = v ?? false),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _overlay = !_overlay),
                          child: Text(
                            tr('Show my attendance'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.tt.labelLarge!.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        holidays.length == 1 ? '1 ${tr('holiday')}' : '${holidays.length} ${tr('holidays')}',
                        style: context.tt.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (noShift) ...[
                    const ApiBanner(message: 'Your shift is not yet assigned. Contact HR.'),
                    const SizedBox(height: 12),
                  ],
                  GlassCard(
                    padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
                    child: MonthGrid(
                      month: _month,
                      selected: sel,
                      markFor: (d) {
                        final key = Fmt.ymd(d);
                        final info = byDate[key];
                        final r = reg?.days[key];
                        if (r != null && r.status != 'HOLIDAY' && r.status != 'WEEKLY_OFF') {
                          return DayMark(code: r.code, color: registerColor(p, r.status), star: r.manual, dot: info?.isHoliday ?? false);
                        }
                        if (info == null) return null;
                        if (info.isHoliday) return DayMark(code: 'H', color: registerColor(p, 'HOLIDAY'), dot: info.isOptional, dotColor: p.info);
                        if (info.dayType == 'WEEKLY_OFF') return DayMark(code: 'WO', color: p.textMuted);
                        return null;
                      },
                      onTap: (d) => setState(() => _selected = d),
                    ),
                  ),
                  const SizedBox(height: 10),
                  reg == null
                      ? Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            _legend(context, registerColor(p, 'HOLIDAY'), 'H', 'Holiday'),
                            _legend(context, p.textMuted, 'WO', 'Week off'),
                            _legendDot(context, p.info, 'Optional holiday'),
                          ],
                        )
                      : const RegisterLegend(compact: true),
                  if (holidays.isNotEmpty) ...[
                    const SectionHeader(title: 'Holidays this month'),
                    GlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: Column(
                        children: [
                          for (var i = 0; i < holidays.length; i++) ...[
                            if (i > 0) Divider(height: 1, color: p.hairline),
                            _HolidayRow(day: holidays[i], onTap: () => setState(() => _selected = holidays[i].day)),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (sel != null) ...[
                    const SectionHeader(title: 'Selected day'),
                    _DayCard(date: sel, info: byDate[Fmt.ymd(sel)]),
                    if (reg != null && !sel.isAfter(DateUtils.dateOnly(DateTime.now()))) ...[
                      const SizedBox(height: 10),
                      SoftButton(
                        label: 'My attendance on this day',
                        icon: Icons.event_note_rounded,
                        onPressed: () async {
                          final changed = await showRegisterDaySheet(
                            context,
                            day: sel,
                            info: reg.days[Fmt.ymd(sel)],
                            holidays: reg.holidays,
                            onCorrect: showCorrectionSheet,
                          );
                          if (changed == true && mounted) setState(() => _epoch++);
                        },
                      ),
                    ],
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _legend(BuildContext context, Color c, String code, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(5)),
            child: Text(code, style: TextStyle(fontSize: 10, height: 1.5, fontWeight: FontWeight.w800, color: c)),
          ),
          const SizedBox(width: 4),
          Text(tr(label), style: context.tt.labelSmall!.copyWith(color: context.pal.textMuted, fontWeight: FontWeight.w600)),
        ],
      );

  Widget _legendDot(BuildContext context, Color c, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(tr(label), style: context.tt.labelSmall!.copyWith(color: context.pal.textMuted, fontWeight: FontWeight.w600)),
        ],
      );
}

class _HolidayRow extends StatelessWidget {
  const _HolidayRow({required this.day, required this.onTap});
  final CalendarDay day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final d = day.day!;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 44,
              padding: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(11)),
              child: Column(
                children: [
                  Text('${d.day}', style: context.tt.titleSmall!.copyWith(color: p.accent, fontWeight: FontWeight.w800)),
                  Text(tr(Fmt.weekdayShort(d)).toUpperCase(), style: context.tt.labelSmall!.copyWith(fontSize: 9.5, color: p.accent)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(day.holidayName ?? tr('Holiday'), style: context.tt.titleSmall),
                  Text(
                    [
                      if (day.holidayType != null) Fmt.humanize(day.holidayType!),
                      if (day.payType != null) Fmt.humanize(day.payType!),
                    ].join(' · '),
                    style: context.tt.bodySmall,
                  ),
                ],
              ),
            ),
            day.isOptional
                ? const StatusChip(status: 'OPTIONAL', label: 'Optional', kind: StatusKind.info, dense: true)
                : const StatusChip(status: 'HOLIDAY', label: 'Holiday', dense: true),
          ],
        ),
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.date, required this.info});
  final DateTime date;
  final CalendarDay? info;

  @override
  Widget build(BuildContext context) {
    final i = info;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('${Fmt.weekdayShort(date)}, ${Fmt.date(date)}', style: context.tt.titleMedium)),
              if (i != null) StatusChip(status: i.dayType),
            ],
          ),
          if (i == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('No calendar information for this day.', style: context.tt.bodyMedium),
            )
          else ...[
            const SizedBox(height: 6),
            if (i.isHoliday) ...[
              InfoRow(label: 'Holiday', value: i.holidayName, icon: Icons.celebration_rounded),
              InfoRow(label: 'Type', value: i.holidayType == null ? null : Fmt.humanize(i.holidayType!), icon: Icons.category_rounded),
              InfoRow(label: 'Pay', value: i.payType == null ? null : Fmt.humanize(i.payType!), icon: Icons.payments_rounded),
              if (i.isOptional) InfoRow(label: 'Optional', value: 'Yes', icon: Icons.tune_rounded),
            ],
            if (i.shiftName != null)
              InfoRow(
                label: 'Shift',
                value: '${i.shiftName}  ·  ${Fmt.clock(i.shiftStart)} – ${Fmt.clock(i.shiftEnd)}',
                icon: Icons.schedule_rounded,
              ),
            for (final b in i.breaks)
              InfoRow(
                label: b.name,
                value: '${Fmt.clock(b.startTime)} – ${Fmt.clock(b.endTime)}  ·  ${b.isPaid ? 'Paid' : 'Unpaid'}',
                icon: Icons.free_breakfast_rounded,
              ),
            InfoRow(label: 'Working day', value: i.isWorkingDay ? 'Yes' : 'No', icon: Icons.work_outline_rounded),
          ],
        ],
      ),
    );
  }
}

