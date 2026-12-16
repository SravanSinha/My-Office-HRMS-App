import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/leave_model.dart';

class LeaveService {
  LeaveService._();
  static final LeaveService instance = LeaveService._();

  final ApiService _api = ApiService.instance;

  Future<ApiResult<List<LeaveType>>> types() async {
    final res = await _api.post(ApiConfig.leaveTypes);
    return res.map((d) => Json.list(d).map((e) => LeaveType(Json.map(e))).where((t) => t.appliesToMe).toList());
  }

  Future<ApiResult<List<LeaveBalance>>> balances({int? leaveYear, int? leaveTypeId}) async {
    final res = await _api.post(ApiConfig.leaveBalances, body: {
      if (leaveYear != null) 'leave_year': leaveYear,
      if (leaveTypeId != null) 'leave_type_id': leaveTypeId,
    });
    return res.map((d) => Json.list(d).map((e) => LeaveBalance(Json.map(e))).toList());
  }

  Future<ApiResult<LeaveApplication>> apply({
    required int leaveTypeId,
    required String startDate,
    required String endDate,
    required String reason,
  }) async {
    final res = await _api.post(ApiConfig.leaveApply, body: {
      'leave_type_id': leaveTypeId,
      'start_date': startDate,
      'end_date': endDate,
      'reason': reason,
    });
    return res.map((d) => LeaveApplication(Json.map(d)));
  }

  Future<ApiResult<List<LeaveApplication>>> myApplications({String? status}) async {
    final res = await _api.post(ApiConfig.leaveMine, body: {
      if (status != null) 'status': status,
    });
    return res.map((d) => Json.list(d).map((e) => LeaveApplication(Json.map(e))).toList());
  }

  Future<ApiResult<LeaveApplication>> cancel(int applicationId) async {
    final res = await _api.post(ApiConfig.leaveCancel, body: {'application_id': applicationId});
    return res.map((d) => LeaveApplication(Json.map(d)));
  }
}
