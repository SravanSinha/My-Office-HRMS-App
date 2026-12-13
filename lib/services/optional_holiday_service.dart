import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/optional_holiday_model.dart';

class OptionalHolidayService {
  OptionalHolidayService._();
  static final OptionalHolidayService instance = OptionalHolidayService._();

  final ApiService _api = ApiService.instance;

  /// Optional holidays of [year] for your branch, with the yearly quota.
  Future<ApiResult<OptionalAvailable>> available(int year) async {
    final res = await _api.post(ApiConfig.optionalAvailable, body: {'year': year});
    return res.map((d) => OptionalAvailable(
          Json.list(d).map((e) => OptionalHoliday(Json.map(e))).toList(),
          OptionalQuota(Json.map(res.envelope['quota'])),
        ));
  }

  Future<ApiResult<OptionalRequest>> request({required int holidayId, String reason = ''}) async {
    final res = await _api.post(ApiConfig.optionalRequest, body: {
      'holiday_id': holidayId,
      if (reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
    return res.map((d) => OptionalRequest(Json.map(d)));
  }

  Future<ApiResult<List<OptionalRequest>>> mine(int year) async {
    final res = await _api.post(ApiConfig.optionalMy, body: {'year': year});
    return res.map((d) => Json.list(d).map((e) => OptionalRequest(Json.map(e))).toList());
  }

  Future<ApiResult<OptionalRequest>> cancel(int requestId) async {
    final res = await _api.post(ApiConfig.optionalCancel, body: {'request_id': requestId});
    return res.map((d) => OptionalRequest(Json.map(d)));
  }
}
