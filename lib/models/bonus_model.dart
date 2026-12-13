import '../core/network/api_service.dart';

/// One monthly entry of a bonus balance (accrual, payout, forfeit, adjustment).
class BonusEntry extends JsonModel {
  const BonusEntry(super.raw);

  /// ACCRUAL | PAYOUT | FORFEIT | ADJUST
  String get type => text('entry_type').toUpperCase();
  double get amount => dbl('amount');
  DateTime? get entryDate => date('entry_date');
  DateTime? get periodStart => date('period_start');
  DateTime? get periodEnd => date('period_end');
  String get note => text('note');
}

/// One accrual plan with the employee's balance.
class BonusAccrual extends JsonModel {
  const BonusAccrual(super.raw);

  Map<String, dynamic> get plan => obj('plan');
  String get name => Json.str(plan['name']) ?? 'Bonus';

  /// Month number (1-12) the balance is paid, when the plan has one.
  int? get payoutMonth => Json.intOf(plan['payout_month']);
  String get accrualMode => Json.str(plan['accrual_mode']) ?? '';
  double get accrualValue => Json.dblOf(plan['accrual_value']) ?? 0;

  Map<String, dynamic> get balance => obj('balance');
  double get accrued => Json.dblOf(balance['accrued']) ?? 0;
  double get paid => Json.dblOf(balance['paid']) ?? 0;
  double get forfeited => Json.dblOf(balance['forfeited']) ?? 0;
  double get adjusted => Json.dblOf(balance['adjusted']) ?? 0;
  double get current => Json.dblOf(balance['balance']) ?? 0;
  double get reserved => Json.dblOf(balance['reserved']) ?? 0;
  double get available => Json.dblOf(balance['available']) ?? 0;

  List<BonusEntry> get entries => arr('entries').map((e) => BonusEntry(Json.map(e))).toList();
}

/// A bonus payout approved for the employee.
class BonusPayout extends JsonModel {
  const BonusPayout(super.raw);

  int get id => intOr('id');
  String get title => text('title');
  String get plan => text('plan');
  double get amount => dbl('amount');
  DateTime? get dueOn => date('due_on');

  /// APPROVED | PAID (other states are possible)
  String get status => text('status').toUpperCase();
  DateTime? get paidOn => date('paid_on');
}

class BonusData {
  const BonusData(this.accruals, this.payouts);
  final List<BonusAccrual> accruals;
  final List<BonusPayout> payouts;

  bool get isEmpty => accruals.isEmpty && payouts.isEmpty;
}
