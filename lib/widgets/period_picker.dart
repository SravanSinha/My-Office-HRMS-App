import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'common_widgets.dart';

/// A year and an optional month (null = all months of the year).
class PeriodPick {
  const PeriodPick(this.year, [this.month]);
  final int year;
  final int? month;

  DateTime get firstDay => DateTime(year, month ?? 1);

  @override
  bool operator ==(Object other) => other is PeriodPick && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);
}

/// "Dec 2026": short enough to stay on one line everywhere.
String shortMonthYear(DateTime d) => '${tr(Fmt.monthShort(d.month))} ${d.year}';

/// The one month picker used by payslips, attendance and holidays:
/// a segmented row of years, then a 4 x 3 grid of months.
///
/// * [years]: the years to offer, oldest first.
/// * [yearCounts]: optional count per year, shown under the year with [countLabel]
///   ("8 slips"); a year with 0 is faded but can still be chosen.
/// * [enabled]: months that can be picked (others are faded).
/// * [marked]: months that get a small dot (for example, a payslip exists).
/// * [allowAllMonths]: shows "All months", which returns a [PeriodPick] with no month.
Future<PeriodPick?> showPeriodPicker(
  BuildContext context, {
  required PeriodPick initial,
  required List<int> years,
  Map<int, int> yearCounts = const {},
  String countLabel = '',
  bool Function(int year, int month)? enabled,
  bool Function(int year, int month)? marked,
  bool allowAllMonths = false,
}) {
  return showAppSheet<PeriodPick>(
    context,
    title: tr('Select period'),
    builder: (ctx) => _PeriodBody(
      initial: initial,
      years: years,
      yearCounts: yearCounts,
      countLabel: countLabel,
      enabled: enabled,
      marked: marked,
      allowAllMonths: allowAllMonths,
    ),
  );
}

class _PeriodBody extends StatefulWidget {
  const _PeriodBody({
    required this.initial,
    required this.years,
    required this.yearCounts,
    required this.countLabel,
    required this.enabled,
    required this.marked,
    required this.allowAllMonths,
  });
  final PeriodPick initial;
  final List<int> years;
  final Map<int, int> yearCounts;
  final String countLabel;
  final bool Function(int year, int month)? enabled;
  final bool Function(int year, int month)? marked;
  final bool allowAllMonths;

  @override
  State<_PeriodBody> createState() => _PeriodBodyState();
}

class _PeriodBodyState extends State<_PeriodBody> {
  late int _year = widget.initial.year;
  late int? _month = widget.initial.month;

  bool _canPick(int m) => widget.enabled?.call(_year, m) ?? true;

