import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/payroll_model.dart';

class PayrollService {
  PayrollService._();
  static final PayrollService instance = PayrollService._();

  final ApiService _api = ApiService.instance;

  Future<ApiResult<List<Payslip>>> payslips() async {
    final res = await _api.post(ApiConfig.payslips);
    final mapped = res.map((d) => Json.list(d).map((e) => Payslip(Json.map(e))).toList());
    if (mapped.ok) {
      mapped.data!.sort((a, b) {
        final x = a.periodEnd, y = b.periodEnd;
        if (x == null || y == null) return 0;
        return y.compareTo(x);
      });
    }
    return mapped;
  }

  Future<ApiResult<Payslip>> payslip(int payrollRecordId) async {
    final res = await _api.post(ApiConfig.payslipDetail, body: {'payroll_record_id': payrollRecordId});
    return res.map((d) => Payslip(Json.map(d)));
  }

  /// POST payroll/my/payslips/download/ -> the payslip PDF (binary, not JSON).
  /// Only `payroll_record_id` is sent; the backend knows the employee.
  Future<ApiResult<DownloadedFile>> downloadPayslip(int payrollRecordId) {
    return _api.postFile(ApiConfig.payslipDownload, body: {'payroll_record_id': payrollRecordId});
  }

  Future<ApiResult<SalaryAssignment>> salary() async {
    final res = await _api.post(ApiConfig.mySalary);
    return res.map((d) => SalaryAssignment(Json.map(d)));
  }
}
