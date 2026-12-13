import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/project_model.dart';

class ProjectService {
  ProjectService._();
  static final ProjectService instance = ProjectService._();

  final ApiService _api = ApiService.instance;

  List<ProjectAllocation> _projects(dynamic d) =>
      Json.list(Json.map(d)['projects']).map((e) => ProjectAllocation(Json.map(e))).toList();

  Future<ApiResult<List<ProjectAllocation>>> myProjects() async =>
      (await _api.post(ApiConfig.myProjects)).map(_projects);

  /// Only the projects where I am the active head.
  Future<ApiResult<List<ProjectAllocation>>> myProjectsAsHead() async =>
      (await _api.post(ApiConfig.myProjectsAsHead)).map(_projects);

  Future<ApiResult<ProjectDetail>> projectDetail(int projectId) async {
    final res = await _api.post(ApiConfig.myProjectDetail, body: {'project_id': projectId});
    return res.map((d) => ProjectDetail(Json.map(d)));
  }

  Future<ApiResult<List<TaskModel>>> myTasks({String? status, int? projectId, String? search}) async {
    final res = await _api.post(ApiConfig.myTasks, body: {
      if (status != null) 'status': status,
      if (projectId != null) 'project_id': projectId,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    });
    return res.map((d) => Json.list(Json.map(d)['tasks']).map((e) => TaskModel(Json.map(e))).toList());
  }

  Future<ApiResult<TaskModel>> taskDetail(int taskId) async {
    final res = await _api.post(ApiConfig.taskDetail, body: {'task_id': taskId});
    return res.map((d) => TaskModel(Json.map(d)));
  }

  Future<ApiResult<TaskModel>> updateStatus({
    required int taskId,
    required String status,
    String? actualHours,
  }) async {
    final res = await _api.post(ApiConfig.taskStatusUpdate, body: {
      'task_id': taskId,
      'status': status,
      if (actualHours != null && actualHours.trim().isNotEmpty) 'actual_hours': actualHours.trim(),
    });
    return res.map((d) => TaskModel(Json.map(d)));
  }

  // ---------------------------------------------------------------------------
  // Project head endpoints (same endpoints as admin, scoped to my project)
  // ---------------------------------------------------------------------------

  /// All tasks of a project I head, including unassigned ones.
  Future<ApiResult<List<TaskModel>>> taskList({
    int? projectId,
    String? status,
    String? priority,
    int? assignedToId,
    String? search,
  }) async {
    final res = await _api.post(ApiConfig.taskList, body: {
      if (projectId != null) 'project_id': projectId,
      if (status != null) 'status': status,
      if (priority != null) 'priority': priority,
      if (assignedToId != null) 'assigned_to_id': assignedToId,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    });
    return res.map((d) => Json.list(d).map((e) => TaskModel(Json.map(e))).toList());
  }

  Future<ApiResult<TaskModel>> createTask({
    required int projectId,
    required String title,
    String? description,
    required String priority,
    required int assignedTo,
    String? dueDate,
    String? estimatedHours,
  }) async {
    final res = await _api.post(ApiConfig.taskCreate, body: {
      'project': projectId,
      'title': title.trim(),
      if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
      'priority': priority,
      'assigned_to': assignedTo,
      if (dueDate != null) 'due_date': dueDate,
      if (estimatedHours != null && estimatedHours.trim().isNotEmpty) 'estimated_hours': estimatedHours.trim(),
    });
    return res.map((d) => TaskModel(Json.map(d)));
  }

  /// Status is changed through [updateStatus], never here.
  Future<ApiResult<TaskModel>> updateTask({
    required int taskId,
    required String title,
    String? description,
    required String priority,
    required int assignedTo,
    String? dueDate,
    String? estimatedHours,
    String? actualHours,
  }) async {
    final res = await _api.post(ApiConfig.taskUpdate, body: {
      'task_id': taskId,
      'title': title.trim(),
      if (description != null) 'description': description.trim(),
      'priority': priority,
      'assigned_to': assignedTo,
      if (dueDate != null) 'due_date': dueDate,
      if (estimatedHours != null && estimatedHours.trim().isNotEmpty) 'estimated_hours': estimatedHours.trim(),
      if (actualHours != null && actualHours.trim().isNotEmpty) 'actual_hours': actualHours.trim(),
    });
    return res.map((d) => TaskModel(Json.map(d)));
  }

  Future<ApiResult<dynamic>> deactivateTask(int taskId) =>
      _api.post(ApiConfig.taskDeactivate, body: {'task_id': taskId});

  // ---------------------------------------------------------------------------
  // Project id lookup
  // ---------------------------------------------------------------------------

  Map<String, int>? _idsByName;

  /// `/my-projects/` rows carry `id` = the ALLOCATION id. The project id is
  /// read from `project_id` when the backend sends it (preferred). For an older
  /// backend it is recovered from tasks (matched by project name); returns null
  /// when it cannot be found safely.
  Future<int?> resolveProjectId(ProjectAllocation a, {bool isHead = false}) async {
    final direct = a.projectId;
    if (direct != null) return direct;
    final key = a.name.trim().toLowerCase();
    if (_idsByName?.containsKey(key) ?? false) return _idsByName![key];

    final found = <String, int>{};
    final ambiguous = <String>{};
    void add(Iterable<TaskModel> tasks) {
      for (final t in tasks) {
        final id = t.projectId;
        final k = t.projectName.trim().toLowerCase();
        if (id == null || k.isEmpty) continue;
        if (found.containsKey(k) && found[k] != id) ambiguous.add(k);
        found[k] = id;
      }
    }

    final mine = await myTasks();
    add(mine.data ?? const <TaskModel>[]);
    if (isHead && !found.containsKey(key)) {
      final all = await taskList(); // heads get all tasks of their projects
      add(all.data ?? const <TaskModel>[]);
    }
    for (final k in ambiguous) {
      found.remove(k);
    }
    _idsByName = {...?_idsByName, ...found};
    return found[key];
  }
}
