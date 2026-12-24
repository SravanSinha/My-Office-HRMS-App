import 'package:my_office_hrms/widgets/fit_text.dart';
import 'dart:io' show File;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../widgets/attachments.dart';
import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/worklog_model.dart';
import '../../services/worklog_service.dart';

/// Everything the form needs to load before it can be drawn.
class _FormData {
  const _FormData(this.options, this.projects);
  final WorkOptions options;
  final List<WorkProject> projects;
}

/// Add a work entry, or edit a DRAFT / RETURNED one ([entry]).
/// Pops with the backend message on success.
class WorkEntryFormPage extends StatefulWidget {
  const WorkEntryFormPage({super.key, this.entry, this.initialDate});
  final WorkEntry? entry;
  final DateTime? initialDate;

  @override
  State<WorkEntryFormPage> createState() => _WorkEntryFormPageState();
}

class _WorkEntryFormPageState extends State<WorkEntryFormPage> {
  late Future<ApiResult<_FormData>> _loadF = _load();

  final _title = TextEditingController();
  final _description = TextEditingController();
  final _address = TextEditingController();

  late DateTime _date;
  TimeOfDay? _from;
  TimeOfDay? _to;
  int? _categoryId;
  int? _projectId;
  int? _taskId;
  double? _lat;
  double? _lng;
  bool _locating = false;

  final List<String> _newFiles = [];
  final Set<int> _removeIds = {};

  bool _busy = false;
  bool _submitting = false;
  ApiResult<dynamic>? _result;
  final Map<String, String> _errors = {};

