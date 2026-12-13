import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/expense_model.dart';

class ExpenseService {
  ExpenseService._();
  static final ExpenseService instance = ExpenseService._();

  final ApiService _api = ApiService.instance;

  /// Multipart. The client never sends an employee id.
  Future<ApiResult<Reimbursement>> create({
    required String title,
    String? description,
    required String expenseType,
    required String amount,
    required String expenseDate, // YYYY-MM-DD
    int? projectId,
    String? payeeUpiId,
    List<String> documentPaths = const [],
  }) async {
    final res = await _api.post(
      ApiConfig.reimbursementCreate,
      fields: {
        'title': title,
        if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
        'expense_type': expenseType,
        'amount': amount,
        'expense_date': expenseDate,
        if (projectId != null) 'project': projectId,
        if (payeeUpiId != null && payeeUpiId.trim().isNotEmpty) 'payee_upi_id': payeeUpiId.trim(),
      },
      files: [for (final p in documentPaths) UploadFile('documents', p)],
    );
    return res.map((d) => Reimbursement(Json.map(d)));
  }

  Future<ApiResult<List<Reimbursement>>> mine({String? status, String? expenseType, String? search}) async {
    final res = await _api.post(ApiConfig.reimbursementsMy, body: {
      if (status != null) 'status': status,
      if (expenseType != null) 'expense_type': expenseType,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    });
    return res.map((d) => Json.list(d).map((e) => Reimbursement(Json.map(e))).toList());
  }

  Future<ApiResult<Reimbursement>> detail(int id) async {
    final res = await _api.post(ApiConfig.reimbursementDetail, body: {'reimbursement_id': id});
    return res.map((d) => Reimbursement(Json.map(d)));
  }

  Future<ApiResult<Reimbursement>> cancel(int id) async {
    final res = await _api.post(ApiConfig.reimbursementCancel, body: {'reimbursement_id': id});
    return res.map((d) => Reimbursement(Json.map(d)));
  }
}
