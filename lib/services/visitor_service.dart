import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/visitor_model.dart';

class VisitorService {
  VisitorService._();
  static final VisitorService instance = VisitorService._();

  final ApiService _api = ApiService.instance;

  /// POST visitors/visit/my-visitors/. Without dates the backend returns the
  /// last 30 days up to today. Dates are yyyy-MM-dd.
  Future<ApiResult<List<MyVisit>>> myVisitors({String? fromDate, String? toDate}) async {
    final res = await _api.post(ApiConfig.myVisitors, body: {
      if (fromDate != null) 'from_date': fromDate,
      if (toDate != null) 'to_date': toDate,
    });
    return res.map((d) => Json.list(d).map((e) => MyVisit(Json.map(e))).toList());
  }
}