  bool get _editing => widget.entry != null;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    if (e != null) {
      _date = e.workDate ?? DateTime.now();
      _title.text = e.title;
      _description.text = e.description;
      _from = _parse(e.startTime);
      _to = _parse(e.endTime);
      _categoryId = e.categoryId;
      _projectId = e.projectId;
      _taskId = e.taskId;
      _lat = e.latitude;
      _lng = e.longitude;
      _address.text = e.locationAddress;
    } else {
      final d = widget.initialDate ?? DateTime.now();
      _date = DateTime(d.year, d.month, d.day);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<ApiResult<_FormData>> _load() async {
    final results = await Future.wait<ApiResult<dynamic>>([
      WorklogService.instance.options(),
      WorklogService.instance.projects(),
    ]);
    final o = results[0], p = results[1];
    if (!o.ok || o.data == null) return ApiResult<_FormData>.failure(o.message, statusCode: o.statusCode);
    if (!p.ok || p.data == null) return ApiResult<_FormData>.failure(p.message, statusCode: p.statusCode);
    return ApiResult<_FormData>(
      ok: true,
      statusCode: 200,
      message: 'OK',
      data: _FormData(o.data as WorkOptions, p.data as List<WorkProject>),
    );
  }

  static TimeOfDay? _parse(String hhmm) {
    final p = hhmm.split(':');
    final h = int.tryParse(p.isNotEmpty ? p[0] : '');
    final m = int.tryParse(p.length > 1 ? p[1] : '');
    return h == null || m == null ? null : TimeOfDay(hour: h, minute: m);
  }

  static String _hhmm(TimeOfDay t) => '${Fmt.two(t.hour)}:${Fmt.two(t.minute)}';

  int? get _minutes {
    final a = _from, b = _to;
    if (a == null || b == null) return null;
    final s = a.hour * 60 + a.minute;
    var e = b.hour * 60 + b.minute;
    if (e <= s) e += 24 * 60; // past midnight
    return e - s;
  }

  // ----------------------------------------------------------------- location

  Future<void> _useLocation() async {
    setState(() => _locating = true);
    String? error;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        error = 'Location services are turned off.';
      } else {
        var perm = await Geolocator.checkPermission();
        if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
          error = 'Location permission was denied.';
        } else {
          final pos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
          );
          _lat = pos.latitude;
          _lng = pos.longitude;
        }
      }
    } catch (_) {
      error = 'Could not get your location. Please try again.';
    }
    if (!mounted) return;
    setState(() => _locating = false);
    if (error != null) showAppSnack(context, error, error: true);
  }

  // -------------------------------------------------------------------- files

  Future<void> _addFiles(WorkRules rules, int existingKept) async {
    final room = rules.maxAttachments - existingKept - _newFiles.length;
    if (room <= 0) {
      showAppSnack(context, 'At most ${rules.maxAttachments} files per entry.', error: true);
      return;
    }
    final paths = await chooseAttachments(context);
    if (paths.isEmpty || !mounted) return;
    final accepted = <String>[];
    String? problem;
    for (final path in paths) {
      final name = fileNameOf(path).toLowerCase();
      final dot = name.lastIndexOf('.');
      final ext = dot < 0 ? '' : name.substring(dot + 1);
      if (rules.allowedExtensions.isNotEmpty && !rules.allowedExtensions.contains(ext)) {
        problem = '".$ext" files are not allowed.';
        continue;
      }
      if (!kIsWeb) {
        try {
          if (File(path).lengthSync() > rules.maxFileMb * 1024 * 1024) {
            problem = '${fileNameOf(path)} is larger than ${rules.maxFileMb} MB.';
            continue;
          }
        } catch (_) {}
      }
      if (accepted.length >= room) {
        problem = 'At most ${rules.maxAttachments} files per entry.';
        break;
      }
      accepted.add(path);
    }
    if (!mounted) return;
    setState(() => _newFiles.addAll(accepted.where((a) => !_newFiles.contains(a))));
    if (problem != null) showAppSnack(context, problem, error: true);
  }

  // ------------------------------------------------------------------- submit

  Future<void> _save({required bool submit, required _FormData data}) async {
    _errors.clear();
    if (_title.text.trim().isEmpty) _errors['title'] = 'Enter what you worked on';
    if (_from == null) _errors['from'] = 'Set the start time';
    if (_to == null) _errors['to'] = 'Set the end time';
    if (_from != null && _to != null && _from == _to) _errors['to'] = 'End time must differ from the start time';

    // The server checks these when an entry is submitted; say so early.
    if (submit) {
      final cat = data.options.categories.where((c) => c.id == _categoryId).firstOrNull;
      final keptFiles = (widget.entry?.files.where((f) => !_removeIds.contains(f.id)).length ?? 0) + _newFiles.length;
      if (cat != null) {
        if (cat.requiresProject && _projectId == null) _errors['project'] = '${cat.name} needs a project';
        if (cat.requiresAttachment && keptFiles == 0) _errors['files'] = '${cat.name} needs at least one file';
        if (cat.requiresLocation && (_lat == null || _lng == null)) _errors['location'] = '${cat.name} needs your location';
      }
    }
    if (_errors.isNotEmpty) {
      setState(() => _result = null);
      return;
    }

    setState(() {
      _busy = true;
      _submitting = submit;
      _result = null;
    });
    final fields = <String, String>{
      'work_date': Fmt.ymd(_date),
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'start_time': _hhmm(_from!),
      'end_time': _hhmm(_to!),
      'category_id': _categoryId == null ? '' : '$_categoryId',
      'project_id': _projectId == null ? '' : '$_projectId',
      'task_id': _taskId == null ? '' : '$_taskId',
      'latitude': _lat == null ? '' : _lat!.toStringAsFixed(6),
      'longitude': _lng == null ? '' : _lng!.toStringAsFixed(6),
      'location_address': (_lat == null || _lng == null) ? '' : _address.text.trim(),
    };
    final ApiResult<dynamic> r = _editing
        ? await WorklogService.instance.update(
      entryId: widget.entry!.id,
      fields: fields,
      filePaths: _newFiles,
      removeAttachmentIds: _removeIds.toList(),
      submit: submit,
    )
        : await WorklogService.instance.create(fields: fields, filePaths: _newFiles, submit: submit);
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(r.message);
      return;
    }
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  // -------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: _editing ? 'Edit entry' : 'Add work',
      subtitle: _editing && widget.entry!.isReturned ? 'Fix what was returned, then submit again' : null,
      child: FutureBuilder<ApiResult<_FormData>>(
        future: _loadF,
        builder: (context, snap) {
          final r = snap.data;
          if (r == null) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: const [
                SkeletonBox(height: 60, radius: AppRadius.md),
                SizedBox(height: 14),
                SkeletonBox(height: 60, radius: AppRadius.md),
                SizedBox(height: 14),
                SkeletonBox(height: 140, radius: AppRadius.md),
              ],
            );
          }
          if (!r.ok || r.data == null) {
            return ListView(children: [SizedBox(height: 320, child: ErrorView(message: r.message, onRetry: () => setState(() => _loadF = _load())))]);
          }
          return _form(context, r.data!);
        },
      ),
    );
  }

  Widget _form(BuildContext context, _FormData data) {
    final p = context.pal;
    final rules = data.options.rules;
    final cats = data.options.categories;
    final cat = cats.where((c) => c.id == _categoryId).firstOrNull;
    final project = data.projects.where((x) => x.id == _projectId).firstOrNull;
    final today = DateTime.now();
    final last = DateTime(today.year, today.month, today.day);
    final first = last.subtract(Duration(days: rules.backdateDays));
    final existing = widget.entry?.files ?? const <WorkFile>[];
    final keptExisting = existing.where((f) => !_removeIds.contains(f.id)).toList();
    final minutes = _minutes;
    final crossesMidnight = _from != null && _to != null && (_to!.hour * 60 + _to!.minute) <= (_from!.hour * 60 + _from!.minute);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        if (_editing && widget.entry!.isReturned && widget.entry!.reviewComment.isNotEmpty) ...[
          ApiBanner(message: tr('Returned: {0}', [widget.entry!.reviewComment])),
          const SizedBox(height: 14),
        ],
        // ---- when
        DateField(
          label: tr('Date'),
          value: _date,
          firstDate: first,
          lastDate: last,
          onChanged: (d) => setState(() => _date = d),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 4),
          child: Text(
            rules.backdateDays == 0 ? 'Only today can be logged.' : 'You can log today or up to ${rules.backdateDays} days back.',
            style: context.tt.bodySmall,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _TimeField(
                label: tr('From'),
                value: _from,
                errorText: _errors['from'],
                onChanged: (t) => setState(() {
                  _from = t;
                  _errors.remove('from');
                }),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TimeField(
                label: tr('To'),
                value: _to,
                errorText: _errors['to'],
                onChanged: (t) => setState(() {
                  _to = t;
                  _errors.remove('to');
                }),
              ),
            ),
          ],
        ),
        if (minutes != null)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                Icon(Icons.timer_rounded, size: 16, color: p.success),
                Text(tr('{0} of work', [Fmt.minutes(minutes)]), style: context.tt.labelMedium?.copyWith(color: p.success)),
                if (crossesMidnight) Text(tr('· ends after midnight'), style: context.tt.bodySmall),
              ],
            ),
          ),
        const SizedBox(height: 18),
        // ---- what
        AppTextField(
          controller: _title,
          label: tr('What did you work on?'),
          icon: Icons.title_rounded,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          onChanged: (_) {
            if (_errors.remove('title') != null) setState(() {});
          },
        ),
        if (_errors['title'] != null) _errorText(context, _errors['title']!),
        const SizedBox(height: 14),
        AppTextField(
          controller: _description,
          label: tr('Details (optional)'),
          icon: Icons.notes_rounded,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 14),
        if (cats.isNotEmpty)
          PickerField<int>(
            label: tr('Category (optional)'),
            icon: Icons.category_rounded,
            value: _categoryId,
            options: [for (final c in cats) PickerOption(value: c.id, label: c.name, subtitle: c.description.isEmpty ? null : c.description)],
            onChanged: (v) => setState(() => _categoryId = v),
          ),
        if (cat != null && (cat.requiresProject || cat.requiresAttachment || cat.requiresLocation))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (cat.requiresProject) StatusChip(status: 'REQ', label: tr('Needs a project'), kind: StatusKind.info, dense: true),
                if (cat.requiresAttachment) StatusChip(status: 'REQ', label: tr('Needs a file'), kind: StatusKind.info, dense: true),
                if (cat.requiresLocation) StatusChip(status: 'REQ', label: tr('Needs location'), kind: StatusKind.info, dense: true),
              ],
            ),
          ),
        // ---- project and task
        if (data.projects.isNotEmpty) ...[
          const SizedBox(height: 14),
          PickerField<int>(
            label: tr('Project (optional)'),
            icon: Icons.folder_copy_rounded,
            value: _projectId ?? 0,
            errorText: _errors['project'],
            options: [
              PickerOption(value: 0, label: tr('No project')),
              for (final x in data.projects) PickerOption(value: x.id, label: x.name, subtitle: x.code),
            ],
            onChanged: (v) => setState(() {
              _projectId = v == 0 ? null : v;
              _taskId = null;
              _errors.remove('project');
            }),
          ),
          if (project != null && project.tasks.isNotEmpty) ...[
            const SizedBox(height: 14),
            PickerField<int>(
              label: tr('Task (optional)'),
              icon: Icons.task_alt_rounded,
              value: _taskId ?? 0,
              options: [
                PickerOption(value: 0, label: tr('No task')),
                for (final t in project.tasks) PickerOption(value: t.id, label: t.title, subtitle: Fmt.humanize(t.status)),
              ],
              onChanged: (v) => setState(() => _taskId = v == 0 ? null : v),
            ),
          ],
        ],
        // ---- files
        const SizedBox(height: 18),
        _sectionLabel(context, 'Files', '${keptExisting.length + _newFiles.length} of ${rules.maxAttachments}'),
        if (existing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in existing) _ExistingFileChip(file: f, removed: _removeIds.contains(f.id), onToggle: () => setState(() {
                  if (!_removeIds.remove(f.id)) _removeIds.add(f.id);
                  _errors.remove('files');
                })),
              ],
            ),
          ),
        if (_newFiles.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PickedFilesWrap(paths: _newFiles, onRemove: (path) => setState(() => _newFiles.remove(path))),
          ),
        SoftButton(
          label: tr('Add photo or file'),
          icon: Icons.attach_file_rounded,
          onPressed: _busy ? null : () => _addFiles(rules, keptExisting.length),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 4),
          child: Text(tr('Photos, PDF and office files, up to {0} MB each.', [rules.maxFileMb]), style: context.tt.bodySmall),
        ),
        if (_errors['files'] != null) _errorText(context, _errors['files']!),
        // ---- location
        const SizedBox(height: 18),
        _sectionLabel(context, 'Location', 'Optional'),
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(_lat == null ? Icons.location_off_rounded : Icons.place_rounded, color: _lat == null ? p.textMuted : p.success),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FitText(
                      _lat == null ? 'No location added' : '${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}',
                      style: context.tt.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (_lat != null)
                    AppIconButton(icon: Icons.close_rounded, size: 36, onTap: () => setState(() {
                      _lat = null;
                      _lng = null;
                      _address.clear();
                    })),
                ],
              ),
              const SizedBox(height: 10),
              SoftButton(
                label: _locating ? 'Getting location…' : (_lat == null ? 'Use my location' : 'Update my location'),
                icon: Icons.my_location_rounded,
                height: 44,
                onPressed: _locating || _busy ? null : _useLocation,
              ),
              if (_lat != null) ...[
                const SizedBox(height: 12),
                AppTextField(controller: _address, label: tr('Place or address (optional)'), icon: Icons.business_rounded, textCapitalization: TextCapitalization.words),
              ],
            ],
          ),
        ),
        if (_errors['location'] != null) _errorText(context, _errors['location']!),
        // ---- send
        if (_result != null) ...[
          const SizedBox(height: 16),
          ApiBanner.result(_result!),
        ],
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: SoftButton(
                label: _editing && widget.entry!.isReturned ? 'Save changes' : 'Save draft',
                icon: Icons.save_outlined,
                onPressed: _busy ? null : () => _save(submit: false, data: data),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GradientButton(
                label: tr('Submit'),
                icon: Icons.send_rounded,
                loading: _busy && _submitting,
                onPressed: _busy ? null : () => _save(submit: true, data: data),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            tr('A draft stays private until you submit it. Submitted entries are sent to your approver for verification.'),
            textAlign: TextAlign.center,
            style: context.tt.bodySmall,
          ),
        ),
      ],
    );
  }

  Widget _errorText(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 6, left: 4),
    child: Text(text, style: context.tt.bodySmall?.copyWith(color: context.pal.danger)),
  );

  Widget _sectionLabel(BuildContext context, String title, String trailing) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(child: Text(title, style: context.tt.titleMedium)),
        Text(trailing, style: context.tt.labelMedium),
      ],
    ),
  );
}

class _TimeField extends StatelessWidget {
  const _TimeField({required this.label, required this.value, required this.onChanged, this.errorText});
  final String label;
  final TimeOfDay? value;
  final ValueChanged<TimeOfDay> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        final t = await showTimePicker(context: context, initialTime: value ?? TimeOfDay.now());
        if (t != null) onChanged(t);
      },
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          prefixIcon: const Icon(Icons.access_time_rounded, size: 21),
        ),
        child: Text(value == null ? '' : value!.format(context), style: context.tt.bodyLarge),
      ),
    );
  }
}

class _ExistingFileChip extends StatelessWidget {
  const _ExistingFileChip({required this.file, required this.removed, required this.onToggle});
  final WorkFile file;
  final bool removed;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Opacity(
      opacity: removed ? 0.5 : 1,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 260),
        padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
        decoration: BoxDecoration(
          color: p.glassFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: removed ? p.danger : p.glassBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(file.isImage ? Icons.image_rounded : Icons.insert_drive_file_rounded, size: 18, color: p.primary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                file.name,
                style: context.tt.labelMedium?.copyWith(decoration: removed ? TextDecoration.lineThrough : null),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(removed ? Icons.undo_rounded : Icons.close_rounded, size: 18, color: removed ? p.primary : p.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
