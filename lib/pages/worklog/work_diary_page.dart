import 'package:my_office_hrms/widgets/fit_text.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../widgets/attachments.dart';
import '../../widgets/approval_stepper.dart';
import '../../widgets/filter_sheet.dart';
import '../../widgets/common_widgets.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/worklog_model.dart';
import '../../services/worklog_service.dart';
import 'worklog_form_page.dart';

StatusKind workStatusKind(String status) {
  switch (status) {
    case 'APPROVED':
      return StatusKind.success;
    case 'SUBMITTED':
      return StatusKind.warning;
    case 'RETURNED':
      return StatusKind.danger;
    default:
      return StatusKind.neutral; // DRAFT
  }
}

String workStatusLabel(String status) {
  switch (status) {
    case 'APPROVED':
      return 'Verified';
    case 'SUBMITTED':
      return 'Submitted';
    case 'RETURNED':
      return 'Returned';
    default:
      return 'Draft';
  }
}

/// Submit, withdraw or delete one entry (asks first where it matters).
/// Returns true when something changed on the server.
Future<bool> runWorkAction(BuildContext context, WorkEntry e, String action) async {
  if (action == 'delete') {
    final ok = await showConfirmDialog(
      context,
      title: tr('Delete this entry?'),
      message: tr('"{0}" and its files will be removed.', [e.title]),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !context.mounted) return false;
  } else if (action == 'withdraw') {
    final ok = await showConfirmDialog(
      context,
      title: tr('Withdraw this entry?'),
      message: tr('It goes back to draft so you can change it, then submit it again.'),
      confirmLabel: tr('Withdraw'),
    );
    if (!ok || !context.mounted) return false;
  }
  final svc = WorklogService.instance;
  final ApiResult<dynamic> r = switch (action) {
    'submit' => await svc.submit(e.id),
    'withdraw' => await svc.withdraw(e.id),
    _ => await svc.delete(e.id),
  };
  if (!context.mounted) return r.ok;
  showAppSnack(context, r.message, error: !r.ok);
  if (r.ok) DataRefresh.instance.bump();
  return r.ok;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _monday(DateTime d) => _day(d).subtract(Duration(days: d.weekday - 1));

String _hoursLabel(int minutes) {
  if (minutes <= 0) return '0h';
  final h = minutes / 60;
  return h == h.roundToDouble() ? '${h.toStringAsFixed(0)}h' : '${h.toStringAsFixed(1)}h';
}

// =============================================================================
// My work diary
// =============================================================================

class WorkDiaryPage extends StatefulWidget {
  const WorkDiaryPage({super.key});

  @override
  State<WorkDiaryPage> createState() => _WorkDiaryPageState();
}

class _WorkDiaryPageState extends State<WorkDiaryPage> {
  late DateTime _selected = _day(DateTime.now());
  late DateTime _weekStart = _monday(DateTime.now());
  int _epoch = 0;
  bool _busy = false;

  DateTime get _today => _day(DateTime.now());
  bool get _isThisWeek => _weekStart == _monday(_today);

  void _moveWeek(int delta) {
    final next = _weekStart.add(Duration(days: 7 * delta));
    if (next.isAfter(_today)) return;
    setState(() {
      _weekStart = next;
      // Keep the same weekday selected, but never a future day.
      var d = next.add(Duration(days: _selected.weekday - 1));
      if (d.isAfter(_today)) d = _today;
      _selected = d;
    });
  }

  void _reload() => setState(() => _epoch++);

  Future<void> _add() async {
    final msg = await pushPage<String>(context, WorkEntryFormPage(initialDate: _selected));
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      DataRefresh.instance.bump();
      _reload();
    }
  }

  Future<void> _edit(WorkEntry e) async {
    final msg = await pushPage<String>(context, WorkEntryFormPage(entry: e));
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      DataRefresh.instance.bump();
      _reload();
    }
  }

  Future<void> _open(WorkEntry e) async {
    final changed = await pushPage<bool>(context, WorkEntryDetailPage(entryId: e.id));
    if (changed == true && mounted) _reload();
  }

  Future<void> _act(WorkEntry e, String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final changed = await runWorkAction(context, e, action);
    if (!mounted) return;
    setState(() => _busy = false);
    if (changed) _reload();
  }

  Future<void> _submitDay(List<WorkEntry> entries) async {
    final n = entries.length;
    final ok = await showConfirmDialog(
      context,
      title: tr('Submit {0}?', [Fmt.date(_selected)]),
      message: n == 1
          ? 'Your entry for this day will be sent for verification.'
          : 'All $n draft and returned entries for this day will be sent for verification. If one is incomplete, none are sent.',
      confirmLabel: tr('Submit day'),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final r = await WorklogService.instance.submitDay(Fmt.ymd(_selected));
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      showAppSnack(context, r.message);
      DataRefresh.instance.bump();
      _reload();
      return;
    }
    // errors.entries = {"<id>": {field: [messages]}}: say what each entry misses.
    final lines = <String>[];
    final per = Json.map(r.errors['entries']);
    per.forEach((id, v) {
      final entry = entries.where((e) => '${e.id}' == id).firstOrNull;
      final msg = Json.map(v).values.map((x) => x is List ? x.join(' ') : '$x').join(' ');
      lines.add('${entry?.title ?? 'Entry $id'}: $msg');
    });
    await showAppSheet<void>(
      context,
      title: tr('Could not submit the day'),
      subtitle: r.message,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (lines.isEmpty) ApiBanner.result(r) else for (final l in lines) Padding(padding: const EdgeInsets.only(bottom: 8), child: ApiBanner(message: l)),
          const SizedBox(height: 8),
          GradientButton(label: 'OK', height: 48, onPressed: () => Navigator.of(ctx).pop()),
        ],
      ),
    );
  }

  // ----------------------------------------------------------- period & filter

  FilterValue _filter = const FilterValue();

  /// The dates shown: a custom range, a quick period from the filter, or the
  /// week on screen.
  (DateTime, DateTime) get _period {
    final r = _filter.range;
    if (r != null) return (_day(r.start), _day(r.end).isAfter(_today) ? _today : _day(r.end));
    switch (_filter['period']) {
      case 'month':
        return (DateTime(_today.year, _today.month), _today);
      case 'last_month':
        return (DateTime(_today.year, _today.month - 1), DateTime(_today.year, _today.month, 0));
      case '3m':
        return (DateTime(_today.year, _today.month - 2), _today);
    }
    return (_weekStart, _weekStart.add(const Duration(days: 6)));
  }

  /// Shows the week of [d] and selects it (clearing any filter).
  void _goTo(DateTime d) {
    final day = _day(d).isAfter(_today) ? _today : _day(d);
    setState(() {
      _filter = const FilterValue();
      _selected = day;
      _weekStart = _monday(day);
    });
  }

  Future<void> _jump() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _selected,
      firstDate: DateTime(_today.year - 3),
      lastDate: _today,
      helpText: tr('Go to date'),
    );
    if (d != null) _goTo(d);
  }

  Future<void> _openFilter() async {
    final v = await showFilterSheet(
      context,
      withDates: true,
      initial: _filter,
      groups: [
        FilterGroup(key: 'period', title: tr('Period'), options: [
          PickerOption(value: 'month', label: tr('This month')),
          PickerOption(value: 'last_month', label: tr('Last month')),
          PickerOption(value: '3m', label: tr('Last 3 months')),
        ]),
        FilterGroup(key: 'status', title: tr('Status'), options: [
          PickerOption(value: 'DRAFT', label: tr('Draft')),
          PickerOption(value: 'SUBMITTED', label: tr('Submitted')),
          PickerOption(value: 'APPROVED', label: tr('Verified')),
          PickerOption(value: 'RETURNED', label: tr('Returned')),
        ]),
        FilterGroup(key: 'day', title: tr('Day type'), options: [
          PickerOption(value: 'off', label: tr('Off days only')),
        ]),
      ],
    );
    if (v != null) setState(() => _filter = v);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (from, to) = _period;
    final filtering = _filter.count > 0;
    return PageScaffold(
      title: tr('Work diary'),
      actions: [
        FilterAction(count: _filter.count, onTap: _openFilter),
      ],
      floatingActionButton: _selected.isAfter(_today) || filtering
          ? null
          : GradientFab(label: tr('Add entry'), icon: Icons.add_rounded, onPressed: _busy ? null : _add),
      child: ApiLoader<List<WorkEntry>>(
        reloadKey: '${Fmt.ymd(from)}|${Fmt.ymd(to)}|${_filter.selected}|$_epoch',
        loader: () => WorklogService.instance.list(
          from: Fmt.ymd(from),
          to: Fmt.ymd(to),
          status: _filter['status'],
          offDayOnly: _filter['day'] == 'off',
        ),
        builder: (context, all, refresh) {
          final byDay = <String, List<WorkEntry>>{};
          for (final e in all) {
            byDay.putIfAbsent(e.workDateText, () => []).add(e);
          }
          int minutesOf(DateTime d) =>
              (byDay[Fmt.ymd(d)] ?? const []).fold<int>(0, (s, e) => s + e.durationMinutes);
          final periodMinutes = all.fold<int>(0, (s, e) => s + e.durationMinutes);
          final dayEntries = [...(byDay[Fmt.ymd(_selected)] ?? const <WorkEntry>[])]
            ..sort((a, b) => a.startTime.compareTo(b.startTime));
          final submittable = dayEntries.where((e) => e.actions.canSubmit).toList();
          final summary = '${_hoursLabel(periodMinutes)} ${tr('logged')} · ${all.length} ${all.length == 1 ? tr('entry') : tr('entries')}';
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            children: [
              if (filtering)
                _FilterBar(
                  period: '${Fmt.dayMonth(from)} – ${Fmt.dayMonth(to)}',
                  summary: summary,
                  chips: [
                    if (_filter.range == null && _filter['period'] == null) tr('Week'),
                    if (_filter['period'] == 'month') tr('This month'),
                    if (_filter['period'] == 'last_month') tr('Last month'),
                    if (_filter['period'] == '3m') tr('Last 3 months'),
                    if (_filter.range != null) tr('Custom dates'),
                    if (_filter['status'] != null) _statusLabel(_filter['status']!),
                    if (_filter['day'] == 'off') tr('Off days only'),
                  ],
                  onEdit: _openFilter,
                  onClear: () => setState(() => _filter = const FilterValue()),
                )
              else ...[
                // ---- week navigation: arrows, the week, and a calendar button beside it
                Row(
                  children: [
                    AppIconButton(icon: Icons.chevron_left_rounded, size: 40, tooltip: tr('Previous week'), onTap: () => _moveWeek(-1)),
                    Expanded(
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: FitText(
                                  _isThisWeek ? tr('This week') : '${Fmt.dayMonth(from)} – ${Fmt.dayMonth(to)}',
                                  textAlign: TextAlign.center,
                                  style: context.tt.titleMedium,
                                ),
                              ),
                              const SizedBox(width: 6),
                              AppIconButton(
                                key: const ValueKey('diary-pick-date'),
                                icon: Icons.event_rounded,
                                size: 32,
                                tooltip: tr('Go to date'),
                                onTap: _jump,
                              ),
                            ],
                          ),
                          Text(summary, textAlign: TextAlign.center, style: context.tt.bodySmall),
                        ],
                      ),
                    ),
                    Opacity(
                      opacity: _isThisWeek ? 0.35 : 1,
                      child: AppIconButton(icon: Icons.chevron_right_rounded, size: 40, tooltip: tr('Next week'), onTap: _isThisWeek ? null : () => _moveWeek(1)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // ---- week strip
                Row(
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: Builder(builder: (context) {
                          final d = _weekStart.add(Duration(days: i));
                          return _DayCell(
                            date: d,
                            minutes: minutesOf(d),
                            selected: !filtering && d == _selected,
                            isToday: d == _today,
                            disabled: d.isAfter(_today),
                            onTap: () {
                              if (filtering) _filter = const FilterValue();
                              setState(() => _selected = d);
                            },
                          );
                        }),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              if (filtering)
                _FilteredList(entries: all, onOpen: _open, onClear: () => setState(() => _filter = const FilterValue()))
              else ...[
                // ---- selected day, written like a notebook page
                FadeSlideIn(
                  key: ValueKey(Fmt.ymd(_selected)),
                  child: _NotebookPage(
                    date: _selected,
                    future: _selected.isAfter(_today),
                    entries: dayEntries,
                    busy: _busy,
                    onAdd: _busy ? null : _add,
                    onOpen: _open,
                    onEdit: _edit,
                    onAct: _act,
                  ),
                ),
                if (submittable.isNotEmpty || _busy) ...[
                  const SizedBox(height: 14),
                  GradientButton(
                    label: tr('Submit day'),
                    icon: Icons.send_rounded,
                    height: 48,
                    loading: _busy,
                    onPressed: _busy ? null : () => _submitDay(submittable),
                  ),
                ],
                const SizedBox(height: 12),
                if (dayEntries.any((e) => e.offDay))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      tr('Off day: a weekly off, holiday or absent day. Your approver sees this tag.'),
                      style: context.tt.bodySmall?.copyWith(color: p.textMuted),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

String _statusLabel(String s) => switch (s) {
      'DRAFT' => tr('Draft'),
      'SUBMITTED' => tr('Submitted'),
      'APPROVED' => tr('Verified'),
      'RETURNED' => tr('Returned'),
      _ => s,
    };

/// What the list is showing while a filter is on: the dates, the active
/// filters as chips, the total, and Edit / Clear.
class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.period, required this.summary, required this.chips, required this.onEdit, required this.onClear});
  final String period;
  final String summary;
  final List<String> chips;
  final VoidCallback onEdit;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.date_range_rounded, size: 18, color: p.primary),
              const SizedBox(width: 8),
              Expanded(child: FitText(period, style: context.tt.titleSmall!.copyWith(fontWeight: FontWeight.w800))),
              TextButton(onPressed: onEdit, child: Text(tr('Edit'))),
              TextButton(onPressed: onClear, child: Text(tr('Clear'))),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in chips)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: p.primarySoft,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: p.primary.withValues(alpha: 0.3)),
                  ),
                  child: Text(c, style: context.tt.labelSmall!.copyWith(color: p.primary, fontWeight: FontWeight.w700)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(summary, style: context.tt.bodySmall),
        ],
      ),
    );
  }
}

