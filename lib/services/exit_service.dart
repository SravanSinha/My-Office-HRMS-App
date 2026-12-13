import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/exit_model.dart';

class ExitService {
  ExitService._();
  static final ExitService instance = ExitService._();

  final ApiService _api = ApiService.instance;

  /// My latest exit (null when none) plus the notice rules.
  Future<ApiResult<ExitStatusData>> status() async {
    final res = await _api.post(ApiConfig.exitStatus);
    return res.map((d) => ExitStatusData(
          d is Map ? ExitRequest(Json.map(d)) : null,
          ExitRules(Json.map(res.envelope['rules'])),
        ));
  }

  Future<ApiResult<ExitRequest>> resign({
    required String reasonCategory,
    required String reason,
    String? requestedLastDay,
  }) async {
    final res = await _api.post(ApiConfig.exitResign, body: {
      'reason_category': reasonCategory,
      'reason': reason.trim(),
      if (requestedLastDay != null) 'requested_last_day': requestedLastDay,
    });
    return res.map((d) => ExitRequest(Json.map(d)));
  }

  Future<ApiResult<ExitRequest>> withdraw(int exitId, {String note = ''}) async {
    final res = await _api.post(ApiConfig.exitWithdraw, body: {
      'exit_id': exitId,
      if (note.trim().isNotEmpty) 'note': note.trim(),
    });
    return res.map((d) => ExitRequest(Json.map(d)));
  }

  /// PDF of the full & final settlement, once approved.
  Future<ApiResult<DownloadedFile>> settlementPdf() => _api.postFile(ApiConfig.exitSettlement);
}
