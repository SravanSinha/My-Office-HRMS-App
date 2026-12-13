import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/dashboard_model.dart';

/// One call fills the whole home screen. The server decides which widgets the
/// signed-in user may see (`available_widgets`).
class DashboardService {
  DashboardService._();
  static final DashboardService instance = DashboardService._();

  final ApiService _api = ApiService.instance;

  /// [month] is `YYYY-MM`; [widgets] limits the response to those keys.
  Future<ApiResult<DashboardData>> load({String? month, List<String>? widgets}) async {
    final res = await _api.post(ApiConfig.dashboard, body: {
      if (month != null) 'month': month,
      if (widgets != null && widgets.isNotEmpty) 'widgets': widgets,
    });
    return res.map((d) => DashboardData(Json.map(d)));
  }
}
