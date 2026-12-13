import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/gatepass_model.dart';

class GatePassService {
  GatePassService._();
  static final GatePassService instance = GatePassService._();

  final ApiService _api = ApiService.instance;

  /// My passes (newest first) with the `rules` the request form depends on.
  Future<ApiResult<GatePassList>> mine({String? status}) async {
    final res = await _api.post(ApiConfig.gatePassMy, body: {
      if (status != null) 'status': status,
      'page': 1,
      'page_size': 100,
    });
    return res.map((d) => GatePassList(
          Json.list(d).map((e) => GatePass(Json.map(e))).toList(),
          GatePassRules(Json.map(res.envelope['rules'])),
        ));
  }

  /// [outTime] / [expectedReturnTime] are `HH:MM`. A 400 message explains the
  /// refusal (overlap, limit, leave that day, ...): show it as it is.
  Future<ApiResult<GatePass>> create({
    required String passDate,
    required String outTime,
    required bool returning,
    String? expectedReturnTime,
    required String passType,
    required String reason,
    String destination = '',
  }) async {
    final res = await _api.post(ApiConfig.gatePassCreate, body: {
      'pass_date': passDate,
      'out_time': outTime,
      'returning': returning,
      if (returning && expectedReturnTime != null) 'expected_return_time': expectedReturnTime,
      'pass_type': passType,
      'reason': reason.trim(),
      if (destination.trim().isNotEmpty) 'destination': destination.trim(),
    });
    return res.map((d) => GatePass(Json.map(d)));
  }

  Future<ApiResult<GatePass>> cancel(int id, {String reason = ''}) async {
    final res = await _api.post(ApiConfig.gatePassCancel, body: {
      'gate_pass_id': id,
      if (reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
    return res.map((d) => GatePass(Json.map(d)));
  }

  Future<ApiResult<GatePass>> markOut(int id, {double? latitude, double? longitude}) =>
      _mark(ApiConfig.gatePassMarkOut, id, latitude, longitude);

  Future<ApiResult<GatePass>> markIn(int id, {double? latitude, double? longitude}) =>
      _mark(ApiConfig.gatePassMarkIn, id, latitude, longitude);

  Future<ApiResult<GatePass>> _mark(String path, int id, double? lat, double? lng) async {
    final res = await _api.post(path, body: {
      'gate_pass_id': id,
      if (lat != null) 'latitude': lat.toStringAsFixed(6),
      if (lng != null) 'longitude': lng.toStringAsFixed(6),
    });
    return res.map((d) => GatePass(Json.map(d)));
  }

  Future<ApiResult<GatePass>> detail(int id) async {
    final res = await _api.post(ApiConfig.gatePassDetail, body: {'gate_pass_id': id});
    return res.map((d) => GatePass(Json.map(d)));
  }
}
