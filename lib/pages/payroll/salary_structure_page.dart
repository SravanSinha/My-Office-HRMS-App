import 'package:flutter/material.dart';

import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/payroll_model.dart';
import '../../services/payroll_service.dart';
import '../../core/navigation.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/fit_text.dart';

/// "My salary": annual CTC and monthly gross from `payroll/my/salary/`,
/// with the component split taken from the latest payslip.
class SalaryStructurePage extends StatelessWidget {
  const SalaryStructurePage({super.key, this.lastPayslipGross});
  final double? lastPayslipGross;

  Future<ApiResult<_SalaryView>> _load() async {
    final s = await PayrollService.instance.salary();
    if (!s.ok || s.data == null) return ApiResult.failure(s.message);
    // The payslip list already carries every payslip's lines, so the newest
    // one gives the component split without another call.
    final list = await PayrollService.instance.payslips();
    final latest = list.ok && (list.data?.isNotEmpty ?? false) ? list.data!.first : null;
    return ApiResult<_SalaryView>(ok: true, statusCode: 200, message: '', data: _SalaryView(s.data!, latest));
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Salary structure'),
      child: ApiLoader<_SalaryView>(
        loader: _load,
        builder: (context, v, refresh) => _Body(view: v, fallbackGross: lastPayslipGross),
      ),
    );
  }
}

class _SalaryView {
  const _SalaryView(this.salary, this.latest);
  final SalaryAssignment salary;
  final Payslip? latest;
}