  void _pickYear(int y) => setState(() {
        _year = y;
        if (_month != null && !_canPick(_month!)) _month = null;
      });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final label = context.tt.labelSmall!.copyWith(color: p.textMuted, fontWeight: FontWeight.w800, letterSpacing: 0.8);
    final applyText = _month == null
        ? (widget.allowAllMonths ? '${tr('Show')} $_year' : tr('Choose a month'))
        : '${tr('Show')} ${shortMonthYear(DateTime(_year, _month!))}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(tr('YEAR'), style: label)),
            if (widget.allowAllMonths)
              GestureDetector(
                onTap: () => setState(() => _month = null),
                child: Text(
                  tr('All months'),
                  style: context.tt.labelMedium!.copyWith(color: _month == null ? p.textMuted : p.primary, fontWeight: FontWeight.w800),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        _YearBar(
          years: widget.years,
          selected: _year,
          counts: widget.yearCounts,
          countLabel: widget.countLabel,
          onPick: _pickYear,
        ),
        const SizedBox(height: 18),
        Text(tr('MONTH'), style: label),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.55,
          children: [
            for (var m = 1; m <= 12; m++) _monthCell(context, m),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: SoftButton(label: tr('Cancel'), onPressed: () => Navigator.of(context).pop())),
            const SizedBox(width: 10),
            Expanded(
              child: GradientButton(
                label: applyText,
                height: 46,
                fontSize: 14,
                horizontalPadding: 8,
                onPressed: _month == null && !widget.allowAllMonths
                    ? null
                    : () => Navigator.of(context).pop(PeriodPick(_year, _month)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _monthCell(BuildContext context, int m) {
    final p = context.pal;
    final can = _canPick(m);
    final on = _month == m;
    final dot = widget.marked?.call(_year, m) ?? false;
    return Opacity(
      opacity: can ? 1 : 0.4,
      child: Pressable(
        onTap: can ? () => setState(() => _month = m) : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: on ? p.primarySoft : (can ? p.surface : p.ground),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? p.primary : p.hairline, width: on ? 1.5 : 1),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                tr(Fmt.monthShort(m)),
                style: context.tt.labelLarge!.copyWith(fontWeight: FontWeight.w800, color: on ? p.primary : p.textPrimary),
              ),
              const SizedBox(height: 3),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dot ? (on ? p.primary : p.success) : Colors.transparent,
                ),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}

/// Years as one segmented bar; scrolls sideways when there are many.
class _YearBar extends StatelessWidget {
  const _YearBar({
    required this.years,
    required this.selected,
    required this.counts,
    required this.countLabel,
    required this.onPick,
  });
  final List<int> years;
  final int selected;
  final Map<int, int> counts;
  final String countLabel;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final hasCounts = counts.isNotEmpty;
    Widget cell(int y) {
      final on = y == selected;
      final n = counts[y];
      final faded = hasCounts && (n ?? 0) == 0 && !on;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onPick(y),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: hasCounts ? 48 : 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? p.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? p.hairline : Colors.transparent),
            boxShadow: on ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 2))] : null,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Opacity(
            opacity: faded ? 0.45 : 1,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$y',
                  style: context.tt.titleSmall!.copyWith(fontWeight: FontWeight.w800, color: on ? p.primary : p.textSecondary),
                ),
                if (hasCounts)
                  Text(
                    countLabel.isEmpty ? '${n ?? 0}' : '${n ?? 0} ${tr(countLabel)}',
                    style: context.tt.labelSmall!.copyWith(fontSize: 10, color: on ? p.primary : p.textMuted),
                  ),
              ],
            ),
            ),
          ),
        ),
      );
    }

    final track = BoxDecoration(
      color: p.ground,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: p.hairline),
    );
    if (years.length <= 4) {
      return Container(
        padding: const EdgeInsets.all(4),
        decoration: track,
        child: Row(children: [for (final y in years) Expanded(child: cell(y))]),
      );
    }
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: track,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true, // newest years first in view
        child: Row(children: [for (final y in years) SizedBox(width: 78, child: cell(y))]),
      ),
    );
  }
}

/// Previous / month button / next, with an optional trailing widget
/// (for example the grid/list switch). The month button opens the picker.
class MonthNavBar extends StatelessWidget {
  const MonthNavBar({
    super.key,
    required this.month,
    required this.onChanged,
    this.min,
    this.max,
    this.trailing,
  });

  final DateTime month;
  final ValueChanged<DateTime> onChanged;
  final DateTime? min;
  final DateTime? max;
  final Widget? trailing;

  int _key(DateTime d) => d.year * 12 + d.month;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final canBack = min == null || _key(month) > _key(min!);
    final canNext = max == null || _key(month) < _key(max!);
    final firstYear = min?.year ?? DateTime.now().year - 4;
    final lastYear = max?.year ?? DateTime.now().year + 1;
    Widget arrow(IconData icon, bool on, int delta) => Opacity(
          opacity: on ? 1 : 0.35,
          child: AppIconButton(
            icon: icon,
            size: 36,
            onTap: on ? () => onChanged(DateTime(month.year, month.month + delta)) : null,
          ),
        );
    final button = Pressable(
      onTap: () async {
        final pick = await showPeriodPicker(
          context,
          initial: PeriodPick(month.year, month.month),
          years: [for (var y = firstYear; y <= lastYear; y++) y],
          enabled: (y, m) {
            final k = y * 12 + m;
            return (min == null || k >= _key(min!)) && (max == null || k <= _key(max!));
          },
        );
        if (pick?.month != null) onChanged(DateTime(pick!.year, pick.month!));
      },
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: p.primarySoft,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.primary.withValues(alpha: 0.35)),
        ),
        // Shrinks (never wraps or overflows) on narrow phones and large text.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.calendar_month_rounded, size: 16, color: p.primary),
              const SizedBox(width: 6),
              Text(
                shortMonthYear(month),
                maxLines: 1,
                softWrap: false,
                style: context.tt.labelLarge!.copyWith(color: p.primary, fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 2),
              Icon(Icons.expand_more_rounded, size: 18, color: p.primary),
            ],
          ),
        ),
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // The month group gives way first, so the trailing tools always fit.
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              arrow(Icons.chevron_left_rounded, canBack, -1),
              const SizedBox(width: 6),
              Flexible(child: button),
              const SizedBox(width: 6),
              arrow(Icons.chevron_right_rounded, canNext, 1),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );
  }
}
