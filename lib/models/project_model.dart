import '../core/network/api_service.dart';
import 'communication_model.dart';

/// A row of /projects/my-projects/. Note: `id` is the ALLOCATION id.
class ProjectAllocation extends JsonModel {
  const ProjectAllocation(super.raw);

  int get allocationId => intOr('id');

  /// Present only if the backend includes it in the list row.
  int? get projectId => intOrNull('project_id') ?? intOrNull('project');

  String get name => text('project_name');
  String get status => text('project_status');
  String get priority => text('project_priority');
  String get clientName => text('client_name');
  String get role => text('project_role');
  double get allocation => dbl('allocation_percentage');
  DateTime? get startDate => date('start_date');
  DateTime? get endDate => date('end_date');
  bool get isHead => flag('is_project_head');
  String? get notes => str('notes');
}

class TeamMember extends JsonModel {
  const TeamMember(super.raw);

  int get employeeId => intOr('employee_id');
  String get employeeCode => text('employee_code');
  String get name => text('name');
  String? get designation => str('designation');
  String get role => text('project_role');
  double? get allocation => dblOrNull('allocation_percentage');
  bool get isHead => flag('is_project_head');
}

/// From /projects/my-project-detail/.
class ProjectDetail extends JsonModel {
  const ProjectDetail(super.raw);

  int get id => intOr('id');
  String get code => text('project_code');
  String get name => text('project_name');
  String get clientName => text('client_name');
  String? get projectType => str('project_type');
  String? get description => str('description');
  DateTime? get startDate => date('start_date');
  DateTime? get endDate => date('end_date');
  DateTime? get deadline => date('deadline');
  String get priority => text('priority');
  String get status => text('status');
  String? get liveUrl => str('live_url');

  /// Files attached to the project (id, title, file, description, created_at).
  List<AttachmentFile> get documents => arr('documents').map((e) => AttachmentFile(Json.map(e))).toList();

  TeamMember? get head {
    final h = obj('project_head');
    return h.isEmpty ? null : TeamMember(h);
  }

  List<TeamMember> get team => arr('team').map((e) => TeamMember(Json.map(e))).toList();

  Map<String, dynamic> get myRole => obj('my_role');
  bool get iAmHead => Json.boolOf(myRole['is_project_head']);
  String? get myProjectRole => Json.str(myRole['project_role']);
  double? get myAllocation => Json.dblOf(myRole['allocation_percentage']);
}

class TaskModel extends JsonModel {
  const TaskModel(super.raw);

  int get id => intOr('id');
  /// List rows carry project_id / project_name; the detail, create, update and
  /// status responses carry the same data inside `project_details`.
  Map<String, dynamic> get _project => obj('project_details');
  int? get projectId => intOrNull('project_id') ?? intOrNull('project') ?? Json.intOf(_project['id']);
  String get projectName => text('project_name', Json.str(_project['project_name']) ?? '');
  String get projectCode => text('project_code', Json.str(_project['project_code']) ?? '');
  String get title => text('title');
  String? get description => str('description');
  String get status => text('status').toUpperCase();
  String get priority => text('priority');
  DateTime? get dueDate => date('due_date');
  double? get estimatedHours => dblOrNull('estimated_hours');
  double? get actualHours => dblOrNull('actual_hours');
  DateTime? get completedAt => date('completed_at');
  DateTime? get createdAt => date('created_at');

  /// `assigned_to_details` (list / detail endpoints). Absent or null when the
  /// task has no assignee yet (admins can create unassigned tasks).
  Map<String, dynamic> get assignee => obj('assigned_to_details');
  int? get assigneeId => Json.intOf(assignee['id']);
  String? get assigneeName => Json.str(assignee['name']);
  String? get assigneeDesignation => Json.str(assignee['designation']);
  String? get assigneeDepartment => Json.str(assignee['department']);
  bool get isUnassigned => assignee.isEmpty;

  // ---- task rating (batch 47) ----
  int? get rating => intOrNull('rating');
  bool? get onTime => raw['on_time'] == null ? null : flag('on_time');
  String? get ratingComment => str('rating_comment');
  DateTime? get ratedAt => date('rated_at');
  String? get ratedByName => str('rated_by_name');

  bool get isOverdue {
    final d = dueDate;
    if (d == null || status == 'DONE') return false;
    final now = DateTime.now();
    return d.isBefore(DateTime(now.year, now.month, now.day));
  }
}
