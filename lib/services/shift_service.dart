import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/shift_model.dart';

class ShiftService {
  ShiftService._();
  static final ShiftService instance = ShiftService._();

  final ApiService _api = ApiService.instance;

  /// [includeInactive] true returns the full history (past shifts too).
  Future<ApiResult<MyShifts>> myShifts({bool includeInactive = false, String? dateFrom, String? dateTo}) async {
    final res = await _api.post(ApiConfig.myShifts, body: {
      'include_inactive': includeInactive,
      if (dateFrom != null) 'date_from': dateFrom,
      if (dateTo != null) 'date_to': dateTo,
    });
    return res.map((d) => MyShifts(Json.map(d)));
  }
}
