import 'package:flutter/material.dart';

import '../../widgets/common_widgets.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/project_model.dart';
import '../../services/project_service.dart';

const List<(String, String)> kTaskPriorities = [
  ('low', 'Low'),
  ('medium', 'Medium'),
  ('high', 'High'),
  ('urgent', 'Urgent'),
];

/// Create (or edit) a task. Project heads must pick an assignee: only admins
/// may leave a task unassigned. Pops with the server message on success.
class TaskFormPage extends StatefulWidget {
  const TaskFormPage({super.key, required this.project, this.task});

  /// Provides the project id and the team to assign from.
  final ProjectDetail project;

  /// Null = create.
  final TaskModel? task;

  @override
  State<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends State<TaskFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title = TextEditingController(text: widget.task?.title ?? '');
  late final TextEditingController _description = TextEditingController(text: widget.task?.description ?? '');
  late final TextEditingController _estimated =
      TextEditingController(text: widget.task?.estimatedHours == null ? '' : widget.task!.estimatedHours!.toStringAsFixed(2));
  late final TextEditingController _actual =
      TextEditingController(text: widget.task?.actualHours == null ? '' : widget.task!.actualHours!.toStringAsFixed(2));

  late String _priority = _initialPriority();
  late int? _assignee = widget.task?.assigneeId;
  late DateTime? _due = widget.task?.dueDate;
  String? _assigneeError;
  bool _busy = false;
  ApiResult<dynamic>? _result;

  bool get _editing => widget.task != null;

  String _initialPriority() {
    final v = widget.task?.priority.toLowerCase();
    return kTaskPriorities.any((e) => e.$1 == v) ? v! : 'medium';
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _estimated.dispose();
    _actual.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _assigneeError = _assignee == null ? 'Choose who this task is assigned to' : null);
    if (!(_formKey.currentState?.validate() ?? false) || _assignee == null) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    final svc = ProjectService.instance;
    final due = _due == null ? null : Fmt.ymd(_due!);
    final ApiResult<TaskModel> r;
    if (_editing) {
      r = await svc.updateTask(
        taskId: widget.task!.id,
        title: _title.text,
        description: _description.text.trim() == (widget.task!.description ?? '') ? null : _description.text,
        priority: _priority,
        assignedTo: _assignee!,
        dueDate: due,
        estimatedHours: _estimated.text,
        actualHours: _actual.text,
      );
    } else {
      r = await svc.createTask(
        projectId: widget.project.id,
        title: _title.text,
        description: _description.text,
        priority: _priority,
        assignedTo: _assignee!,
        dueDate: due,
        estimatedHours: _estimated.text,
      );
    }
    if (!mounted) return;
    if (r.ok) {
      DataRefresh.instance.bump();
      Navigator.of(context).pop(r.message);
      return;
    }
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final team = widget.project.team;
    String? hoursCheck(String? v) {
      if (v == null || v.trim().isEmpty) return null;
      final n = double.tryParse(v.trim());
      return (n == null || n < 0) ? 'Enter a valid number of hours' : null;
    }

    return PageScaffold(
      title: _editing ? 'Edit task' : 'New task',
      subtitle: widget.project.name,
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            AppTextField(
              controller: _title,
              label: tr('Title'),
              icon: Icons.title_rounded,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _description,
              label: tr('Description (optional)'),
              icon: Icons.notes_rounded,
              maxLines: 5,
              minLines: 3,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 14),
            PickerField<String>(
              label: tr('Priority'),
              icon: Icons.flag_rounded,
              value: _priority,
              options: [for (final e in kTaskPriorities) PickerOption(value: e.$1, label: e.$2)],
              onChanged: (v) => setState(() => _priority = v),
            ),
            const SizedBox(height: 14),
            PickerField<int>(
              label: tr('Assign to'),
              icon: Icons.person_rounded,
              value: team.any((m) => m.employeeId == _assignee) ? _assignee : null,
              errorText: _assigneeError,
              options: [
                for (final m in team)
                  PickerOption(
                    value: m.employeeId,
                    label: m.name,
                    subtitle: [m.role, if (m.designation != null) m.designation!].where((e) => e.isNotEmpty).join(' · '),
                  ),
              ],
              onChanged: (v) => setState(() {
                _assignee = v;
                _assigneeError = null;
              }),
            ),
            if (_editing && _assignee != null && !team.any((m) => m.employeeId == _assignee))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Current assignee: ${widget.task!.assigneeName ?? '#$_assignee'} (not in the team list)', style: context.tt.bodySmall),
              ),
            const SizedBox(height: 14),
            DateField(
              label: tr('Due date (optional)'),
              value: _due,
              firstDate: DateTime(now.year - 3),
              lastDate: DateTime(now.year + 5, 12, 31),
              onChanged: (d) => setState(() => _due = d),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _estimated,
              label: tr('Estimated hours (optional)'),
              icon: Icons.timer_outlined,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: hoursCheck,
            ),
            if (_editing) ...[
              const SizedBox(height: 14),
              AppTextField(
                controller: _actual,
                label: tr('Actual hours (optional)'),
                icon: Icons.timer_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: hoursCheck,
              ),
            ],
            if (_result != null) ...[
              const SizedBox(height: 16),
              ApiBanner.result(_result!),
            ],
            const SizedBox(height: 22),
            GradientButton(
              label: _editing ? 'Save changes' : 'Create task',
              icon: _editing ? Icons.check_rounded : Icons.add_task_rounded,
              loading: _busy,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
