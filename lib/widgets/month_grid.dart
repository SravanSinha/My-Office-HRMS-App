import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'common_widgets.dart';

/// What one calendar cell shows under its date.
class DayMark {
  const DayMark({this.code, this.color, this.dot = false, this.dotColor, this.star = false});

  /// Short code such as P, HD, A, L, WO, H.
  final String? code;
  final Color? color;

  /// Small dot in the corner (a holiday on that date).
  final bool dot;
  final Color? dotColor;

  /// Manual entry marker (shown as a star next to the code).
  final bool star;
}

/// Colour for a register status code.
Color registerColor(AppPalette p, String status) {
  switch (status) {
    case 'PRESENT':
      return p.success;
    case 'HALF_DAY':
    case 'INCOMPLETE':
      return p.warning;
    case 'ABSENT':
      return p.danger;
    case 'ON_LEAVE':
      return p.violet;
    case 'HOLIDAY':
      return p.accent;
    case 'PENDING_REVIEW':
      return p.info;
    default:
      return p.textMuted;
  }
}

/// A Monday-first month grid. Future days are faded; today is outlined.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.markFor,
    this.selected,
    this.onTap,
  });

  final DateTime month;
  final DayMark? Function(DateTime day) markFor;
  final DateTime? selected;
  final ValueChanged<DateTime>? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final first = DateTime(month.year, month.month);
    final lead = first.weekday - 1;
    final total = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((lead + total) / 7).ceil();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return Column(
      children: [
        Row(
          children: [
            for (final w in Fmt.weekdayLabels)
              Expanded(
                child: Center(
                  child: Text(tr(w).characters.first, style: context.tt.labelSmall!.copyWith(color: p.textMuted, fontWeight: FontWeight.w700)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var r = 0; r < rows; r++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(
                    child: Builder(builder: (context) {
                      final n = r * 7 + c - lead + 1;
                      if (n < 1 || n > total) return const SizedBox(height: 50);
                      final day = DateTime(month.year, month.month, n);
                      final future = day.isAfter(today);
                      final isToday = day == today;
                      final isSel = selected != null && DateUtils.isSameDay(selected, day);
                      final mark = markFor(day);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Pressable(
                          onTap: onTap == null ? null : () => onTap!(day),
                          scale: 0.92,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 50,
                            decoration: BoxDecoration(
                              color: isSel ? p.primarySoft : (future ? Colors.transparent : p.surface),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSel || isToday ? p.primary : (future ? Colors.transparent : p.hairline),
                                width: isSel || isToday ? 1.5 : 1,
                              ),
                            ),
                            child: Stack(
                              children: [
                                Center(
                                  // Scales down instead of overflowing on small
                                  // cells or with large text.
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        '$n',
                                        style: context.tt.labelLarge!.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: future ? p.textMuted : (isSel ? p.primary : p.textPrimary),
                                        ),
                                      ),
                                      if (mark?.code != null && mark!.code!.isNotEmpty)
                                        Container(
                                          margin: const EdgeInsets.only(top: 2),
                                          padding: const EdgeInsets.symmetric(horizontal: 4),
                                          decoration: BoxDecoration(
                                            color: (mark.color ?? p.textMuted).withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                          child: Text(
                                            mark.star ? '${mark.code}*' : mark.code!,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              height: 1.45,
                                              fontWeight: FontWeight.w800,
                                              color: mark.color ?? p.textMuted,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  ),
                                ),
                                if (mark?.dot ?? false)
                                  Positioned(
                                    top: 5,
                                    right: 5,
                                    child: Container(
                                      width: 5,
                                      height: 5,
                                      decoration: BoxDecoration(color: mark!.dotColor ?? p.accent, shape: BoxShape.circle),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Legend row for the register codes.
class RegisterLegend extends StatelessWidget {
  const RegisterLegend({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final items = <(String, String, String)>[
      ('P', 'Present', 'PRESENT'),
      ('HD', 'Half day', 'HALF_DAY'),
      ('A', 'Absent', 'ABSENT'),
      ('L', 'Leave', 'ON_LEAVE'),
      ('WO', 'Week off', 'WEEKLY_OFF'),
      ('H', 'Holiday', 'HOLIDAY'),
      if (!compact) ('I', 'Incomplete', 'INCOMPLETE'),
      if (!compact) ('PR', 'Pending review', 'PENDING_REVIEW'),
    ];
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final i in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(color: registerColor(p, i.$3).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(5)),
                child: Text(i.$1, style: TextStyle(fontSize: 10, height: 1.5, fontWeight: FontWeight.w800, color: registerColor(p, i.$3))),
              ),
              const SizedBox(width: 4),
              Text(tr(i.$2), style: context.tt.labelSmall!.copyWith(color: p.textMuted, fontWeight: FontWeight.w600)),
            ],
          ),
        if (!compact)
          Text('* ${tr('manual entry')}', style: context.tt.labelSmall!.copyWith(color: p.textMuted, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
