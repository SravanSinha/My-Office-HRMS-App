import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/activity_model.dart';

class ActivityService {
  ActivityService._();
  static final ActivityService instance = ActivityService._();

  final ApiService _api = ApiService.instance;

  /// Last 30 sign-ins, sign-outs, failed attempts and password changes, newest first.
  Future<ApiResult<List<SignInEvent>>> recent() async {
    final res = await _api.post(ApiConfig.auditMyActivity, body: const {});
    return res.map((d) => Json.list(d).map((e) => SignInEvent(Json.map(e))).toList());
  }
}