/// Entries that match the filter in the chosen period, by day.
class _FilteredList extends StatelessWidget {
  const _FilteredList({required this.entries, required this.onOpen, required this.onClear});
  final List<WorkEntry> entries;
  final ValueChanged<WorkEntry> onOpen;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (entries.isEmpty) {
      return Column(
        children: [
          EmptyState(icon: Icons.filter_alt_off_outlined, title: tr('Nothing matches'), message: tr('Try another status or period.')),
          SoftButton(label: tr('Clear filters'), icon: Icons.close_rounded, expanded: false, height: 40, onPressed: onClear),
        ],
      );
    }
    final sorted = [...entries]..sort((a, b) {
        final c = b.workDateText.compareTo(a.workDateText);
        return c != 0 ? c : a.startTime.compareTo(b.startTime);
      });
    String? lastDay;
    final children = <Widget>[];
    for (final e in sorted) {
      if (e.workDateText != lastDay) {
        lastDay = e.workDateText;
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
          child: Text(
            e.workDate == null ? e.workDateText : '${Fmt.weekdayShort(e.workDate!)}, ${Fmt.date(e.workDate)}',
            style: context.tt.labelLarge!.copyWith(color: p.textMuted, fontWeight: FontWeight.w700),
          ),
        ));
      }
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GlassCard(
          onTap: () => onOpen(e),
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                    const SizedBox(height: 2),
                    Text(_hoursLabel(e.durationMinutes), style: context.tt.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: FittedBox(fit: BoxFit.scaleDown, child: StatusChip(status: e.status, label: e.statusDisplay, dense: true)),
              ),
            ],
          ),
        ),
      ));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...children,
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.minutes,
    required this.selected,
    required this.isToday,
    required this.disabled,
    required this.onTap,
  });

  final DateTime date;
  final int minutes;
  final bool selected;
  final bool isToday;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fg = selected ? p.primary : (disabled ? p.textMuted.withValues(alpha: 0.5) : p.textPrimary);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Pressable(
        onTap: disabled ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.primarySoft : p.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? p.primary.withValues(alpha: 0.6) : (isToday ? p.primary.withValues(alpha: 0.4) : p.hairline),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(Fmt.weekdayShort(date).substring(0, 1), style: context.tt.labelSmall?.copyWith(color: fg)),
              const SizedBox(height: 4),
              Text('${date.day}', style: context.tt.titleMedium?.copyWith(color: fg)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  minutes > 0 ? _hoursLabel(minutes) : '–',
                  maxLines: 1,
                  style: context.tt.labelSmall?.copyWith(
                    color: selected ? p.primary : (minutes > 0 ? p.success : p.textMuted),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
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

// =============================================================================
// Notebook page
// =============================================================================

/// Height of one ruled line. Every block on the page is a multiple of it, so the
/// text sits on the lines.
const double _line = 32;

const _serif = TextStyle(fontFamily: 'serif', fontFamilyFallback: ['Georgia', 'Times New Roman']);

StrutStyle _strut(double size) => StrutStyle(fontSize: size, height: _line / size, forceStrutHeight: true);

/// Ruled paper with a margin line and binding holes.
class _PaperPainter extends CustomPainter {
  const _PaperPainter({required this.line, required this.margin, required this.hole, required this.holeFill});
  final Color line;
  final Color margin;
  final Color hole;
  final Color holeFill;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (double y = _line; y < size.height; y += _line) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
    final marginPaint = Paint()
      ..color = margin
      ..strokeWidth = 1.2;
    canvas.drawLine(const Offset(56, 0), Offset(56, size.height), marginPaint);
    canvas.drawLine(const Offset(59, 0), Offset(59, size.height), marginPaint..strokeWidth = 0.6);
    final fill = Paint()..color = holeFill;
    final ring = Paint()
      ..color = hole
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (double y = _line * 1.5; y < size.height - _line * 0.5; y += _line * 3) {
      canvas.drawCircle(Offset(10, y), 4.5, fill);
      canvas.drawCircle(Offset(10, y), 4.5, ring);
    }
  }

  @override
  bool shouldRepaint(_PaperPainter old) =>
      old.line != line || old.margin != margin || old.hole != hole || old.holeFill != holeFill;
}

class _NotebookPage extends StatelessWidget {
  const _NotebookPage({
    required this.date,
    required this.future,
    required this.entries,
    required this.busy,
    required this.onAdd,
    required this.onOpen,
    required this.onEdit,
    required this.onAct,
  });

  final DateTime date;
  final bool future;
  final List<WorkEntry> entries;
  final bool busy;
  final VoidCallback? onAdd;
  final ValueChanged<WorkEntry> onOpen;
  final ValueChanged<WorkEntry> onEdit;
  final void Function(WorkEntry entry, String action) onAct;

  String _summary() {
    int count(String s) => entries.where((e) => e.status == s).length;
    final parts = <String>[
      if (count('DRAFT') > 0) '${count('DRAFT')} draft',
      if (count('SUBMITTED') > 0) '${count('SUBMITTED')} submitted',
      if (count('APPROVED') > 0) '${count('APPROVED')} verified',
      if (count('RETURNED') > 0) '${count('RETURNED')} returned',
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final minutes = entries.fold<int>(0, (s, e) => s + e.durationMinutes);
    final paper = p.isDark ? Color.alphaBlend(p.warning.withValues(alpha: 0.04), p.surface) : const Color(0xFFFFFDF6);
    return ClipRRect(
      borderRadius: const BorderRadius.horizontal(left: Radius.circular(8), right: Radius.circular(18)),
      child: Container(
        decoration: BoxDecoration(
          color: paper,
          border: Border.all(color: p.glassBorder),
          borderRadius: const BorderRadius.horizontal(left: Radius.circular(8), right: Radius.circular(18)),
        ),
        child: CustomPaint(
          painter: _PaperPainter(
            line: p.isDark ? p.hairline : const Color(0xFFDCE6F2),
            margin: p.danger.withValues(alpha: 0.45),
            hole: p.textMuted.withValues(alpha: 0.55),
            holeFill: p.bgTop,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _line * 11),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 0, 14, _line),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ---- page heading (two lines)
                  Padding(
                    padding: const EdgeInsets.only(left: 68),
                    child: Row(
                      children: [
                        Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(Fmt.weekdayShort(date).toUpperCase(), strutStyle: _strut(11), style: _serif.copyWith(fontSize: 11, letterSpacing: 1.6, color: p.textMuted)),
                        Text(Fmt.date(date), strutStyle: _strut(20), style: _serif.copyWith(fontSize: 20, fontWeight: FontWeight.w700, color: p.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                        ),
                        if (entries.isNotEmpty)
                          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: _PageStamp(submitted: entries.every((e) => e.status != 'DRAFT' && e.status != 'RETURNED')))),
                      ],
                    ),
                  ),
                  // ---- entries
                  for (final e in entries)
                    _NotebookEntry(
                      entry: e,
                      disabled: busy,
                      onOpen: () => onOpen(e),
                      onEdit: () => onEdit(e),
                      onAct: (a) => onAct(e, a),
                    ),
                  // ---- empty line to write on
                  if (future)
                    Padding(
                      padding: const EdgeInsets.only(left: 68),
                      child: Text(tr('This day has not come yet.'), strutStyle: _strut(14), style: _serif.copyWith(fontSize: 14, fontStyle: FontStyle.italic, color: p.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                    )
                  else
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onAdd,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 68),
                        child: Row(
                          children: [
                            Icon(Icons.add_rounded, size: 17, color: p.primary),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                entries.isEmpty ? 'Nothing written yet. Tap to add…' : 'Tap to add another line…',
                                strutStyle: _strut(14),
                                style: _serif.copyWith(fontSize: 14, fontStyle: FontStyle.italic, color: p.textMuted),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  // ---- totals
                  if (entries.isNotEmpty) ...[
                    const SizedBox(height: _line),
                    Padding(
                      padding: const EdgeInsets.only(left: 68),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(_summary(), strutStyle: _strut(12), style: _serif.copyWith(fontSize: 12, color: p.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FitText(
                            'Total  ${_hoursLabel(minutes)}',
                            strutStyle: _strut(14),
                            style: _serif.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: p.textPrimary),
                            maxLines: 1,
                          ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One entry written on the page: time, title, details, and an ink stamp for its status.
class _NotebookEntry extends StatelessWidget {
  const _NotebookEntry({
    required this.entry,
    required this.disabled,
    required this.onOpen,
    required this.onEdit,
    required this.onAct,
  });

  final WorkEntry entry;
  final bool disabled;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final ValueChanged<String> onAct;

  Color _ink(AppPalette p) {
    switch (entry.status) {
      case 'APPROVED':
        return p.success;
      case 'SUBMITTED':
        return p.warning;
      case 'RETURNED':
        return p.danger;
      default:
        return p.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final e = entry;
    final a = e.actions;
    final ink = _ink(p);
    final project = [e.projectName, if (e.taskTitle.isNotEmpty) e.taskTitle].where((x) => x.isNotEmpty).join(' › ');
    final detailParts = [
      if (project.isNotEmpty) project,
      if (e.category != null) e.category!.name,
      if (e.offDay) 'off day',
    ];
    final detail = detailParts.isEmpty ? '${e.startTime.length >= 5 ? e.startTime.substring(0, 5) : e.startTime} – ${e.endTime.length >= 5 ? e.endTime.substring(0, 5) : e.endTime}' : detailParts.join(' · ');
    final start = e.startTime.length >= 5 ? e.startTime.substring(0, 5) : e.startTime;

    Widget act(String label, Color color, VoidCallback? onTap) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(right: 18),
          child: Text(label, strutStyle: _strut(12), style: context.tt.labelMedium?.copyWith(color: onTap == null ? p.textMuted : color, fontWeight: FontWeight.w700)),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 68,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 19),
                      child: Text(start, strutStyle: _strut(11.5), style: context.tt.labelSmall?.copyWith(color: p.danger.withValues(alpha: 0.8), fontSize: 11.5, letterSpacing: 0, fontWeight: FontWeight.w700)),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      e.title,
                      strutStyle: _strut(15),
                      style: _serif.copyWith(fontSize: 15, color: p.textPrimary),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 46,
                    child: Text(
                      _hoursLabel(e.durationMinutes),
                      textAlign: TextAlign.right,
                      strutStyle: _strut(13),
                      style: _serif.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: p.textPrimary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: _line,
                    child: Center(
                      child: Transform.rotate(
                        angle: -0.07,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            border: Border.all(color: ink, width: 1.3),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            workStatusLabel(e.status).toUpperCase(),
                            style: TextStyle(color: ink, fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 68),
                child: Text(detail, strutStyle: _strut(12), style: _serif.copyWith(fontSize: 12, color: p.textSecondary), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if (e.isReturned && e.reviewComment.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 68),
                  child: Text(
                    tr('Returned: {0}', [e.reviewComment]),
                    strutStyle: _strut(12),
                    style: _serif.copyWith(fontSize: 12, fontStyle: FontStyle.italic, color: p.danger),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
        if (a.canEdit || a.canSubmit || a.canWithdraw || a.canDelete)
          Padding(
            padding: const EdgeInsets.only(left: 68),
            child: Wrap(
              children: [
                if (a.canEdit) act('Edit', p.primary, disabled ? null : onEdit),
                if (a.canSubmit) act('Submit', p.success, disabled ? null : () => onAct('submit')),
                if (a.canWithdraw) act('Withdraw', p.warning, disabled ? null : () => onAct('withdraw')),
                if (a.canDelete) act('Delete', p.danger, disabled ? null : () => onAct('delete')),
              ],
            ),
          ),
      ],
    );
  }
}

/// Rubber stamp in the page corner: DRAFT until the day is submitted.
class _PageStamp extends StatelessWidget {
  const _PageStamp({required this.submitted});
  final bool submitted;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = submitted ? p.success : p.danger;
    return Transform.rotate(
      angle: -0.12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          border: Border.all(color: c.withValues(alpha: 0.75), width: 2),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          submitted ? tr('SUBMITTED') : tr('DRAFT'),
          style: TextStyle(color: c.withValues(alpha: 0.8), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.6),
        ),
      ),
    );
  }
}

// =============================================================================
// Entry detail
// =============================================================================

class WorkEntryDetailPage extends StatefulWidget {
  const WorkEntryDetailPage({super.key, required this.entryId});
  final int entryId;

  @override
  State<WorkEntryDetailPage> createState() => _WorkEntryDetailPageState();
}

class _WorkEntryDetailPageState extends State<WorkEntryDetailPage> {
  int _epoch = 0;
  bool _changed = false;
  bool _busy = false;

  Future<void> _edit(WorkEntry e) async {
    final msg = await pushPage<String>(context, WorkEntryFormPage(entry: e));
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      DataRefresh.instance.bump();
      setState(() {
        _changed = true;
        _epoch++;
      });
    }
  }

  Future<void> _act(WorkEntry e, String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await runWorkAction(context, e, action);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    if (action == 'delete') {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _changed = true;
        _epoch++;
      });
    }
  }

  Future<void> _openMap(WorkEntry e) async {
    final lat = e.latitude, lng = e.longitude;
    if (lat == null || lng == null) return;
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && mounted) showAppSnack(context, 'Could not open the map.', error: true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: PageScaffold(
        title: tr('Work entry'),
        child: ApiLoader<WorkEntryDetail>(
          reloadKey: _epoch,
          loader: () => WorklogService.instance.detail(widget.entryId),
          builder: (context, e, refresh) {
            final a = e.actions;
            final project = e.projectName.isEmpty ? '—' : (e.projectCode.isEmpty ? e.projectName : '${e.projectName} (${e.projectCode})');
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                if (e.isReturned && e.reviewComment.isNotEmpty) ...[
                  ApiBanner(message: 'Returned${e.reviewedByName == null ? '' : ' by ${e.reviewedByName}'}: ${e.reviewComment}'),
                  const SizedBox(height: 12),
                ],
                GlassCard(
                  radius: AppRadius.xl,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('${e.workDate == null ? e.workDateText : '${Fmt.weekdayShort(e.workDate!)}, ${Fmt.date(e.workDate)}'}', style: context.tt.labelMedium)),
                          StatusChip(status: e.status, label: workStatusLabel(e.status), kind: workStatusKind(e.status)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(e.title, style: context.tt.titleLarge),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _stat(context, Icons.schedule_rounded, 'Time', e.timeRange, p.primary),
                          const SizedBox(width: 10),
                          _stat(context, Icons.timer_rounded, 'Hours', Fmt.minutes(e.durationMinutes), p.success),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Divider(color: p.glassBorder, height: 1),
                      InfoRow(label: tr('Category'), value: e.category?.name ?? '—', icon: Icons.category_rounded),
                      InfoRow(label: tr('Project'), value: project, icon: Icons.folder_copy_rounded),
                      if (e.taskTitle.isNotEmpty) InfoRow(label: tr('Task'), value: e.taskTitle, icon: Icons.task_alt_rounded),
                      if (e.offDay) InfoRow(label: tr('Day type'), value: 'Off day (weekly off, holiday or absent)', icon: Icons.weekend_rounded),
                      if (e.submittedAt != null) InfoRow(label: tr('Submitted'), value: Fmt.dateTime(e.submittedAt), icon: Icons.send_rounded),
                      if (e.isApproved && e.reviewedByName != null)
                        InfoRow(label: tr('Verified by'), value: e.reviewedByName, icon: Icons.verified_rounded, valueColor: p.success),
                    ],
                  ),
                ),
                if (e.description.isNotEmpty) ...[
                  SectionHeader(title: tr('Description')),
                  GlassCard(child: Text(e.description, style: context.tt.bodyLarge)),
                ],
                if (e.hasLocation) ...[
                  SectionHeader(title: tr('Location')),
                  GlassCard(
                    onTap: () => _openMap(e),
                    child: Row(
                      children: [
                        Icon(Icons.place_rounded, color: p.danger),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (e.locationAddress.isNotEmpty) Text(e.locationAddress, style: context.tt.titleSmall),
                              Text('${e.latitude?.toStringAsFixed(5)}, ${e.longitude?.toStringAsFixed(5)}', style: context.tt.bodySmall),
                            ],
                          ),
                        ),
                        Icon(Icons.open_in_new_rounded, size: 18, color: p.textMuted),
                      ],
                    ),
                  ),
                ],
                if (e.files.isNotEmpty) ...[
                  SectionHeader(title: tr('Files')),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [for (final f in e.files) RemoteAttachment(title: '${f.name}  ·  ${f.sizeLabel}', url: f.url, isImage: f.isImage)],
                  ),
                ],
                ApprovalStepper(record: e.raw, padding: const EdgeInsets.only(top: 14)),
                if (e.history.isNotEmpty) ...[
                  SectionHeader(title: tr('History')),
                  GlassCard(
                    child: Column(
                      children: [
                        for (var i = 0; i < e.history.length; i++)
                          _HistoryRow(item: e.history[i], last: i == e.history.length - 1),
                      ],
                    ),
                  ),
                ],
                if (a.canEdit || a.canSubmit || a.canWithdraw || a.canDelete) ...[
                  const SizedBox(height: 18),
                  if (a.canSubmit) GradientButton(label: tr('Submit for verification'), icon: Icons.send_rounded, loading: _busy, onPressed: _busy ? null : () => _act(e, 'submit')),
                  if (a.canSubmit) const SizedBox(height: 10),
                  if (a.canEdit) SoftButton(label: tr('Edit'), icon: Icons.edit_rounded, onPressed: _busy ? null : () => _edit(e)),
                  if (a.canEdit) const SizedBox(height: 10),
                  if (a.canWithdraw) SoftButton(label: tr('Withdraw to draft'), icon: Icons.undo_rounded, onPressed: _busy ? null : () => _act(e, 'withdraw')),
                  if (a.canWithdraw) const SizedBox(height: 10),
                  if (a.canDelete) SoftButton(label: tr('Delete'), icon: Icons.delete_outline_rounded, danger: true, onPressed: _busy ? null : () => _act(e, 'delete')),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stat(BuildContext context, IconData icon, String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.tt.labelSmall),
                  FitText(value, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.item, required this.last});
  final WorkHistoryItem item;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final to = item.toStatus.toUpperCase();
    final color = workStatusKind(to) == StatusKind.success
        ? p.success
        : (workStatusKind(to) == StatusKind.danger ? p.danger : (workStatusKind(to) == StatusKind.warning ? p.warning : p.textMuted));
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                if (!last) Expanded(child: Container(width: 2, color: p.glassBorder)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Fmt.humanize(item.action) + (item.toStatus.isEmpty || item.fromStatus == item.toStatus ? '' : '  →  ${workStatusLabel(to)}'),
                    style: context.tt.titleSmall,
                  ),
                  Text(
                    [if (item.byName.isNotEmpty) item.byName, if (item.at != null) Fmt.dateTime(item.at)].join(' · '),
                    style: context.tt.bodySmall,
                  ),
                  if (item.comment.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(item.comment, style: context.tt.bodyMedium)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