class _Body extends StatelessWidget {
  const _Body({required this.view, this.fallbackGross});
  final _SalaryView view;
  final double? fallbackGross;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = view.salary;
    final gross = s.monthlyGross ?? fallbackGross ?? view.latest?.gross;
    // The structure is read from the latest payslip, so leave out what only
    // belongs to that month: loss of pay, late marks, overtime, off-day pay,
    // arrears, tax (TDS) and one-time additions or deductions.
    final lines = (view.latest?.lines ?? const <PayslipLine>[]).where(isStructureLine).toList();
    final earnings = lines.where((l) => l.type == 'EARNING' && l.amount > 0).toList()..sort((a, b) => b.amount.compareTo(a.amount));
    final deductions = lines.where((l) => l.type == 'DEDUCTION' && l.fullAmount > 0).toList()
      ..sort((a, b) => b.fullAmount.compareTo(a.fullAmount));
    final palette = [p.primary, p.accent, p.violet, p.success, p.info, p.warning, p.secondary, p.danger];
    final slices = [
      for (var i = 0; i < earnings.length; i++) RingSlice(earnings[i].name, earnings[i].amount, palette[i % palette.length]),
    ];
    final earnTotal = earnings.fold<double>(0, (a, l) => a + l.amount);
    final companyShare = s.annualCtc != null && gross != null ? s.annualCtc! - gross * 12 : null;
    final info = [
      if (s.structureName.isNotEmpty) '${s.structureName} ${tr('structure')}',
      if (s.effectiveFrom != null) '${tr('from')} ${Fmt.date(s.effectiveFrom)}',
      if (companyShare != null && companyShare >= 1)
        '${tr('includes')} ${Fmt.money(companyShare.roundToDouble())} ${tr('a year paid by the company')}',
    ].join(' · ');

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        FadeSlideIn(
          child: GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Annual CTC'), style: context.tt.labelLarge!.copyWith(color: p.textMuted)),
                const SizedBox(height: 4),
                s.annualCtc == null
                    ? Text(tr('Not set'), style: context.tt.headlineSmall)
                    : CountUpText(
                        value: s.annualCtc!,
                        format: (v) => Fmt.money(v.roundToDouble()),
                        style: context.tt.headlineSmall!.copyWith(fontWeight: FontWeight.w800, color: p.textPrimary),
                      ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: _Figure(label: tr('Monthly gross'), value: gross == null ? tr('Not set') : Fmt.money(gross))),
                    Expanded(child: _Figure(label: tr('Monthly CTC'), value: s.annualCtc == null ? '—' : Fmt.money((s.annualCtc! / 12).roundToDouble()))),
                  ],
                ),
                if (info.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(info, style: context.tt.bodySmall!.copyWith(color: p.textMuted)),
                ],
              ],
            ),
          ),
        ),
        if (view.latest == null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: GlassCard(
              child: Row(
                children: [
                  Icon(Icons.hourglass_empty_rounded, color: p.textMuted),
                  const SizedBox(width: 12),
                  Expanded(child: Text(tr('Your pay breakdown will show after your first payslip.'), style: context.tt.bodyMedium)),
                ],
              ),
            ),
          ),
        if (earnings.isNotEmpty) ...[
          SectionHeader(title: tr('Components')),
          FadeSlideIn(
            delay: const Duration(milliseconds: 80),
            child: GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (earnings.length > 1) ...[
                    Row(
                      children: [
                        RingChart(
                          slices: slices,
                          size: 112,
                          stroke: 14,
                          track: p.hairline,
                          center: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(tr('Gross'), style: context.tt.labelSmall),
                              FitText(_short(earnTotal), style: context.tt.labelLarge!.copyWith(fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            children: [
                              for (var i = 0; i < earnings.length; i++)
                                _Legend(color: slices[i].color, name: earnings[i].name, share: earnTotal <= 0 ? 0 : earnings[i].amount / earnTotal),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(color: p.hairline, height: 1),
                    const SizedBox(height: 8),
                  ],
                  _AmountRow(name: tr('Earning'), month: tr('Month'), year: tr('Year'), header: true),
                  for (var i = 0; i < earnings.length; i++)
                    _AmountRow(
                      color: slices[i].color,
                      name: earnings[i].name,
                      month: Fmt.money(earnings[i].amount),
                      year: Fmt.money(earnings[i].amount * 12),
                    ),
                  if (earnings.length > 1) ...[
                    Divider(color: p.hairline, height: 12),
                    _AmountRow(name: tr('Gross'), month: Fmt.money(earnTotal), year: Fmt.money(earnTotal * 12), bold: true),
                  ],
                ],
              ),
            ),
          ),
        ],
        if (deductions.isNotEmpty) ...[
          SectionHeader(title: tr('Deductions')),
          FadeSlideIn(
            delay: const Duration(milliseconds: 120),
            child: GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final d in deductions) _AmountRow(color: p.danger, name: d.name, month: Fmt.money(d.fullAmount)),
                  const SizedBox(height: 6),
                  Text(
                    '${tr('Based on your latest payslip')} (${view.latest!.monthLabel}). ${tr('Can vary slightly with attendance.')}',
                    style: context.tt.bodySmall!.copyWith(color: p.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Center(
          child: TextButton(
            onPressed: () => ShellController.instance.goTo(NavTab.payroll),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tr('See payslips'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward_rounded, size: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// ₹46,200 → ₹46.2k for the ring centre.
String _short(double v) {
  if (v >= 100000) return '₹${(v / 100000).toStringAsFixed(v % 100000 == 0 ? 0 : 1)}L';
  if (v >= 1000) return '₹${(v / 1000).toStringAsFixed(v % 1000 == 0 ? 0 : 1)}k';
  return Fmt.money(v);
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.name, required this.share});
  final Color color;
  final String name;
  final double share;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(child: Text(name, maxLines: 2, style: context.tt.bodySmall!.copyWith(color: context.pal.textPrimary))),
          const SizedBox(width: 6),
          Text('${(share * 100).toStringAsFixed(0)}%', style: context.tt.bodySmall!.copyWith(fontWeight: FontWeight.w800, color: context.pal.textPrimary)),
        ],
      ),
    );
  }
}

/// One line: name, monthly amount and (optionally) yearly amount.
class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.name, required this.month, this.year, this.color, this.header = false, this.bold = false});
  final String name;
  final String month;
  final String? year;
  final Color? color;
  final bool header;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final base = header
        ? context.tt.labelSmall!.copyWith(color: p.textMuted)
        : context.tt.bodyMedium!.copyWith(fontWeight: bold ? FontWeight.w800 : null);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: header ? 2 : 5),
      child: Row(
        children: [
          if (color != null) ...[
            Container(width: 9, height: 9, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 9),
          ],
          Expanded(child: Text(name, style: base)),
          const SizedBox(width: 8),
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child: FitText(month, style: header ? base : base.copyWith(fontWeight: FontWeight.w700)),
            ),
          ),
          if (year != null) ...[
            const SizedBox(width: 12),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: FitText(year!, style: header || bold ? base : base.copyWith(color: p.textMuted)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.tt.labelMedium!.copyWith(color: context.pal.textMuted)),
          const SizedBox(height: 2),
          Text(value, style: context.tt.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
        ],
      );
}

/// Month-only payslip lines that are not part of the salary structure.
/// (GROSS stays: it is the single earning line in simple payslip mode.)
const _monthOnlyCodes = {'LOP', 'LATE', 'OT', 'OFF_DAY_PAY', 'ARREARS', 'TDS'};

/// True for a line that is part of the fixed salary structure.
bool isStructureLine(PayslipLine l) {
  if (l.type == 'LOP') return false;
  if (_monthOnlyCodes.contains(l.code.toUpperCase())) return false;
  if (l.isOneTime) return false;
  return true;
}
