import '../core/network/api_service.dart';

/// Work diary limits from `worklog/categories/options/` (`rules`).
class WorkRules extends JsonModel {
  const WorkRules(super.raw);

  int get backdateDays => intOr('backdate_days', 7);
  int get maxAttachments => intOr('max_attachments', 5);
  int get maxFileMb => intOr('max_file_mb', 10);
  bool get allowOffDayEntries => flag('allow_off_day_entries', true);
  List<String> get allowedExtensions => arr('allowed_extensions').map((e) => (Json.str(e) ?? '').toLowerCase()).toList();
}

class WorkCategory extends JsonModel {
  const WorkCategory(super.raw);

  int get id => intOr('id');
  String get name => text('name');
  String get code => text('code');
  String get description => text('description');

  /// Checked by the server when the entry is SUBMITTED (drafts may skip them).
  bool get requiresAttachment => flag('requires_attachment');
  bool get requiresLocation => flag('requires_location');
  bool get requiresProject => flag('requires_project');
}

class WorkOptions extends JsonModel {
  const WorkOptions(super.raw);

  List<WorkCategory> get categories => arr('categories').map((e) => WorkCategory(Json.map(e))).toList();
  WorkRules get rules => WorkRules(obj('rules'));
}

class WorkProjectTask extends JsonModel {
  const WorkProjectTask(super.raw);
  int get id => intOr('id');
  String get title => text('title');
  String get status => text('status');
}

/// A project I am allocated to, with my open tasks.
class WorkProject extends JsonModel {
  const WorkProject(super.raw);

  int get id => intOr('id');
  String get code => text('project_code');
  String get name => text('project_name');
  bool get isHead => flag('is_project_head');
  List<WorkProjectTask> get tasks => arr('tasks').map((e) => WorkProjectTask(Json.map(e))).toList();
}

class WorkFile extends JsonModel {
  const WorkFile(super.raw);

  int get id => intOr('id');
  String get name => text('name', 'File');
  int get sizeBytes => intOr('size_bytes');
  String get contentType => text('content_type');

  /// Already a full URL from the server.
  String? get url => str('url');

  bool get isImage => contentType.startsWith('image/');

  String get sizeLabel {
    final b = sizeBytes;
    if (b >= 1024 * 1024) return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
    if (b >= 1024) return '${(b / 1024).round()} KB';
    return '$b B';
  }
}

class WorkActions extends JsonModel {
  const WorkActions(super.raw);
  bool get canEdit => flag('can_edit');
  bool get canDelete => flag('can_delete');
  bool get canSubmit => flag('can_submit');
  bool get canWithdraw => flag('can_withdraw');
}

class WorkEntry extends JsonModel {
  const WorkEntry(super.raw);

  int get id => intOr('id');
  DateTime? get workDate => date('work_date');
  String get workDateText => text('work_date');

  /// DRAFT | SUBMITTED | APPROVED | RETURNED
  String get status => text('status').toUpperCase();
  String get statusDisplay => text('status_display', Json.humanize(status));

  String get title => text('title');
  String get description => text('description');

  /// "HH:MM"
  String get startTime => text('start_time');
  String get endTime => text('end_time');
  int get durationMinutes => intOr('duration_minutes');
  double get hours => dbl('hours');

  WorkCategory? get category => raw['category'] is Map ? WorkCategory(obj('category')) : null;
  int? get categoryId => Json.intOf(obj('category')['id']);
  int? get projectId => Json.intOf(obj('project')['id']);
  String get projectName => Json.str(obj('project')['project_name']) ?? '';
  String get projectCode => Json.str(obj('project')['project_code']) ?? '';
  int? get taskId => Json.intOf(obj('task')['id']);
  String get taskTitle => Json.str(obj('task')['title']) ?? '';

  bool get hasLocation => raw['location'] is Map;
  double? get latitude => Json.dblOf(obj('location')['latitude']);
  double? get longitude => Json.dblOf(obj('location')['longitude']);
  String get locationAddress => Json.str(obj('location')['address']) ?? '';

  List<WorkFile> get files => arr('attachments').map((e) => WorkFile(Json.map(e))).toList();

  bool get offDay => flag('off_day');
  String get dayType => text('day_type');
  String get attendanceStatus => text('attendance_status');

  DateTime? get submittedAt => date('submitted_at');
  String? get reviewedByName => str('reviewed_by_name');
  DateTime? get reviewedAt => date('reviewed_at');
  String get reviewComment => text('review_comment');

  WorkActions get actions => WorkActions(obj('actions'));

  bool get isReturned => status == 'RETURNED';
  bool get isApproved => status == 'APPROVED';

  /// "9:00 AM – 10:30 AM"
  String get timeRange => '${clock(startTime)} – ${clock(endTime)}';

  static String clock(String hhmm) {
    final p = hhmm.split(':');
    final h = int.tryParse(p.isNotEmpty ? p[0] : '');
    final m = int.tryParse(p.length > 1 ? p[1] : '');
    if (h == null || m == null) return hhmm.isEmpty ? '—' : hhmm;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h >= 12 ? 'PM' : 'AM'}';
  }
}

class WorkHistoryItem extends JsonModel {
  const WorkHistoryItem(super.raw);
  String get action => text('action');
  String get fromStatus => text('from_status');
  String get toStatus => text('to_status');
  String get comment => text('comment');
  String get byName => text('by_name');
  DateTime? get at => date('at');
}

/// `worklog/my/detail/`: the entry plus its history.
class WorkEntryDetail extends WorkEntry {
  const WorkEntryDetail(super.raw);
  List<WorkHistoryItem> get history => arr('history').map((e) => WorkHistoryItem(Json.map(e))).toList();
}
