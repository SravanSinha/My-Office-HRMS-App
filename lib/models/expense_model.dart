import '../config/api_config.dart';
import '../core/network/api_service.dart';

/// The 13 expense types from the API document (value, label).
const List<(String, String)> kExpenseTypes = [
  ('food', 'Food'),
  ('travel', 'Travel'),
  ('utilities', 'Utilities'),
  ('rent', 'Rent'),
  ('software', 'Software'),
  ('cloud', 'Cloud'),
  ('equipment', 'Equipment'),
  ('office', 'Office'),
  ('maintenance', 'Maintenance'),
  ('telephone', 'Telephone'),
  ('marketing', 'Marketing'),
  ('professional_services', 'Professional services'),
  ('other', 'Other'),
];

class ReimbursementDocument extends JsonModel {
  const ReimbursementDocument(super.raw);

  int get id => intOr('id');
  String get title => text('title', 'Receipt');
  String? get url => ApiConfig.mediaUrl(str('file'));
  String? get description => str('description');
  DateTime? get createdAt => date('created_at');

  bool get isImage {
    final n = (str('file') ?? title).toLowerCase();
    return const ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.heic'].any(n.endsWith);
  }
}

/// A reimbursement claim. The list endpoint returns a subset of the fields;
/// the detail endpoint returns all of them.
class Reimbursement extends JsonModel {
  const Reimbursement(super.raw);

  int get id => intOr('id');
  String get number => text('reimbursement_number');
  String get title => text('title');
  String? get description => str('description');
  String get expenseType => text('expense_type');
  String get expenseTypeDisplay => text('expense_type_display', expenseType);
  double get amount => dbl('amount');
  DateTime? get expenseDate => date('expense_date');
  int? get projectId => intOrNull('project');
  String? get projectName => str('project_name');
  String? get projectCode => str('project_code');
  String? get payeeUpiId => str('payee_upi_id');
  String? get payeeName => str('payee_name');

  /// Only present when APPROVED. It opens on the admin's phone, so the
  /// employee app only displays it.
  String? get upiLink => str('upi_link');

  /// PENDING | APPROVED | REJECTED | PAID | CANCELLED
  String get status => text('status').toUpperCase();
  bool get canCancel => status == 'PENDING';

  DateTime? get reviewedAt => date('reviewed_at');
  String? get reviewNotes => str('review_notes');
  String? get rejectionReason => str('rejection_reason');

  /// `reviewed_by_details` / `paid_by_details` have no documented shape, so
  /// the first recognisable name-like field is used.
  String? get reviewedBy => _person(obj('reviewed_by_details'));
  String? get paidBy => _person(obj('paid_by_details'));

  DateTime? get paymentDate => date('payment_date');
  String? get paymentMethodDisplay => str('payment_method_display') ?? str('payment_method');
  String? get paymentReference => str('payment_reference');
  DateTime? get createdAt => date('created_at');

  List<ReimbursementDocument> get documents =>
      arr('documents').map((e) => ReimbursementDocument(Json.map(e))).toList();

  static String? _person(Map<String, dynamic> m) {
    for (final k in const ['full_name', 'name', 'email', 'username']) {
      final v = Json.str(m[k]);
      if (v != null) return v;
    }
    return null;
  }
}
