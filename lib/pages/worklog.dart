import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../common/attachments.dart';
import '../common/approval_stepper.dart';
import '../common/common_widgets.dart';
import '../common/navigation.dart';
import '../common/theme_manager.dart';
import '../config/api_service.dart';
import '../models/worklog_model.dart';
import '../services/worklog_service.dart';
import 'worklog_form.dart';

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
      title: 'Delete this entry?',
      message: '"${e.title}" and its files will be removed.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return false;
  } else if (action == 'withdraw') {
    final ok = await showConfirmDialog(
      context,
      title: 'Withdraw this entry?',
      message: 'It goes back to draft so you can change it, then submit it again.',
      confirmLabel: 'Withdraw',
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
      title: 'Submit ${Fmt.date(_selected)}?',
      message: n == 1
          ? 'Your entry for this day will be sent for verification.'
          : 'All $n draft and returned entries for this day will be sent for verification. If one is incomplete, none are sent.',
      confirmLabel: 'Submit day',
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
      title: 'Could not submit the day',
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

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final weekEnd = _weekStart.add(const Duration(days: 6));
    return PageScaffold(
      title: 'Work diary',
      subtitle: 'Log what you worked on each day',
      floatingActionButton: _selected.isAfter(_today)
          ? null
          : GradientFab(label: 'Add work', icon: Icons.add_rounded, onPressed: _busy ? null : _add),
      child: ApiLoader<List<WorkEntry>>(
        reloadKey: '${Fmt.ymd(_weekStart)}|$_epoch',
        loader: () => WorklogService.instance.list(from: Fmt.ymd(_weekStart), to: Fmt.ymd(weekEnd)),
        builder: (context, all, refresh) {
          final byDay = <String, List<WorkEntry>>{};
          for (final e in all) {
            byDay.putIfAbsent(e.workDateText, () => []).add(e);
          }
          int minutesOf(DateTime d) =>
              (byDay[Fmt.ymd(d)] ?? const []).fold<int>(0, (s, e) => s + e.durationMinutes);
          final weekMinutes = all.fold<int>(0, (s, e) => s + e.durationMinutes);
          final dayEntries = [...(byDay[Fmt.ymd(_selected)] ?? const <WorkEntry>[])]
            ..sort((a, b) => a.startTime.compareTo(b.startTime));
          final submittable = dayEntries.where((e) => e.actions.canSubmit).toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            children: [
              // ---- week navigation
              Row(
                children: [
                  AppIconButton(icon: Icons.chevron_left_rounded, size: 40, onTap: () => _moveWeek(-1)),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          _isThisWeek ? 'This week' : '${Fmt.dayMonth(_weekStart)} – ${Fmt.dayMonth(weekEnd)}',
                          style: context.tt.titleMedium,
                        ),
                        Text('${_hoursLabel(weekMinutes)} logged', style: context.tt.bodySmall),
                      ],
                    ),
                  ),
                  Opacity(
                    opacity: _isThisWeek ? 0.35 : 1,
                    child: AppIconButton(icon: Icons.chevron_right_rounded, size: 40, onTap: _isThisWeek ? null : () => _moveWeek(1)),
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
                          selected: d == _selected,
                          isToday: d == _today,
                          disabled: d.isAfter(_today),
                          onTap: () => setState(() => _selected = d),
                        );
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              // ---- selected day
              FadeSlideIn(
                key: ValueKey(Fmt.ymd(_selected)),
                child: _DaySummary(
                  date: _selected,
                  entries: dayEntries,
                  onSubmitDay: submittable.isEmpty || _busy ? null : () => _submitDay(submittable),
                  busy: _busy,
                ),
              ),
              const SizedBox(height: 12),
              if (dayEntries.isEmpty)
                SizedBox(
                  height: 260,
                  child: EmptyState(
                    icon: Icons.edit_note_rounded,
                    title: _selected.isAfter(_today) ? 'This day has not come yet' : 'Nothing logged for this day',
                    message: _selected.isAfter(_today)
                        ? 'You can log work for today and earlier days.'
                        : 'Tap "Add work" to record what you worked on.',
                  ),
                )
              else
                for (var i = 0; i < dayEntries.length; i++)
                  FadeSlideIn(
                    delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _EntryCard(
                        entry: dayEntries[i],
                        onTap: () => _open(dayEntries[i]),
                        onEdit: () => _edit(dayEntries[i]),
                        onAct: (a) => _act(dayEntries[i], a),
                        disabled: _busy,
                      ),
                    ),
                  ),
              if (dayEntries.any((e) => e.offDay))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Off day: a weekly off, holiday or absent day. Your approver sees this tag.',
                    style: context.tt.bodySmall?.copyWith(color: p.textMuted),
                  ),
                ),
            ],
          );
        },
      ),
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
    final fg = selected ? p.onPrimary : (disabled ? p.textMuted.withValues(alpha: 0.5) : p.textPrimary);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Pressable(
        onTap: disabled ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            gradient: selected ? p.brand : null,
            color: selected ? null : p.glassFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isToday && !selected ? p.primary : p.glassBorder, width: isToday && !selected ? 1.6 : 1),
          ),
          child: Column(
            children: [
              Text(Fmt.weekdayShort(date).substring(0, 1), style: context.tt.labelSmall?.copyWith(color: fg)),
              const SizedBox(height: 4),
              Text('${date.day}', style: context.tt.titleMedium?.copyWith(color: fg)),
              const SizedBox(height: 4),
              Text(
                minutes > 0 ? _hoursLabel(minutes) : '–',
                style: context.tt.labelSmall?.copyWith(
                  color: selected ? p.onPrimary : (minutes > 0 ? p.success : p.textMuted),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({required this.date, required this.entries, required this.onSubmitDay, required this.busy});
  final DateTime date;
  final List<WorkEntry> entries;
  final VoidCallback? onSubmitDay;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final minutes = entries.fold<int>(0, (s, e) => s + e.durationMinutes);
    int count(String s) => entries.where((e) => e.status == s).length;
    final chips = <(String, int)>[
      ('DRAFT', count('DRAFT')),
      ('SUBMITTED', count('SUBMITTED')),
      ('APPROVED', count('APPROVED')),
      ('RETURNED', count('RETURNED')),
    ].where((e) => e.$2 > 0).toList();
    return GlassCard(
      radius: AppRadius.xl,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [p.primary.withValues(alpha: 0.22), p.secondary.withValues(alpha: 0.08)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${Fmt.weekdayShort(date)}, ${Fmt.date(date)}', style: context.tt.labelMedium),
                    const SizedBox(height: 4),
                    Text(minutes > 0 ? Fmt.minutes(minutes) : 'No time logged', style: context.tt.headlineSmall),
                  ],
                ),
              ),
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(15)),
                child: Icon(Icons.edit_note_rounded, color: p.primary),
              ),
            ],
          ),
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final c in chips)
                  StatusChip(status: c.$1, label: '${c.$2} ${workStatusLabel(c.$1)}', kind: workStatusKind(c.$1), dense: true),
              ],
            ),
          ],
          if (onSubmitDay != null || busy) ...[
            const SizedBox(height: 14),
            GradientButton(
              label: 'Submit day',
              icon: Icons.send_rounded,
              height: 46,
              loading: busy,
              onPressed: onSubmitDay,
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// Entry card
// =============================================================================

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.entry,
    required this.onTap,
    required this.onEdit,
    required this.onAct,
    required this.disabled,
  });

  final WorkEntry entry;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final ValueChanged<String> onAct;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final e = entry;
    final a = e.actions;
    final project = [e.projectName, if (e.taskTitle.isNotEmpty) e.taskTitle].where((x) => x.isNotEmpty).join('  ›  ');
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      borderColor: e.isReturned ? p.danger.withValues(alpha: 0.55) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (e.isReturned && e.reviewComment.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.danger.withValues(alpha: 0.35)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.reply_rounded, size: 18, color: p.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Returned${e.reviewedByName == null ? '' : ' by ${e.reviewedByName}'}', style: context.tt.labelMedium?.copyWith(color: p.danger)),
                        const SizedBox(height: 2),
                        Text(e.reviewComment, style: context.tt.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(e.title, style: context.tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              StatusChip(status: e.status, label: workStatusLabel(e.status), kind: workStatusKind(e.status), dense: true),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 15, color: p.primary),
              const SizedBox(width: 6),
              Text(e.timeRange, style: context.tt.bodyMedium),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
                child: Text(Fmt.minutes(e.durationMinutes), style: context.tt.labelMedium?.copyWith(color: p.primary)),
              ),
            ],
          ),
          if (project.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.folder_copy_rounded, size: 15, color: p.textMuted),
                const SizedBox(width: 6),
                Expanded(child: Text(project, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (e.category != null) StatusChip(status: 'CATEGORY', label: e.category!.name, kind: StatusKind.info, dense: true),
              if (e.offDay) const StatusChip(status: 'OFF_DAY', label: 'Off day', kind: StatusKind.accent, dense: true),
              if (e.files.isNotEmpty) StatusChip(status: 'FILES', label: '${e.files.length} file${e.files.length == 1 ? '' : 's'}', kind: StatusKind.neutral, dense: true),
              if (e.hasLocation) const StatusChip(status: 'LOCATION', label: 'Location', kind: StatusKind.neutral, dense: true),
            ],
          ),
          if (a.canEdit || a.canSubmit || a.canWithdraw || a.canDelete) ...[
            const SizedBox(height: 10),
            Divider(color: p.glassBorder, height: 1),
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              children: [
                if (a.canEdit) _action(context, Icons.edit_rounded, 'Edit', p.primary, disabled ? null : onEdit),
                if (a.canSubmit) _action(context, Icons.send_rounded, 'Submit', p.success, disabled ? null : () => onAct('submit')),
                if (a.canWithdraw) _action(context, Icons.undo_rounded, 'Withdraw', p.warning, disabled ? null : () => onAct('withdraw')),
                if (a.canDelete) _action(context, Icons.delete_outline_rounded, 'Delete', p.danger, disabled ? null : () => onAct('delete')),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _action(BuildContext context, IconData icon, String label, Color color, VoidCallback? onTap) {
    return TextButton.icon(
      onPressed: onTap,
      style: TextButton.styleFrom(foregroundColor: color, visualDensity: VisualDensity.compact),
      icon: Icon(icon, size: 17),
      label: Text(label),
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
        title: 'Work entry',
        subtitle: 'Details and history',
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
                      InfoRow(label: 'Category', value: e.category?.name ?? '—', icon: Icons.category_rounded),
                      InfoRow(label: 'Project', value: project, icon: Icons.folder_copy_rounded),
                      if (e.taskTitle.isNotEmpty) InfoRow(label: 'Task', value: e.taskTitle, icon: Icons.task_alt_rounded),
                      if (e.offDay) const InfoRow(label: 'Day type', value: 'Off day (weekly off, holiday or absent)', icon: Icons.weekend_rounded),
                      if (e.submittedAt != null) InfoRow(label: 'Submitted', value: Fmt.dateTime(e.submittedAt), icon: Icons.send_rounded),
                      if (e.isApproved && e.reviewedByName != null)
                        InfoRow(label: 'Verified by', value: e.reviewedByName, icon: Icons.verified_rounded, valueColor: p.success),
                    ],
                  ),
                ),
                if (e.description.isNotEmpty) ...[
                  const SectionHeader(title: 'Description'),
                  GlassCard(child: Text(e.description, style: context.tt.bodyLarge)),
                ],
                if (e.hasLocation) ...[
                  const SectionHeader(title: 'Location'),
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
                  const SectionHeader(title: 'Files'),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [for (final f in e.files) RemoteAttachment(title: '${f.name}  ·  ${f.sizeLabel}', url: f.url, isImage: f.isImage)],
                  ),
                ],
                ApprovalStepper(record: e.raw, padding: const EdgeInsets.only(top: 14)),
                if (e.history.isNotEmpty) ...[
                  const SectionHeader(title: 'History'),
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
                  if (a.canSubmit) GradientButton(label: 'Submit for verification', icon: Icons.send_rounded, loading: _busy, onPressed: _busy ? null : () => _act(e, 'submit')),
                  if (a.canSubmit) const SizedBox(height: 10),
                  if (a.canEdit) SoftButton(label: 'Edit', icon: Icons.edit_rounded, onPressed: _busy ? null : () => _edit(e)),
                  if (a.canEdit) const SizedBox(height: 10),
                  if (a.canWithdraw) SoftButton(label: 'Withdraw to draft', icon: Icons.undo_rounded, onPressed: _busy ? null : () => _act(e, 'withdraw')),
                  if (a.canWithdraw) const SizedBox(height: 10),
                  if (a.canDelete) SoftButton(label: 'Delete', icon: Icons.delete_outline_rounded, danger: true, onPressed: _busy ? null : () => _act(e, 'delete')),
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
                  Text(value, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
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
