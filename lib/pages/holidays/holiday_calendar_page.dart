import 'package:flutter/material.dart';

import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../models/calendar_model.dart';
import '../../services/calendar_service.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Calendar',
      subtitle: 'Working days, weekly offs and holidays',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SegmentTabs(
              labels: const ['Month', 'Holidays'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: _tab == 0 ? const _MonthTab() : const _HolidaysTab(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Color _dayColor(AppPalette p, CalendarDay d) {
  switch (d.dayType) {
    case 'HOLIDAY':
      return p.accent;
    case 'WEEKLY_OFF':
      return p.textMuted;
    case 'NO_SHIFT_ASSIGNED':
      return p.warning;
    default:
      return p.primary;
  }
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
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selected = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

  void _shift(int delta) => setState(() {
        _month = DateTime(_month.year, _month.month + delta);
        _selected = null;
      });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              AppIconButton(icon: Icons.chevron_left_rounded, size: 40, onTap: () => _shift(-1)),
              Expanded(child: Text(Fmt.monthYear(_month), textAlign: TextAlign.center, style: context.tt.titleMedium)),
              AppIconButton(icon: Icons.chevron_right_rounded, size: 40, onTap: () => _shift(1)),
            ],
          ),
        ),
        Expanded(
          child: ApiLoader<List<CalendarDay>>(
            reloadKey: _month,
            loader: () => CalendarService.instance.range(_month, DateTime(_month.year, _month.month + 1, 0)),
            builder: (context, days, refresh) {
              final p = context.pal;
              final byDate = {for (final d in days) if (d.day != null) Fmt.ymd(d.day!): d};
              final first = DateTime(_month.year, _month.month, 1);
              final lead = first.weekday - 1; // Monday first
              final total = DateTime(_month.year, _month.month + 1, 0).day;
              final rows = ((lead + total) / 7).ceil();
              final now = DateTime.now();
              final selectedDay = _selected == null ? null : byDate[Fmt.ymd(_selected!)];
              final nonHoliday = days.where((d) => !d.isHoliday).toList();
              final noShift = nonHoliday.isNotEmpty && nonHoliday.every((d) => d.dayType == 'NO_SHIFT_ASSIGNED');

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  if (noShift) ...[
                    const ApiBanner(message: 'Your shift is not yet assigned. Contact HR.'),
                    const SizedBox(height: 12),
                  ],
                  GlassCard(
                    padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            for (final w in Fmt.weekdayLabels)
                              Expanded(child: Center(child: Text(w.substring(0, 2), style: context.tt.labelSmall))),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (var r = 0; r < rows; r++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                for (var c = 0; c < 7; c++)
                                  Expanded(
                                    child: Builder(builder: (context) {
                                      final n = r * 7 + c - lead + 1;
                                      if (n < 1 || n > total) return const SizedBox(height: 44);
                                      final date = DateTime(_month.year, _month.month, n);
                                      final info = byDate[Fmt.ymd(date)];
                                      final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
                                      final isSel = _selected != null && Fmt.ymd(_selected!) == Fmt.ymd(date);
                                      final color = info == null ? p.textMuted : _dayColor(p, info);
                                      final tinted = info != null && info.dayType != 'WORKING_DAY';
                                      return Pressable(
                                        onTap: () => setState(() => _selected = date),
                                        scale: 0.9,
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 200),
                                          height: 44,
                                          margin: const EdgeInsets.symmetric(horizontal: 2),
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(14),
                                            gradient: isSel ? p.brand : null,
                                            color: isSel ? null : (tinted ? color.withValues(alpha: 0.18) : Colors.transparent),
                                            border: Border.all(
                                              color: isToday && !isSel ? p.primary : Colors.transparent,
                                              width: 1.6,
                                            ),
                                          ),
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                '$n',
                                                style: context.tt.titleSmall!.copyWith(
                                                  color: isSel ? p.onPrimary : (tinted ? color : p.textPrimary),
                                                ),
                                              ),
                                              if (info != null && info.dayType == 'HOLIDAY')
                                                Container(
                                                  width: 4,
                                                  height: 4,
                                                  margin: const EdgeInsets.only(top: 2),
                                                  decoration: BoxDecoration(color: isSel ? p.onPrimary : color, shape: BoxShape.circle),
                                                ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 14,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            _legend(context, p.accent, 'Holiday'),
                            _legend(context, p.textMuted, 'Weekly off'),
                            _legend(context, p.primary, 'Working'),
                            _legend(context, p.warning, 'No shift'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_selected != null) ...[
                    const SectionHeader(title: 'Selected day'),
                    _DayCard(date: _selected!, info: selectedDay),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _legend(BuildContext context, Color c, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: context.tt.bodySmall),
        ],
      );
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

// =============================================================================
// Holidays of the year
// =============================================================================

class _HolidaysTab extends StatefulWidget {
  const _HolidaysTab();

  @override
  State<_HolidaysTab> createState() => _HolidaysTabState();
}

class _HolidaysTabState extends State<_HolidaysTab> {
  int _year = DateTime.now().year;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              AppIconButton(icon: Icons.chevron_left_rounded, size: 40, onTap: () => setState(() => _year--)),
              Expanded(child: Text('$_year', textAlign: TextAlign.center, style: context.tt.titleMedium)),
              AppIconButton(icon: Icons.chevron_right_rounded, size: 40, onTap: () => setState(() => _year++)),
            ],
          ),
        ),
        Expanded(
          child: ApiLoader<List<CalendarDay>>(
            reloadKey: _year,
            loader: () => CalendarService.instance.range(DateTime(_year, 1, 1), DateTime(_year, 12, 31)),
            builder: (context, days, refresh) {
              final p = context.pal;
              final hol = days.where((d) => d.isHoliday && d.day != null).toList()
                ..sort((a, b) => a.day!.compareTo(b.day!));
              if (hol.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: 340,
                      child: EmptyState(
                        icon: Icons.celebration_rounded,
                        title: 'No holidays',
                        message: 'No holidays are listed for $_year.',
                      ),
                    ),
                  ],
                );
              }
              final today = DateTime.now();
              final todayD = DateTime(today.year, today.month, today.day);
              final children = <Widget>[];
              int? lastMonth;
              for (final h in hol) {
                final d = h.day!;
                if (d.month != lastMonth) {
                  lastMonth = d.month;
                  children.add(SectionHeader(title: Fmt.monthName(d.month)));
                }
                final past = d.isBefore(todayD);
                children.add(
                  Opacity(
                    opacity: past ? 0.55 : 1,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 52,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(color: p.accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
                              child: Column(
                                children: [
                                  Text('${d.day}', style: context.tt.titleMedium),
                                  Text(Fmt.weekdayShort(d), style: context.tt.labelSmall),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(h.holidayName ?? 'Holiday', style: context.tt.titleSmall),
                                  Text(
                                    [
                                      if (h.holidayType != null) Fmt.humanize(h.holidayType!),
                                      if (h.payType != null) Fmt.humanize(h.payType!),
                                    ].join(' · '),
                                    style: context.tt.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            if (h.isOptional) const StatusChip(status: 'OPTIONAL', label: 'Optional', kind: StatusKind.info, dense: true),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: children,
              );
            },
          ),
        ),
      ],
    );
  }
}
