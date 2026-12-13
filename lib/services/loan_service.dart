import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/loan_model.dart';

class LoanService {
  LoanService._();
  static final LoanService instance = LoanService._();

  final ApiService _api = ApiService.instance;

  /// Policies the employee can apply under, with their own limits.
  Future<ApiResult<LoanOptions>> options() async {
    final res = await _api.post(ApiConfig.loanOptions, body: const {});
    return res.map((d) {
      final m = Json.map(d);
      return LoanOptions(
        Json.list(m['policies']).map((e) => LoanPolicy(Json.map(e))).toList(),
        Json.intOf(m['open_count']) ?? 0,
      );
    });
  }

  /// Nothing is saved. `eligible` and `problems` say whether it would be accepted.
  Future<ApiResult<LoanPreview>> preview({
    required int policyId,
    required String amount,
    required int installments,
  }) async {
    final res = await _api.post(ApiConfig.loanPreview, body: {
      'policy_id': policyId,
      'amount': amount,
      'installments': installments,
    });
    return res.map((d) => LoanPreview(Json.map(d)));
  }

  Future<ApiResult<Loan>> apply({
    required int policyId,
    required String amount,
    required int installments,
    required String reason,
  }) async {
    final res = await _api.post(ApiConfig.loanApply, body: {
      'policy_id': policyId,
      'amount': amount,
      'installments': installments,
      'reason': reason.trim(),
    });
    return res.map((d) => Loan(Json.map(d)));
  }

  Future<ApiResult<LoanList>> mine({String? status}) async {
    final res = await _api.post(ApiConfig.loanMyList, body: {
      if (status != null) 'status': status,
    });
    return res.map((d) {
      final m = Json.map(d);
      return LoanList(
        Json.list(m['loans']).map((e) => Loan(Json.map(e))).toList(),
        Json.map(m['summary']),
      );
    });
  }

  Future<ApiResult<Loan>> detail(int id) async {
    final res = await _api.post(ApiConfig.loanMyDetail, body: {'loan_id': id});
    return res.map((d) => Loan(Json.map(d)));
  }

  /// Only a pending request can be cancelled.
  Future<ApiResult<Loan>> cancel(int id) async {
    final res = await _api.post(ApiConfig.loanMyCancel, body: {'loan_id': id});
    return res.map((d) => Loan(Json.map(d)));
  }
}
