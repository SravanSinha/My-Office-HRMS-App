import '../core/network/api_service.dart';

/// Open / closed state of one of the three windows.
class TaxWindow extends JsonModel {
  const TaxWindow(super.raw);

  DateTime? get start => date('start');
  DateTime? get end => date('end');

  /// NOT_OPEN | OPEN | CLOSED
  String get state => text('state', 'OPEN').toUpperCase();
  bool get isOpen => state == 'OPEN';

  String get label {
    switch (state) {
      case 'NOT_OPEN':
        return start == null ? 'Not open yet' : 'Opens ${_d(start!)}';
      case 'CLOSED':
        return 'Closed';
      default:
        return end == null ? 'Open' : 'Open until ${_d(end!)}';
    }
  }

  static String _d(DateTime d) => '${d.day} ${_m[d.month - 1]} ${d.year}';
  static const _m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
}

/// One declared amount (`items` of the overview).
class TaxItem extends JsonModel {
  const TaxItem(super.raw);

  int get id => intOr('id');
  String get section => text('section');
  String get sectionLabel => text('section_label', section);
  String get description => text('description');
  double get declared => dbl('declared_amount');
  bool get isSenior => flag('is_senior_citizen');

  /// NOT_SUBMITTED | PENDING | APPROVED | REJECTED
  String get proofStatus => text('proof_status', 'NOT_SUBMITTED').toUpperCase();
  double? get proofAmount => dblOrNull('proof_amount');
  String? get proofUrl => str('proof_url');
  double? get approvedAmount => dblOrNull('approved_amount');
  String get reviewNote => text('review_note');
  String? get reviewedByName => str('reviewed_by_name');

  /// A proof under review or approved freezes the line.
  bool get locked => proofStatus == 'PENDING' || proofStatus == 'APPROVED';
}

class TaxSection {
  const TaxSection(this.code, this.label);
  final String code;
  final String label;
}

/// `tax/my/overview/`
class TaxOverview extends JsonModel {
  const TaxOverview(super.raw);

  String get taxYear => text('tax_year');
  int get taxYearStart => intOr('tax_year_start', DateTime.now().year);

  /// OLD | NEW
  String get regime => text('regime', 'NEW').toUpperCase();
  DateTime? get regimeChosenAt => date('regime_chosen_at');
  bool get regimeLocked => flag('regime_locked');

  /// DRAFT | SUBMITTED
  String get status => text('status', 'DRAFT').toUpperCase();
  bool get submitted => status == 'SUBMITTED';
  DateTime? get submittedAt => date('submitted_at');

  /// MANUAL | AUTO
  String get tdsMode => text('tds_mode', 'MANUAL').toUpperCase();

  TaxWindow get regimeWindow => TaxWindow(Json.map(obj('windows')['regime']));
  TaxWindow get declarationWindow => TaxWindow(Json.map(obj('windows')['declaration']));
  TaxWindow get proofWindow => TaxWindow(Json.map(obj('windows')['proof']));

  bool get metroCity => flag('metro_city');
  String get landlordName => text('landlord_name');
  String get landlordPan => text('landlord_pan');
  String get prevEmployerName => text('prev_employer_name');
  double get prevTaxableSalary => dbl('prev_taxable_salary');
  double get prevTds => dbl('prev_tds');
  double get prevProfessionalTax => dbl('prev_professional_tax');
  double get prevPf => dbl('prev_pf');

  List<TaxItem> get items => arr('items').map((e) => TaxItem(Json.map(e))).toList();

  List<TaxSection> get sections => arr('sections')
      .map((e) => Json.map(e))
      .map((m) => TaxSection(Json.str(m['code']) ?? '', Json.str(m['label']) ?? ''))
      .where((s) => s.code.isNotEmpty)
      .toList();

  int proofCount(String status) => Json.intOf(obj('proof_counts')[status]) ?? 0;
}

/// One regime's computation (`old` / `new` of the worksheet).
class TaxWorksheet extends JsonModel {
  const TaxWorksheet(super.raw);

  String get regime => text('regime').toUpperCase();
  String get basis => text('basis');

  Map<String, dynamic> get income => obj('income');
  double get grossSalary => Json.dblOf(income['gross_salary']) ?? 0;
  double get salaryPaid => Json.dblOf(income['salary_paid']) ?? 0;
  double get projected => Json.dblOf(income['projected']) ?? 0;
  double get previousEmployer => Json.dblOf(income['previous_employer']) ?? 0;
  int get paidMonths => Json.intOf(income['paid_months']) ?? 0;
  int get projectedMonths => Json.intOf(income['projected_months']) ?? 0;

  Map<String, dynamic> get exemptions => obj('exemptions');
  double get hraExemption => Json.dblOf(exemptions['hra']) ?? 0;

  Map<String, dynamic> get deductions => obj('deductions');
  double get standardDeduction => Json.dblOf(deductions['standard_deduction']) ?? 0;
  double get professionalTax => Json.dblOf(deductions['professional_tax']) ?? 0;
  double get chapterTotal => Json.dblOf(deductions['chapter_total']) ?? 0;
  double get homeLoanInterest => Json.dblOf(deductions['home_loan_interest']) ?? 0;
  List<Map<String, dynamic>> get chapter => Json.list(deductions['chapter']).map(Json.map).toList();

  double get taxableIncome => dbl('taxable_income');

  Map<String, dynamic> get tax => obj('tax');
  double get slabTax => Json.dblOf(tax['slab_tax']) ?? 0;
  double get rebate => Json.dblOf(tax['rebate']) ?? 0;
  double get surcharge => Json.dblOf(tax['surcharge']) ?? 0;
  double get cess => Json.dblOf(tax['cess']) ?? 0;
  double get totalTax => Json.dblOf(tax['total_tax']) ?? 0;
  List<Map<String, dynamic>> get slabs => Json.list(tax['slabs']).map(Json.map).toList();

  Map<String, dynamic> get tds => obj('tds');
  double get tdsDeductedSoFar => Json.dblOf(tds['deducted_so_far']) ?? 0;
  double get tdsRemaining => Json.dblOf(tds['remaining']) ?? 0;
  double get tdsExcess => Json.dblOf(tds['excess_deducted']) ?? 0;
  int get monthsLeft => Json.intOf(tds['months_left']) ?? 0;
  double get monthlyEstimate => Json.dblOf(tds['monthly_estimate']) ?? 0;
}

/// `tax/my/worksheet/`
class TaxComparison extends JsonModel {
  const TaxComparison(super.raw);

  String get taxYear => text('tax_year');
  String get selectedRegime => text('selected_regime').toUpperCase();
  String get recommendedRegime => text('recommended_regime').toUpperCase();
  double get savingWithRecommended => dbl('saving_with_recommended');
  TaxWorksheet get oldRegime => TaxWorksheet(obj('old'));
  TaxWorksheet get newRegime => TaxWorksheet(obj('new'));
  List<String> get errorLines {
    final e = raw['errors'];
    if (e is List) return e.map((x) => x.toString()).toList();
    if (e is Map) return e.values.map((x) => x.toString()).toList();
    return const [];
  }
}
