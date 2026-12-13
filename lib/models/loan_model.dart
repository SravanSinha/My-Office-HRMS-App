import '../core/network/api_service.dart';

/// A loan / advance policy the employee may apply under.
class LoanPolicy extends JsonModel {
  const LoanPolicy(super.raw);

  int get id => intOr('id');
  String get name => text('name');

  /// ADVANCE | LOAN
  String get loanType => text('loan_type').toUpperCase();
  String get loanTypeLabel => text('loan_type_label', Json.humanize(loanType));
  bool get isAdvance => loanType == 'ADVANCE';
  String get description => text('description');
  int get maxInstallments => intOr('max_installments', 1);
  double get interestRate => dbl('interest_rate');

  Map<String, dynamic> get limits => obj('limits');

  /// Null when the policy has no cap.
  double? get maxAmount => Json.dblOf(limits['max_amount']);
  double? get monthlyGross => Json.dblOf(limits['monthly_gross']);
  int get minServiceMonths => Json.intOf(limits['min_service_months']) ?? 0;
  int get serviceMonths => Json.intOf(limits['service_months']) ?? 0;
  bool get serviceOk => serviceMonths >= minServiceMonths;
}

class LoanOptions {
  const LoanOptions(this.policies, this.openCount);
  final List<LoanPolicy> policies;
  final int openCount;
}

/// One row of an EMI schedule preview.
class LoanScheduleRow extends JsonModel {
  const LoanScheduleRow(super.raw);

  int get sequence => intOr('sequence');
  DateTime? get dueOn => date('due_on');
  double get principal => dbl('principal');
  double get interest => dbl('interest');
  double get amount => dbl('amount');
}

/// Result of `loans/my/preview/` (nothing is saved).
class LoanPreview extends JsonModel {
  const LoanPreview(super.raw);

  double get emi => dbl('emi');
  double get totalInterest => dbl('total_interest');
  double get totalPayable => dbl('total_payable');
  bool get eligible => flag('eligible');
  List<LoanScheduleRow> get schedule => arr('schedule').map((e) => LoanScheduleRow(Json.map(e))).toList();

  /// `problems` is `{field: [message]}`; one readable line each.
  List<String> get problems {
    final out = <String>[];
    obj('problems').forEach((k, v) {
      final text = v is List ? v.map((e) => e.toString()).join(' ') : v.toString();
      out.add(text);
    });
    return out;
  }
}

/// One recovery instalment of a loan.
class LoanInstallment extends JsonModel {
  const LoanInstallment(super.raw);

  int get sequence => intOr('sequence');
  DateTime? get dueOn => date('due_on');
  double get principal => dbl('principal');
  double get interest => dbl('interest');
  double get amount => dbl('amount');

  /// PENDING | PAID | SKIPPED | CANCELLED
  String get status => text('status').toUpperCase();
  DateTime? get paidOn => date('paid_on');
  String get note => text('note');
}

class LoanRepayment extends JsonModel {
  const LoanRepayment(super.raw);

  String get kind => text('kind');
  double get amount => dbl('amount');
  DateTime? get paidOn => date('paid_on');
  String get mode => text('mode');
  String get reference => text('reference');
  String get note => text('note');
  bool get isReversed => flag('is_reversed');
}

/// A loan / advance request (list row, and detail when the extras are present).
class Loan extends JsonModel {
  const Loan(super.raw);

  int get id => intOr('id');
  String get number => text('number');
  String get loanType => text('loan_type').toUpperCase();
  String get loanTypeLabel => text('loan_type_label', Json.humanize(loanType));
  bool get isAdvance => loanType == 'ADVANCE';
  String get policyName => Json.str(obj('policy')['name']) ?? '';
  double get amountRequested => dbl('amount_requested');
  int get installmentsRequested => intOr('installments_requested');
  double get amount => dbl('amount');
  int get installments => intOr('installments', 1);
  double get interestRate => dbl('interest_rate');
  double get emi => dbl('emi');
  double get outstanding => dbl('outstanding');

  /// PENDING | APPROVED | REJECTED | CANCELLED | ACTIVE | CLOSED
  String get status => text('status').toUpperCase();
  String get statusLabel => text('status_label', Json.humanize(status));
  DateTime? get firstDueOn => date('first_due_on');
  DateTime? get disbursedOn => date('disbursed_on');
  DateTime? get closedOn => date('closed_on');
  String get closedReason => text('closed_reason');
  DateTime? get createdAt => date('created_at');

  // ---- detail only
  String get reason => text('reason');
  String get reviewNote => text('review_note');
  String? get reviewedByName => str('reviewed_by_name');
  String? get disbursementMode => str('disbursement_mode');
  String? get disbursementReference => str('disbursement_reference');
  double get recovered => dbl('recovered');
  int get pendingInstallments => intOr('pending_installments');
  String? get perquisiteNote => str('perquisite_note');
  bool get canCancel => flag('can_cancel');
  bool get hasSchedule => raw['schedule'] is List;
  List<LoanInstallment> get schedule => arr('schedule').map((e) => LoanInstallment(Json.map(e))).toList();
  List<LoanRepayment> get repayments => arr('repayments').map((e) => LoanRepayment(Json.map(e))).toList();

  /// Share of the loan already recovered, 0..1.
  double get progress {
    final total = amount;
    if (total <= 0) return 0;
    final left = outstanding.clamp(0, total).toDouble();
    return 1 - left / total;
  }
}

class LoanList {
  const LoanList(this.loans, this.summary);
  final List<Loan> loans;
  final Map<String, dynamic> summary;

  int get active => Json.intOf(summary['active']) ?? 0;
  double get outstanding => Json.dblOf(summary['outstanding']) ?? 0;
  double get monthlyDeduction => Json.dblOf(summary['monthly_deduction']) ?? 0;
}
