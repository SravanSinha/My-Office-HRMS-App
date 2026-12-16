import '../core/network/api_service.dart';

class PayslipLine extends JsonModel {
  const PayslipLine(super.raw);

  int get id => intOr('id');
  String get code => text('component_code');
  String get name => text('component_name');
  String get type => text('component_type').toUpperCase();
  double get amount => dbl('amount');

  /// How the amount was worked out ("12% of ₹15,000 = ₹1,800"): PF, ESI, PT,
  /// LWF and automatic TDS lines carry it in `calculation_details.explanation`.
  String? get explanation => Json.str(obj('calculation_details')['explanation']);

  /// A one-time addition or deduction (bonus, referral reward, recovery...).
  bool get isOneTime => obj('calculation_details').containsKey('adjustment_id');

  /// Structure deductions are reduced in a month with loss of pay; the backend
  /// keeps the full monthly amount in `calculation_details.full_amount`.
  double get fullAmount => Json.dblOf(obj('calculation_details')['full_amount']) ?? amount;

  /// Pay for working on weekly offs / holidays (batch 44).
  bool get isOffDayPay => code.toUpperCase() == 'OFF_DAY_PAY';
  List<OffDayPay> get offDays => Json.list(obj('calculation_details')['days']).map((e) => OffDayPay(Json.map(e))).toList();
}

class OffDayPay extends JsonModel {
  const OffDayPay(super.raw);
  DateTime? get day => date('date');
  String get dayType => Json.humanize(text('day_type', 'OFF_DAY'));
  double get days => dbl('days', 1);
  double get multiplier => dbl('multiplier', 1);
  double get amount => dbl('amount');
}

class PayslipPayment extends JsonModel {
  const PayslipPayment(super.raw);

  int get id => intOr('id');
  double get amount => dbl('amount');
  DateTime? get paymentDate => date('payment_date');
  String get mode => text('payment_mode');
  String? get reference => str('transaction_reference');
  String? get notes => str('notes');
}

/// A payslip (payroll record) from /payroll/my/payslips/.
class Payslip extends JsonModel {
  const Payslip(super.raw);

  int get id => intOr('id');
  String get monthLabel => text('payroll_month');
  DateTime? get periodStart => date('period_start');
  DateTime? get periodEnd => date('period_end');

  /// Year used for the year filter.
  int get year => (periodEnd ?? periodStart)?.year ?? 0;

  double get presentDays => dbl('present_days');
  double get halfDays => dbl('half_days');
  double get absentDays => dbl('absent_days');
  double get paidLeaveDays => dbl('paid_leave_days');
  double get unpaidLeaveDays => dbl('unpaid_leave_days');
  double get holidayDays => dbl('holiday_days');
  double get weeklyOffDays => dbl('weekly_off_days');
  double get overtimeHours => dbl('overtime_hours');

  double get monthlySalary => dbl('monthly_salary');
  double get perDayRate => dbl('per_day_rate');

  double get pfEmployee => dbl('pf_employee');
  double get vpfEmployee => dbl('vpf_employee');
  double get pfEmployer => dbl('pf_employer');
  int get lateMinutes => intOr('late_minutes');
  double get eps => dbl('eps');
  double get edli => dbl('edli');
  double get esiEmployee => dbl('esi_employee');
  double get esiEmployer => dbl('esi_employer');
  double get pt => dbl('pt');
  double get tds => dbl('tds');
  double get lwfEmployee => dbl('lwf_employee');
  double get lwfEmployer => dbl('lwf_employer');
  double get otherDeductions => dbl('other_deductions');

  double get gross => dbl('gross_earnings');
  double get totalDeductions => dbl('total_deductions');
  double get net => dbl('net');

  String get paymentStatus => text('payment_status');
  double get paidAmount => dbl('paid_amount');
  double get remaining => dbl('remaining');

  bool get requiresReview => flag('requires_review');
  String? get reviewNotes => str('review_notes');
  String? get generationNotes => str('generation_notes');

  /// Calculation snapshot. The keys below are only set when the company uses
  /// weekly-off credit or late / overtime offset.
  Map<String, dynamic> get breakdown => obj('breakdown');
  double get weeklyOffWorkedDays => Json.dblOf(breakdown['weekly_off_worked_days']) ?? 0;
  double get weeklyOffCreditDays => Json.dblOf(breakdown['weekly_off_credit_days']) ?? 0;
  double get absentDaysBeforeAdjustment => Json.dblOf(breakdown['absent_days_before_adjustment']) ?? 0;
  int get lateOvertimeAdjustedMinutes => Json.intOf(breakdown['late_overtime_adjusted_minutes']) ?? 0;

  List<PayslipLine> get lines => arr('line_items').map((e) => PayslipLine(Json.map(e))).toList();
  List<PayslipPayment> get payments => arr('payments').map((e) => PayslipPayment(Json.map(e))).toList();
}

/// From /payroll/my/salary/.
class SalaryAssignment extends JsonModel {
  const SalaryAssignment(super.raw);

  String get structureName => text('salary_structure_name');
  double? get annualCtc => dblOrNull('annual_ctc');
  double? get monthlyGross => dblOrNull('monthly_gross');
  DateTime? get effectiveFrom => date('effective_from');
  DateTime? get effectiveTo => date('effective_to');
  String? get reason => str('reason');
}
