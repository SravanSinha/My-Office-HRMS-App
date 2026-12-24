import 'package:my_office_hrms/widgets/fit_text.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../widgets/attachments.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/rating_widgets.dart';
import '../../services/growth_service.dart';
import '../../services/employee_service.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/project_model.dart';
import '../../services/project_service.dart';
import '../chat/project_chat_page.dart';
import 'task_form_page.dart';

class _ProjectsData {
  const _ProjectsData(this.all, this.headAllocationIds);
  final List<ProjectAllocation> all;
  final Set<int> headAllocationIds;

  bool isHead(ProjectAllocation a) => a.isHead || headAllocationIds.contains(a.allocationId);
}

// =============================================================================
// Projects & tasks page
// =============================================================================

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Projects & Tasks'),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SegmentTabs(
              labels: const ['Projects', 'My tasks'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: _tab == 0 ? const _ProjectsTab() : const _TasksTab(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectsTab extends StatefulWidget {
  const _ProjectsTab();

  @override
  State<_ProjectsTab> createState() => _ProjectsTabState();
}

class _ProjectsTabState extends State<_ProjectsTab> {
  String _filter = 'ALL';

  Future<ApiResult<_ProjectsData>> _load() async {
    final svc = ProjectService.instance;
    final res = await Future.wait([svc.myProjects(), svc.myProjectsAsHead()]);
    final all = res[0];
    final head = res[1];
    if (!all.ok) {
      return ApiResult<_ProjectsData>(ok: false, statusCode: all.statusCode, message: all.message, errors: all.errors);
    }
    final ids = head.ok ? head.data!.map((e) => e.allocationId).toSet() : <int>{};
    return ApiResult<_ProjectsData>(
      ok: true,
      statusCode: all.statusCode,
      message: all.message,
      data: _ProjectsData(all.data!, ids),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ApiLoader<_ProjectsData>(
      loader: _load,
      refreshable: false,
      builder: (context, data, refresh) {
        final leading = data.all.where(data.isHead).toList();
        final list = _filter == 'LEAD' ? leading : data.all;
        return Column(
          children: [
            FilterChipsRow<String>(
              options: [
                PickerOption(value: 'ALL', label: tr('All ({0})', [data.all.length])),
                PickerOption(value: 'LEAD', label: tr('I lead ({0})', [leading.length])),
              ],
              selected: _filter,
              onSelected: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: RefreshIndicator(
                onRefresh: refresh,
                color: context.pal.primary,
                backgroundColor: context.pal.sheet,
                child: list.isEmpty
                    ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: 340,
                      child: EmptyState(
                        icon: Icons.folder_open_rounded,
                        title: tr('No projects'),
                        message: tr('Projects you are allocated to will show up here.'),
                      ),
                    ),
                  ],
                )
                    : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    for (var i = 0; i < list.length; i++)
                      FadeSlideIn(
                        delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _ProjectCard(project: list[i], isHead: data.isHead(list[i])),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.isHead});
  final ProjectAllocation project;
  final bool isHead;

  Future<void> _open(BuildContext context) async {
    final id = await ProjectService.instance.resolveProjectId(project, isHead: isHead);
    if (!context.mounted) return;
    if (id == null) {
      showAppSnack(
        context,
        'This project cannot be opened yet: the server did not send its project_id.',
        error: true,
      );
      return;
    }
    pushPage(context, ProjectDetailPage(projectId: id));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final a = project;
    return GlassCard(
      onTap: () => _open(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(a.name, style: context.tt.titleMedium)),
              if (isHead) StatusChip(status: 'HEAD', label: tr('Head'), kind: StatusKind.accent, dense: true),
              Icon(Icons.chevron_right_rounded, color: p.textMuted),
            ],
          ),
          if (a.clientName.isNotEmpty) Text(a.clientName, style: context.tt.bodySmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (a.status.isNotEmpty) StatusChip(status: a.status, dense: true),
              if (a.priority.isNotEmpty) StatusChip(status: a.priority, label: tr('{0} priority', [Fmt.humanize(a.priority)]), dense: true),
              if (a.role.isNotEmpty) StatusChip(status: 'ROLE', label: a.role, kind: StatusKind.info, dense: true),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(tr('Allocation'), style: context.tt.bodySmall),
              const Spacer(),
              Text('${Fmt.days(a.allocation)}%', style: context.tt.labelMedium),
            ],
          ),
          const SizedBox(height: 6),
          AppProgress(value: a.allocation / 100, color: p.primary),
          const SizedBox(height: 10),
          Text('${Fmt.date(a.startDate)}  →  ${Fmt.date(a.endDate)}', style: context.tt.bodySmall),
        ],
      ),
    );
  }
}

// =============================================================================
// Tasks
// =============================================================================

class _TasksTab extends StatefulWidget {
  const _TasksTab();

  @override
  State<_TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<_TasksTab> {
  final _search = TextEditingController();
  String _status = 'ALL';
  String _query = '';

  static final _filters = [
    PickerOption(value: 'ALL', label: tr('All')),
    PickerOption(value: 'TODO', label: tr('To do')),
    PickerOption(value: 'IN_PROGRESS', label: tr('In progress')),
    PickerOption(value: 'IN_REVIEW', label: tr('In review')),
    PickerOption(value: 'DONE', label: tr('Done')),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: AppTextField(
            controller: _search,
            label: tr('Search tasks'),
            icon: Icons.search_rounded,
            textInputAction: TextInputAction.search,
            onSubmitted: (v) => setState(() => _query = v.trim()),
            suffix: _query.isEmpty
                ? null
                : IconButton(
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: () {
                _search.clear();
                setState(() => _query = '');
              },
            ),
          ),
        ),
        FilterChipsRow<String>(options: _filters, selected: _status, onSelected: (v) => setState(() => _status = v)),
        const SizedBox(height: 10),
        Expanded(
          child: ApiLoader<List<TaskModel>>(
            reloadKey: '$_status|$_query',
            loader: () => ProjectService.instance.myTasks(
              status: _status == 'ALL' ? null : _status,
              search: _query,
            ),
            builder: (context, list, refresh) {
              if (list.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: 320,
                      child: EmptyState(
                        icon: Icons.task_alt_rounded,
                        title: tr('No tasks found'),
                        message: tr('Tasks assigned to you will show up here.'),
                      ),
                    ),
                  ],
                );
              }
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  for (final t in list)
                    Padding(padding: const EdgeInsets.only(bottom: 10), child: TaskCard(task: t)),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class TaskCard extends StatelessWidget {
  const TaskCard({super.key, required this.task, this.showProject = true, this.showAssignee = false});
  final TaskModel task;
  final bool showProject;

  /// Head's "All tasks" list: show who it is assigned to (or "Unassigned").
  final bool showAssignee;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = task;
    final done = t.status.toUpperCase() == 'DONE' || t.status.toUpperCase() == 'COMPLETED';
    return GlassCard(
      onTap: () => pushPage(context, TaskDetailPage(taskId: t.id)),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      radius: AppRadius.md,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: done ? p.accent : Colors.transparent,
              border: Border.all(color: done ? p.accent : p.textMuted.withValues(alpha: 0.7), width: 1.6),
            ),
            child: done ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.title,
                  style: context.tt.titleSmall!.copyWith(
                    decoration: done ? TextDecoration.lineThrough : null,
                    color: done ? p.textMuted : p.textPrimary,
                  ),
                ),
                if (showProject && t.projectName.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text('${t.projectName}${t.projectCode.isEmpty ? '' : ' · ${t.projectCode}'}', style: context.tt.bodySmall),
                ],
                if (showAssignee) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.person_rounded, size: 15, color: t.isUnassigned ? p.warning : p.textMuted),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          t.isUnassigned ? 'Unassigned' : (t.assigneeName ?? 'Assigned'),
                          style: context.tt.bodySmall!.copyWith(color: t.isUnassigned ? p.warning : null),
                          maxLines: 2, overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (t.dueDate != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.event_rounded, size: 15, color: t.isOverdue ? p.danger : p.primary),
                          const SizedBox(width: 4),
                          Text(
                            '${Fmt.dayMonth(t.dueDate)}${t.isOverdue ? ' · Overdue' : ''}',
                            style: context.tt.bodySmall!.copyWith(color: t.isOverdue ? p.danger : p.textSecondary),
                          ),
                        ],
                      ),
                    StatusChip(status: t.status, dense: true),
                    if (t.status == 'DONE' && t.onTime != null)
                      StatusChip(
                        status: t.onTime! ? 'ON_TIME' : 'LATE',
                        label: t.onTime! ? 'On time' : 'Late',
                        kind: t.onTime! ? StatusKind.success : StatusKind.orange,
                        dense: true,
                      ),
                    if (t.rating != null) StarRating(value: t.rating!, size: 14),
                  ],
                ),
              ],
            ),
          ),
          if (t.priority.isNotEmpty) ...[
            const SizedBox(width: 8),
            StatusChip(status: t.priority, dense: true),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// Task detail
// =============================================================================

class _TaskBundle {
  const _TaskBundle(this.task, this.isHead, this.project);
  final TaskModel task;
  final bool isHead;
  final ProjectDetail? project;
}

class TaskDetailPage extends StatefulWidget {
  const TaskDetailPage({super.key, required this.taskId});
  final int taskId;

  @override
  State<TaskDetailPage> createState() => _TaskDetailPageState();
}

class _TaskDetailPageState extends State<TaskDetailPage> {
  int _epoch = 0;
  bool _busy = false;

  Future<ApiResult<_TaskBundle>> _load() async {
    final svc = ProjectService.instance;
    final r = await svc.taskDetail(widget.taskId);
    if (!r.ok || r.data == null) {
      return ApiResult<_TaskBundle>(
        ok: false,
        statusCode: r.statusCode,
        message: r.message,
        errors: r.errors,
        rawData: r.rawData,
      );
    }
    var head = false;
    ProjectDetail? project;
    final pid = r.data!.projectId;
    if (pid != null) {
      final pr = await svc.projectDetail(pid);
      project = pr.data;
      head = pr.ok && pr.data!.iAmHead;
    }
    return ApiResult<_TaskBundle>(
      ok: true,
      statusCode: r.statusCode,
      message: r.message,
      data: _TaskBundle(r.data!, head, project),
    );
  }

  /// Members only get the narrow set of transitions; heads can pick any status.
  List<(String, String, IconData)> _actions(TaskModel t, bool head) {
    if (head) {
      return [
        if (t.status != 'TODO') ('To do', 'TODO', Icons.radio_button_unchecked_rounded),
        if (t.status != 'IN_PROGRESS') ('In progress', 'IN_PROGRESS', Icons.play_arrow_rounded),
        if (t.status != 'IN_REVIEW') ('In review', 'IN_REVIEW', Icons.rate_review_rounded),
        if (t.status != 'DONE') ('Done', 'DONE', Icons.check_circle_rounded),
      ];
    }
    switch (t.status) {
      case 'TODO':
        return [('Start', 'IN_PROGRESS', Icons.play_arrow_rounded)];
      case 'IN_PROGRESS':
        return [
          ('Move to review', 'IN_REVIEW', Icons.rate_review_rounded),
          ('Pause', 'TODO', Icons.pause_rounded),
        ];
      default:
        return const [];
    }
  }

  Future<void> _update(TaskModel t, String target) async {
    String? hours;
    if (target == 'IN_REVIEW' || target == 'DONE') {
      hours = await showAppSheet<String>(
        context,
        title: tr('Update status'),
        subtitle: tr('Optionally log the hours you actually spent'),
        builder: (_) => _HoursSheet(initial: t.actualHours),
      );
      if (hours == null) return; // dismissed
    }
    setState(() => _busy = true);
    final r = await ProjectService.instance.updateStatus(taskId: t.id, status: target, actualHours: hours);
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  Future<void> _edit(_TaskBundle b) async {
    final project = b.project;
    if (project == null) return;
    final msg = await pushPage<String>(context, TaskFormPage(project: project, task: b.task));
    if (!mounted || msg == null) return;
    showAppSnack(context, msg);
    setState(() => _epoch++);
  }

  Future<void> _deactivate(TaskModel t) async {
    final ok = await showConfirmDialog(
      context,
      title: tr('Deactivate task?'),
      message: tr('"{0}" will be removed from the task lists.', [t.title]),
      confirmLabel: tr('Deactivate'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final r = await ProjectService.instance.deactivateTask(t.id);
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Task'),
      child: ApiLoader<_TaskBundle>(
        reloadKey: _epoch,
        loader: _load,
        builder: (context, b, refresh) {
          final p = context.pal;
          final t = b.task;
          final actions = _actions(t, b.isHead);
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              GlassCard(
                radius: AppRadius.xl,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        StatusChip(status: t.status),
                        if (t.priority.isNotEmpty) StatusChip(status: t.priority, label: tr('{0} priority', [Fmt.humanize(t.priority)])),
                        if (b.isHead) StatusChip(status: 'HEAD', label: tr('Project head'), kind: StatusKind.accent),
                        if (t.status == 'DONE' && t.onTime != null)
                          StatusChip(
                            status: t.onTime! ? 'ON_TIME' : 'LATE',
                            label: t.onTime! ? 'On time' : 'Late',
                            kind: t.onTime! ? StatusKind.success : StatusKind.orange,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(t.title, style: context.tt.titleLarge),
                    if (t.projectName.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      GestureDetector(
                        onTap: t.projectId == null ? null : () => pushPage(context, ProjectDetailPage(projectId: t.projectId!)),
                        child: Text(
                          '${t.projectName}${t.projectCode.isEmpty ? '' : ' · ${t.projectCode}'}',
                          style: context.tt.bodyMedium!.copyWith(color: t.projectId == null ? null : p.primary),
                        ),
                      ),
                    ],
                    if (t.description != null) ...[
                      const SizedBox(height: 12),
                      Text(t.description!, style: context.tt.bodyLarge),
                    ],
                    const SizedBox(height: 10),
                    if (!t.isUnassigned)
                      InfoRow(
                        label: tr('Assigned to'),
                        value: [t.assigneeName ?? '', if (t.assigneeDesignation != null) t.assigneeDesignation!].where((e) => e.isNotEmpty).join(' · '),
                        icon: Icons.person_rounded,
                      ),
                    InfoRow(label: tr('Due date'), value: t.dueDate == null ? null : Fmt.date(t.dueDate), icon: Icons.event_rounded, valueColor: t.isOverdue ? p.danger : null),
                    InfoRow(label: tr('Estimated'), value: t.estimatedHours == null ? null : '${Fmt.days(t.estimatedHours!)} h', icon: Icons.timer_outlined),
                    InfoRow(label: tr('Actual'), value: t.actualHours == null ? null : '${Fmt.days(t.actualHours!)} h', icon: Icons.timer_rounded),
                    if (t.completedAt != null) InfoRow(label: tr('Completed'), value: Fmt.dateTime(t.completedAt), icon: Icons.check_circle_rounded),
                  ],
                ),
              ),
              if (b.isHead && b.project != null) ...[
                SectionHeader(title: tr('Manage task')),
                Row(
                  children: [
                    Expanded(child: SoftButton(label: tr('Edit'), icon: Icons.edit_rounded, onPressed: _busy ? null : () => _edit(b))),
                    const SizedBox(width: 10),
                    Expanded(child: SoftButton(label: tr('Deactivate'), icon: Icons.delete_outline_rounded, danger: true, onPressed: _busy ? null : () => _deactivate(t))),
                  ],
                ),
              ],
              ...[
                SectionHeader(title: tr('Status')),
                _StatusTrack(
                  current: t.status,
                  allowed: {for (final a in actions) a.$2},
                  busy: _busy,
                  onPick: (s) => _update(t, s),
                ),
                const SizedBox(height: 8),
                Text(
                  b.isHead
                      ? tr('Tap or slide to any stage.')
                      : switch (t.status) {
                          'TODO' => tr('Slide to In progress when you start.'),
                          'IN_PROGRESS' => tr('Slide to In review when you finish, or back to To do to pause.'),
                          'IN_REVIEW' => tr('Waiting for the project head to review it.'),
                          _ => tr('This task is done.'),
                        },
                  style: context.tt.bodySmall,
                ),
              ],
              if (t.status == 'DONE') ...[
                if (b.isHead && t.assigneeId != EmployeeService.instance.profile?.id && !t.isUnassigned)
                  _RateTaskCard(task: t, onSaved: () => setState(() => _epoch++))
                else if (t.rating != null)
                  _TaskRatingView(task: t),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// The four task stages as one sliding control. The highlight slides to the
/// stage you tap (or drag to); stages you may not move to are faded.
class _StatusTrack extends StatefulWidget {
  const _StatusTrack({required this.current, required this.allowed, required this.busy, required this.onPick});
  final String current;
  final Set<String> allowed;
  final bool busy;
  final Future<void> Function(String status) onPick;

  static const steps = [
    ('TODO', 'To do'),
    ('IN_PROGRESS', 'In progress'),
    ('IN_REVIEW', 'In review'),
    ('DONE', 'Done'),
  ];

  @override
  State<_StatusTrack> createState() => _StatusTrackState();
}

class _StatusTrackState extends State<_StatusTrack> {
  /// Where the highlight is shown while a change is being saved.
  int? _pending;
  double? _dragX;

  int get _index => _StatusTrack.steps.indexWhere((s) => s.$1 == widget.current).clamp(0, 3);

  int? _hover;
  int? _press;

  Color _color(AppPalette p, String s) => switch (s) {
        'IN_PROGRESS' => p.primary,
        'IN_REVIEW' => p.violet,
        'DONE' => p.success,
        _ => p.textSecondary,
      };

  Future<void> _pick(int i) async {
    final s = _StatusTrack.steps[i].$1;
    if (widget.busy || i == _index || !widget.allowed.contains(s)) {
      setState(() => _dragX = null);
      return;
    }
    setState(() {
      _pending = i;
      _dragX = null;
    });
    await widget.onPick(s);
    if (mounted) setState(() => _pending = null);
  }

  @override
  void didUpdateWidget(covariant _StatusTrack old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current) _pending = null;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return LayoutBuilder(builder: (context, box) {
      const pad = 3.0;
      final cell = (box.maxWidth - pad * 2) / 4;
      final shown = _pending ?? _index;
      final left = _dragX != null ? (_dragX! - cell / 2).clamp(0.0, cell * 3) : cell * shown;
      final color = _color(p, _StatusTrack.steps[shown].$1);
      return GestureDetector(
        onHorizontalDragUpdate: widget.busy ? null : (d) => setState(() => _dragX = (d.localPosition.dx - pad).clamp(0.0, cell * 4)),
        onHorizontalDragEnd: widget.busy ? null : (_) => _pick(((_dragX ?? cell * shown) / cell).floor().clamp(0, 3)),
        child: Container(
          key: const ValueKey('status-track'),
          height: 40,
          padding: const EdgeInsets.all(pad),
          decoration: BoxDecoration(
            color: p.textMuted.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: _dragX != null ? Duration.zero : const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                left: left,
                top: 0,
                bottom: 0,
                width: cell,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [BoxShadow(color: color.withValues(alpha: 0.32), blurRadius: 10, offset: const Offset(0, 3))],
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < 4; i++)
                    Expanded(
                      child: Builder(builder: (context) {
                        final s = _StatusTrack.steps[i];
                        final on = i == shown;
                        final can = !widget.busy && (on || widget.allowed.contains(s.$1));
                        final hover = can && !on && _hover == i;
                        final c = on
                            ? Colors.white
                            : hover
                                ? _color(p, s.$1)
                                : (can ? p.textSecondary : p.textMuted.withValues(alpha: 0.45));
                        return Semantics(
                          button: true,
                          selected: on,
                          enabled: can,
                          label: s.$2,
                          child: MouseRegion(
                            cursor: can && !on ? SystemMouseCursors.click : SystemMouseCursors.basic,
                            onEnter: (_) => setState(() => _hover = i),
                            onExit: (_) => setState(() => _hover = null),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapDown: can && !on ? (_) => setState(() => _press = i) : null,
                              onTapCancel: () => setState(() => _press = null),
                              onTap: () {
                                setState(() => _press = null);
                                _pick(i);
                              },
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 110),
                                scale: _press == i ? 0.94 : 1,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(horizontal: 3),
                                  decoration: BoxDecoration(
                                    color: hover ? _color(p, s.$1).withValues(alpha: 0.10) : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: on && _pending != null && widget.busy
                                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                      : FitText(
                                          tr(s.$2),
                                          textAlign: TextAlign.center,
                                          style: context.tt.labelSmall!.copyWith(
                                            fontSize: 11,
                                            letterSpacing: -0.1,
                                            color: c,
                                            fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _HoursSheet extends StatefulWidget {
  const _HoursSheet({this.initial});
  final double? initial;

  @override
  State<_HoursSheet> createState() => _HoursSheetState();
}

class _HoursSheetState extends State<_HoursSheet> {
  late final TextEditingController _c =
  TextEditingController(text: widget.initial == null ? '' : widget.initial!.toStringAsFixed(2));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppTextField(
          controller: _c,
          label: tr('Actual hours (optional)'),
          icon: Icons.timer_rounded,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: 18),
        GradientButton(label: tr('Continue'), onPressed: () => Navigator.of(context).pop(_c.text.trim())),
      ],
    );
  }
}

// =============================================================================
// Project detail
// =============================================================================

class ProjectDetailPage extends StatefulWidget {
  const ProjectDetailPage({super.key, required this.projectId});
  final int projectId;

  @override
  State<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends State<ProjectDetailPage> {
  int get projectId => widget.projectId;
  int _taskTab = 0; // 0 = all tasks (heads), 1 = my tasks
  int _epoch = 0;

  Future<void> _createTask(ProjectDetail d) async {
    final msg = await pushPage<String>(context, TaskFormPage(project: d));
    if (!mounted || msg == null) return;
    showAppSnack(context, msg);
    setState(() => _epoch++);
  }

  Widget _taskList({required bool all}) {
    return ApiLoader<List<TaskModel>>(
      refreshable: false,
      reloadKey: '$all|$_epoch',
      loader: () => all
          ? ProjectService.instance.taskList(projectId: projectId)
          : ProjectService.instance.myTasks(projectId: projectId),
      skeleton: const SkeletonBox(height: 90, radius: AppRadius.lg),
      errorBuilder: (ctx, msg, retry) => GlassCard(child: Text(msg, style: context.tt.bodyMedium)),
      builder: (ctx, tasks, _) {
        if (tasks.isEmpty) {
          return GlassCard(
            child: Text(all ? 'No tasks on this project yet.' : 'No tasks assigned to you here.', style: context.tt.bodyMedium),
          );
        }
        return Column(
          children: [
            for (final t in tasks)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TaskCard(task: t, showProject: false, showAssignee: all),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Project'),
      child: ApiLoader<ProjectDetail>(
        loader: () => ProjectService.instance.projectDetail(projectId),
        builder: (context, d, refresh) {
          final p = context.pal;
          return Stack(
            children: [
              Positioned.fill(child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                children: [
                  GlassCard(
                    radius: AppRadius.xl,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (d.status.isNotEmpty) StatusChip(status: d.status),
                            if (d.priority.isNotEmpty) StatusChip(status: d.priority, label: tr('{0} priority', [Fmt.humanize(d.priority)])),
                            if (d.iAmHead) StatusChip(status: 'HEAD', label: tr('You lead this project'), kind: StatusKind.accent),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(d.name, style: context.tt.titleLarge),
                        Text(d.code, style: context.tt.bodySmall),
                        if (d.description != null) ...[
                          const SizedBox(height: 12),
                          Text(d.description!, style: context.tt.bodyMedium),
                        ],
                        const SizedBox(height: 10),
                        InfoRow(label: tr('Client'), value: d.clientName, icon: Icons.business_rounded),
                        InfoRow(label: tr('Type'), value: d.projectType, icon: Icons.category_rounded),
                        InfoRow(label: tr('Start'), value: d.startDate == null ? null : Fmt.date(d.startDate), icon: Icons.play_circle_outline_rounded),
                        InfoRow(label: tr('End'), value: d.endDate == null ? null : Fmt.date(d.endDate), icon: Icons.flag_rounded),
                        InfoRow(label: tr('Deadline'), value: d.deadline == null ? null : Fmt.date(d.deadline), icon: Icons.event_rounded),
                        if (d.liveUrl != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: SoftButton(
                              label: tr('Open live site'),
                              icon: Icons.open_in_new_rounded,
                              onPressed: () => launchUrl(Uri.parse(d.liveUrl!), mode: LaunchMode.externalApplication),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (d.myRole.isNotEmpty) ...[
                    SectionHeader(title: tr('My role')),
                    GlassCard(
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
                            child: Icon(Icons.badge_rounded, color: p.primary),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(d.myProjectRole ?? 'Member', style: context.tt.titleSmall),
                                if (d.myAllocation != null) Text(tr('{0}% allocation', [Fmt.days(d.myAllocation!)]), style: context.tt.bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (d.documents.isNotEmpty) ...[
                    SectionHeader(title: tr('Documents')),
                    GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final f in d.documents)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: RemoteAttachment(title: f.title, url: f.url, isImage: f.isImage),
                            ),
                        ],
                      ),
                    ),
                  ],
                  SectionHeader(title: tr('Team')),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Column(
                      children: [
                        for (var i = 0; i < d.team.length; i++) ...[
                          if (i > 0) Divider(color: p.glassBorder, height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                AppAvatar(name: d.team[i].name, size: 40),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(d.team[i].name, style: context.tt.titleSmall),
                                      Text(
                                        [d.team[i].role, if (d.team[i].designation != null) d.team[i].designation!].where((e) => e.isNotEmpty).join(' · '),
                                        style: context.tt.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                if (d.team[i].isHead) Icon(Icons.star_rounded, color: p.warning, size: 20),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (d.iAmHead) ...[
                    SectionHeader(title: tr('Tasks')),
                    GradientButton(
                      label: tr('Create task'),
                      icon: Icons.add_task_rounded,
                      onPressed: () => _createTask(d),
                    ),
                    const SizedBox(height: 12),
                    SegmentTabs(
                      labels: const ['All tasks', 'My tasks'],
                      index: _taskTab,
                      onChanged: (i) => setState(() => _taskTab = i),
                    ),
                    const SizedBox(height: 12),
                    _taskList(all: _taskTab == 0),
                  ] else ...[
                    SectionHeader(title: tr('My tasks on this project')),
                    _taskList(all: false),
                  ],
                ],
              )),
              Positioned(
                right: 16,
                bottom: 16,
                child: GradientFab(
                  label: tr('Chat'),
                  icon: Icons.forum_rounded,
                  onPressed: () => pushPage(context, ProjectChatPage(projectId: d.id, projectName: d.name, isHead: d.iAmHead)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Read-only rating shown to the assignee and the team.
class _TaskRatingView extends StatelessWidget {
  const _TaskRatingView({required this.task});
  final TaskModel task;

  @override
  Widget build(BuildContext context) {
    final t = task;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: GlassCard(
        key: const ValueKey('task-rating'),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Rating'), style: context.tt.titleSmall),
            const SizedBox(height: 6),
            StarRating(value: t.rating!, size: 24),
            if (t.ratingComment != null && t.ratingComment!.isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(t.ratingComment!, style: context.tt.bodyMedium)),
            if (t.ratedAt != null || t.ratedByName != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  [if (t.ratedByName != null) '${tr('by')} ${t.ratedByName}', if (t.ratedAt != null) Fmt.date(t.ratedAt)].join(' · '),
                  style: context.tt.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Project heads rate a finished task (1-5 stars and a comment).
class _RateTaskCard extends StatefulWidget {
  const _RateTaskCard({required this.task, required this.onSaved});
  final TaskModel task;
  final VoidCallback onSaved;

  @override
  State<_RateTaskCard> createState() => _RateTaskCardState();
}

class _RateTaskCardState extends State<_RateTaskCard> {
  late int _stars = widget.task.rating ?? 0;
  late final _comment = TextEditingController(text: widget.task.ratingComment ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_stars == 0) {
      showAppSnack(context, tr('Pick a rating from 1 to 5 stars.'), error: true);
      return;
    }
    setState(() => _busy = true);
    final r = await PerformanceService.instance.rateTask(widget.task.id, rating: _stars, comment: _comment.text);
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final rated = widget.task.rating != null;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: GlassCard(
        key: const ValueKey('rate-task'),
        padding: const EdgeInsets.all(16),
        gradient: LinearGradient(colors: [p.warning.withValues(alpha: 0.10), p.surface.withValues(alpha: 0)]),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(rated ? tr('Your rating') : tr('Rate this task'), style: context.tt.titleSmall),
            Text(tr('Only project heads see this. The assignee gets notified.'), style: context.tt.bodySmall),
            const SizedBox(height: 10),
            Center(child: FittedBox(child: StarRating(value: _stars, size: 36, onChanged: (v) => setState(() => _stars = v)))),
            const SizedBox(height: 10),
            AppTextField(controller: _comment, label: tr('Comment (optional)'), maxLines: 2, textCapitalization: TextCapitalization.sentences),
            const SizedBox(height: 12),
            GradientButton(label: rated ? 'Update rating' : 'Save rating', icon: Icons.star_rounded, height: 44, loading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
