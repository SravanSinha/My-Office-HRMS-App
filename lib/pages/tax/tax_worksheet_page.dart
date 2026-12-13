import 'package:flutter/material.dart';

import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../models/tax_model.dart';
import '../../services/tax_service.dart';

/// How TDS is worked out, old regime next to new regime.
class TaxWorksheetPage extends StatefulWidget {
  const TaxWorksheetPage({super.key, required this.taxYear});
  final int taxYear;

  @override
  State<TaxWorksheetPage> createState() => _TaxWorksheetPageState();
}

class _TaxWorksheetPageState extends State<TaxWorksheetPage> {
  int _tab = -1; // -1 = follow the recommended regime

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Tax worksheet',
      subtitle: 'How your TDS is worked out',
      child: ApiLoader<TaxComparison>(
        loader: () => TaxService.instance.worksheet(taxYear: widget.taxYear),
        builder: (context, c, refresh) {
          final p = context.pal;
          final tab = _tab >= 0 ? _tab : (c.recommendedRegime == 'OLD' ? 1 : 0);
          final w = tab == 0 ? c.newRegime : c.oldRegime;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              if (c.recommendedRegime.isNotEmpty)
                GlassCard(
                  gradient: LinearGradient(colors: [p.success.withValues(alpha: 0.22), p.primary.withValues(alpha: 0.08)]),
                  child: Row(
                    children: [
                      Icon(Icons.savings_rounded, color: p.success),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          c.savingWithRecommended > 0
                              ? '${Fmt.humanize(c.recommendedRegime)} regime saves you ${Fmt.money(c.savingWithRecommended)} this year.'
                              : 'Both regimes cost about the same this year.',
                          style: context.tt.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              SegmentTabs(
                labels: [
                  c.recommendedRegime == 'NEW' ? 'New regime ★' : 'New regime',
                  c.recommendedRegime == 'OLD' ? 'Old regime ★' : 'Old regime',
                ],
                index: tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              if (c.selectedRegime.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Text('Your selected regime: ${Fmt.humanize(c.selectedRegime)}', style: context.tt.bodySmall),
                ),
              for (final e in c.errorLines)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: ApiBanner(message: e),
                ),
              const SizedBox(height: 12),
              _Block(
                title: 'Income',
                rows: [
                  if (w.paidMonths > 0) ('Salary paid (${w.paidMonths} months)', Fmt.money(w.salaryPaid)),
                  if (w.projectedMonths > 0) ('Expected (${w.projectedMonths} months)', Fmt.money(w.projected)),
                  if (w.previousEmployer > 0) ('Previous employer', Fmt.money(w.previousEmployer)),
                  ('Gross salary', Fmt.money(w.grossSalary)),
                ],
              ),
              _Block(
                title: 'Exemptions and deductions',
                rows: [
                  if (w.hraExemption > 0) ('HRA exemption', '− ${Fmt.money(w.hraExemption)}'),
                  ('Standard deduction', '− ${Fmt.money(w.standardDeduction)}'),
                  if (w.professionalTax > 0) ('Professional tax', '− ${Fmt.money(w.professionalTax)}'),
                  for (final d in w.chapter)
                    (
                      _str(d['label']) ?? _str(d['section']) ?? 'Deduction',
                      '− ${Fmt.money(_num(d['allowed']))}'
                    ),
                  if (w.homeLoanInterest > 0) ('Home loan interest', '− ${Fmt.money(w.homeLoanInterest)}'),
                ],
                footer: ('Taxable income', Fmt.money(w.taxableIncome)),
              ),
              if (w.slabs.isNotEmpty)
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tax slabs', style: context.tt.titleMedium),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(flex: 4, child: Text('Slab', style: context.tt.labelSmall)),
                          Expanded(flex: 2, child: Text('Rate', style: context.tt.labelSmall, textAlign: TextAlign.right)),
                          Expanded(flex: 3, child: Text('Tax', style: context.tt.labelSmall, textAlign: TextAlign.right)),
                        ],
                      ),
                      const Divider(height: 14),
                      for (final s in w.slabs)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(flex: 4, child: Text(_slabText(s), style: context.tt.bodySmall)),
                              Expanded(flex: 2, child: Text('${_num(s['rate']).toStringAsFixed(_num(s['rate']) % 1 == 0 ? 0 : 1)}%', style: context.tt.bodySmall, textAlign: TextAlign.right)),
                              Expanded(flex: 3, child: Text(Fmt.money(_num(s['tax'])), style: context.tt.bodyMedium, textAlign: TextAlign.right)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              _Block(
                title: 'Tax',
                rows: [
                  ('Tax on slabs', Fmt.money(w.slabTax)),
                  if (w.rebate > 0) ('Rebate', '− ${Fmt.money(w.rebate)}'),
                  if (w.surcharge > 0) ('Surcharge', Fmt.money(w.surcharge)),
                  ('Health & education cess', Fmt.money(w.cess)),
                ],
                footer: ('Total tax for the year', Fmt.money(w.totalTax)),
              ),
              _Block(
                title: 'TDS',
                rows: [
                  ('Deducted so far', Fmt.money(w.tdsDeductedSoFar)),
                  ('Still to be deducted', Fmt.money(w.tdsRemaining)),
                  if (w.monthsLeft > 0) ('Months left', '${w.monthsLeft}'),
                  if (w.tdsExcess > 0) ('Deducted in excess', Fmt.money(w.tdsExcess)),
                ],
                footer: w.monthlyEstimate > 0 ? ('Estimated per month', Fmt.money(w.monthlyEstimate)) : null,
              ),
            ],
          );
        },
      ),
    );
  }

  static String? _str(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  static double _num(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse('$v') ?? 0;
  }

  static String _slabText(Map<String, dynamic> s) {
    final from = Fmt.money(_num(s['from']));
    final to = s['to'] == null ? 'above' : Fmt.money(_num(s['to']));
    return s['to'] == null ? 'Above $from' : '$from – $to';
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.rows, this.footer});
  final String title;
  final List<(String, String)> rows;
  final (String, String)? footer;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: context.tt.titleMedium),
            const SizedBox(height: 8),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(r.$1, style: context.tt.bodyMedium)),
                    Text(r.$2, style: context.tt.titleSmall),
                  ],
                ),
              ),
            if (footer != null) ...[
              const Divider(height: 18),
              Row(
                children: [
                  Expanded(child: Text(footer!.$1, style: context.tt.titleSmall)),
                  Text(footer!.$2, style: context.tt.titleMedium!.copyWith(color: p.primary)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
