import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/worklog_model.dart';

class WorklogService {
  WorklogService._();
  static final WorklogService instance = WorklogService._();

  final ApiService _api = ApiService.instance;

  Future<ApiResult<WorkOptions>> options() async {
    final res = await _api.post(ApiConfig.worklogCategories, body: const {});
    return res.map((d) => WorkOptions(Json.map(d)));
  }

  Future<ApiResult<List<WorkProject>>> projects() async {
    final res = await _api.post(ApiConfig.worklogProjects, body: const {});
    return res.map((d) => Json.list(d).map((e) => WorkProject(Json.map(e))).toList());
  }

  /// Entries between [from] and [to] (`YYYY-MM-DD`), newest day first.
  /// Reads every page (100 a page, up to 6 pages), so a month is complete.
  /// [status] is DRAFT, SUBMITTED, APPROVED or RETURNED; [offDayOnly] keeps
  /// work done on weekly offs, holidays and absent days.
  Future<ApiResult<List<WorkEntry>>> list({required String from, required String to, String? status, bool offDayOnly = false}) async {
    final all = <WorkEntry>[];
    ApiResult<List<WorkEntry>>? first;
    for (var page = 1; page <= 6; page++) {
      final res = await _api.post(ApiConfig.worklogList, body: {
        'from_date': from,
        'to_date': to,
        if (status != null) 'status': status,
        if (offDayOnly) 'off_day_only': true,
        'page': page,
        'page_size': 100,
      });
      final r = res.map((d) => Json.list(d).map((e) => WorkEntry(Json.map(e))).toList());
      first ??= r;
      if (!r.ok) return r;
      all.addAll(r.data ?? const []);
      final pages = Json.intOf(Json.map(res.envelope['pagination'])['total_pages']) ?? 1;
      if (page >= pages) break;
    }
    return ApiResult<List<WorkEntry>>(ok: true, statusCode: first!.statusCode, message: first.message, data: all, envelope: first.envelope);
  }

  Future<ApiResult<WorkEntryDetail>> detail(int entryId) async {
    final res = await _api.post(ApiConfig.worklogDetail, body: {'entry_id': entryId});
    return res.map((d) => WorkEntryDetail(Json.map(d)));
  }

  /// Multipart (files go under `attachments`, repeated). [submit] true sends
  /// the entry for verification straight away.
  Future<ApiResult<WorkEntry>> create({
    required Map<String, String> fields,
    List<String> filePaths = const [],
    bool submit = false,
  }) async {
    final res = await _api.post(
      ApiConfig.worklogCreate,
      fields: {...fields, 'submit': submit ? 'true' : 'false'},
      files: [for (final p in filePaths) UploadFile('attachments', p)],
    );
    return res.map((d) => WorkEntry(Json.map(d)));
  }

  /// Only DRAFT / RETURNED entries. Send the fields that should be set (an
  /// empty string clears category / project / task / description).
  Future<ApiResult<WorkEntry>> update({
    required int entryId,
    required Map<String, String> fields,
    List<String> filePaths = const [],
    List<int> removeAttachmentIds = const [],
    bool submit = false,
  }) async {
    final res = await _api.post(
      ApiConfig.worklogUpdate,
      fields: {
        ...fields,
        'entry_id': '$entryId',
        if (removeAttachmentIds.isNotEmpty) 'remove_attachment_ids': removeAttachmentIds.join(','),
        'submit': submit ? 'true' : 'false',
      },
      files: [for (final p in filePaths) UploadFile('attachments', p)],
    );
    return res.map((d) => WorkEntry(Json.map(d)));
  }

  Future<ApiResult<WorkEntry>> submit(int entryId) async {
    final res = await _api.post(ApiConfig.worklogSubmit, body: {'entry_id': entryId});
    return res.map((d) => WorkEntry(Json.map(d)));
  }

  /// Submits every draft / returned entry of the day, all or nothing. On a
  /// failure `errors['entries']` says what each entry is missing.
  Future<ApiResult<dynamic>> submitDay(String workDate) =>
      _api.post(ApiConfig.worklogSubmitDay, body: {'work_date': workDate});

  Future<ApiResult<WorkEntry>> withdraw(int entryId) async {
    final res = await _api.post(ApiConfig.worklogWithdraw, body: {'entry_id': entryId});
    return res.map((d) => WorkEntry(Json.map(d)));
  }

  Future<ApiResult<dynamic>> delete(int entryId) =>
      _api.post(ApiConfig.worklogDelete, body: {'entry_id': entryId});
}
