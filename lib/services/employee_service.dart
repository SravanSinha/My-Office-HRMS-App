import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/employee_model.dart';

/// /employees/my-profile/ - cached after the first successful load.
class EmployeeService {
  EmployeeService._();
  static final EmployeeService instance = EmployeeService._();

  final ApiService _api = ApiService.instance;
  EmployeeProfile? profile;

  Future<ApiResult<EmployeeProfile>> load({bool force = false}) async {
    final cached = profile;
    if (cached != null && !force) {
      return ApiResult<EmployeeProfile>(ok: true, statusCode: 200, message: '', data: cached);
    }
    final res = (await _api.post(ApiConfig.employeeProfile)).map((d) => EmployeeProfile(Json.map(d)));
    if (res.ok) profile = res.data;
    return res;
  }

  void clear() => profile = null;
}
