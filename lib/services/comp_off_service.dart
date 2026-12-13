import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/comp_off_model.dart';

class CompOffService {
  CompOffService._();
  static final CompOffService instance = CompOffService._();

  final ApiService _api = ApiService.instance;

  /// My requests plus the `summary` (enabled, available days, expiring soon).
  Future<ApiResult<CompOffData>> mine() async {
    final res = await _api.post(ApiConfig.compOffMy);
    return res.map((d) => CompOffData(
          Json.list(d).map((e) => CompOffRequest(Json.map(e))).toList(),
          CompOffSummary(Json.map(res.envelope['summary'])),
        ));
  }

  /// [workDate] is `YYYY-MM-DD`: a weekly off or holiday you worked.
  Future<ApiResult<CompOffRequest>> request({required String workDate, String reason = ''}) async {
    final res = await _api.post(ApiConfig.compOffRequest, body: {
      'work_date': workDate,
      if (reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
    return res.map((d) => CompOffRequest(Json.map(d)));
  }

  Future<ApiResult<CompOffRequest>> cancel(int requestId) async {
    final res = await _api.post(ApiConfig.compOffCancel, body: {'request_id': requestId});
    return res.map((d) => CompOffRequest(Json.map(d)));
  }
}
