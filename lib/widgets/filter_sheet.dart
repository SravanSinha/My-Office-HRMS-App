import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'common_widgets.dart';

/// One group of choices in the filter sheet ("Status", "Type", ...).
class FilterGroup {
  const FilterGroup({required this.key, required this.title, required this.options});
  final String key;
  final String title;
  final List<PickerOption<String>> options;
}

/// What the person picked. A missing key means "All".
class FilterValue {
  const FilterValue({this.selected = const {}, this.range});
  final Map<String, String> selected;
  final DateTimeRange? range;

  int get count => selected.length + (range == null ? 0 : 1);
  String? operator [](String key) => selected[key];

  bool matchesDate(DateTime? d) {
    final r = range;
    if (r == null) return true;
    if (d == null) return false;
    final day = DateTime(d.year, d.month, d.day);
    return !day.isBefore(DateTime(r.start.year, r.start.month, r.start.day)) &&
        !day.isAfter(DateTime(r.end.year, r.end.month, r.end.day));
  }
}

/// Opens the shared filter sheet: chip groups, an optional date range and
/// Reset / Apply. Returns null when dismissed.
Future<FilterValue?> showFilterSheet(
  BuildContext context, {
  required List<FilterGroup> groups,
  FilterValue initial = const FilterValue(),
  bool withDates = true,
}) {
  return showAppSheet<FilterValue>(
    context,
    title: tr('Filters'),
    builder: (_) => _FilterBody(groups: groups, initial: initial, withDates: withDates),
  );
}

class _FilterBody extends StatefulWidget {
  const _FilterBody({required this.groups, required this.initial, required this.withDates});
  final List<FilterGroup> groups;
  final FilterValue initial;
  final bool withDates;

  @override
  State<_FilterBody> createState() => _FilterBodyState();
}

class _FilterBodyState extends State<_FilterBody> {
  late final Map<String, String> _sel = {...widget.initial.selected};
  late DateTimeRange? _range = widget.initial.range;

  int get _count => _sel.length + (_range == null ? 0 : 1);

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _range,
    );
    if (r != null) setState(() => _range = r);
  }

  void _preset(int days) {
    final now = DateTime.now();
    setState(() => _range = DateTimeRange(start: now.subtract(Duration(days: days)), end: now));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget chip(String label, bool on, VoidCallback onTap) => GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: on ? p.primarySoft : p.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: on ? p.primary.withValues(alpha: 0.45) : p.hairline),
            ),
            child: Text(
              label,
              style: context.tt.labelLarge!.copyWith(color: on ? p.primary : p.textSecondary, fontWeight: on ? FontWeight.w700 : FontWeight.w600),
            ),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final g in widget.groups) ...[
          Text(tr(g.title), style: context.tt.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              chip(tr('All'), _sel[g.key] == null, () => setState(() => _sel.remove(g.key))),
              for (final o in g.options) chip(tr(o.label), _sel[g.key] == o.value, () => setState(() => _sel[g.key] = o.value)),
            ],
          ),
          const SizedBox(height: 20),
        ],
        if (widget.withDates) ...[
          Text(tr('Date range'), style: context.tt.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              chip(tr('Any time'), _range == null, () => setState(() => _range = null)),
              chip(tr('Last 30 days'), false, () => _preset(30)),
              chip(tr('Last 90 days'), false, () => _preset(90)),
            ],
          ),
          const SizedBox(height: 10),
          GlassCard(
            onTap: _pickRange,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(Icons.date_range_rounded, color: p.primary, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _range == null ? tr('Pick dates') : '${Fmt.date(_range!.start)}  –  ${Fmt.date(_range!.end)}',
                    style: context.tt.bodyMedium,
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: p.textMuted),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        Row(
          children: [
            Expanded(
              child: SoftButton(
                label: tr('Reset'),
                onPressed: () => setState(() {
                  _sel.clear();
                  _range = null;
                }),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: GradientButton(
                label: _count == 0 ? tr('Apply') : '${tr('Apply')} ($_count)',
                onPressed: () => Navigator.of(context).pop(FilterValue(selected: {..._sel}, range: _range)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Header action that opens the filter sheet; shows how many filters are on.
class FilterAction extends StatelessWidget {
  const FilterAction({super.key, required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onBrand = HeaderScope.maybeOf(context)?.onBrand ?? false;
    return HeaderIconButton(onBrand: onBrand, icon: Icons.tune_rounded, tooltip: tr('Filters'), badge: count, onTap: onTap);
  }
}
