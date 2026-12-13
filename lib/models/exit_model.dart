import '../core/network/api_service.dart';

class ExitChecklistItem extends JsonModel {
  const ExitChecklistItem(super.raw);

  int get id => intOr('id');
  String get title => text('title');
  String get owner => text('owner');

  /// PENDING | DONE | NOT_APPLICABLE
  String get status => text('status').toUpperCase();
  String get note => text('note');
  String? get doneByName => str('done_by_name');
  DateTime? get doneAt => date('done_at');
  bool get isPending => status == 'PENDING';
}

class SettlementLine extends JsonModel {
  const SettlementLine(super.raw);

  String get name => text('name');

  /// EARNING | DEDUCTION
  String get lineType => text('line_type').toUpperCase();
  double get amount => dbl('amount');
  bool get isDeduction => lineType == 'DEDUCTION';
  String? get explanation => Json.str(Json.map(raw['details'])['explanation']);
}

/// Full & final settlement summary of an exit.
class FnfSettlement extends JsonModel {
  const FnfSettlement(super.raw);

  /// DRAFT | APPROVED | PAID
  String get status => text('status').toUpperCase();
  double get totalEarnings => dbl('total_earnings');
  double get totalDeductions => dbl('total_deductions');

  /// Below zero = you owe the organization.
  double get netPayable => dbl('net_payable');
  DateTime? get dueDate => date('due_date');
  DateTime? get paidOn => date('paid_on');
  String? get paymentMode => str('payment_mode');
  String? get paymentReference => str('payment_reference');
  List<String> get warnings => arr('warnings').map((e) => e.toString()).toList();
  List<SettlementLine> get lines => arr('lines').map((e) => SettlementLine(Json.map(e))).toList();
}

/// A resignation / exit (`exits/my/*`).
class ExitRequest extends JsonModel {
  const ExitRequest(super.raw);

  int get id => intOr('id');
  String get exitType => text('exit_type').toUpperCase();
  String get reasonCategory => text('reason_category');
  String get reason => text('reason');
  DateTime? get submittedOn => date('submitted_on');
  int get noticeDays => intOr('notice_days');
  DateTime? get requestedLastDay => date('requested_last_day');
  DateTime? get lastWorkingDay => date('last_working_day');
  int get noticeShortfallDays => intOr('notice_shortfall_days');
  bool get noticeRecoveryWaived => flag('notice_recovery_waived');

  /// PENDING | APPROVED | REJECTED | WITHDRAWN | COMPLETED
  String get status => text('status').toUpperCase();
  String? get reviewedByName => str('reviewed_by_name');
  String get reviewNote => text('review_note');
  DateTime? get completedOn => date('completed_on');

  /// DRAFT | APPROVED | PAID | null
  String? get settlementStatus => str('settlement_status')?.toUpperCase();
  bool get settlementReady => settlementStatus == 'APPROVED' || settlementStatus == 'PAID';

  /// Open = still running (can start no new one).
  bool get isOpen => status == 'PENDING' || status == 'APPROVED';
  bool get canWithdraw => status == 'PENDING';

  List<ExitChecklistItem> get checklist => arr('checklist').map((e) => ExitChecklistItem(Json.map(e))).toList();
  int get checklistPending => intOr('checklist_pending');
  FnfSettlement? get settlement => raw['settlement'] is Map ? FnfSettlement(obj('settlement')) : null;

  Map<String, dynamic> get employee => obj('employee');
  String get employeeName => Json.str(employee['name']) ?? '';
}

class ExitReason {
  const ExitReason(this.code, this.label);
  final String code;
  final String label;
}

class ExitRules extends JsonModel {
  const ExitRules(super.raw);

  bool get allowResignation => flag('allow_resignation', true);
  int get noticeDays => intOr('notice_days');
  List<ExitReason> get reasons => arr('reasons')
      .map((e) => Json.map(e))
      .map((m) => ExitReason(Json.str(m['code']) ?? '', Json.str(m['label']) ?? ''))
      .where((r) => r.code.isNotEmpty)
      .toList();
}

class ExitStatusData {
  const ExitStatusData(this.exit, this.rules);
  final ExitRequest? exit;
  final ExitRules rules;
}
