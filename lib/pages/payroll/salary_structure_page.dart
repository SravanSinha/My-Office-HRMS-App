import 'package:flutter/material.dart';

import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/payroll_model.dart';
import '../../services/payroll_service.dart';
import '../../widgets/common_widgets.dart';

/// "My salary": annual CTC and monthly gross from `payroll/my/salary/`,
/// with the component split taken from the latest payslip.
class SalaryStructurePage extends StatelessWidget {
  const SalaryStructurePage({super.key, this.lastPayslipGross});
  final double? lastPayslipGross;

  Future<ApiResult<_SalaryView>> _load() async {
    final s = await PayrollService.instance.salary();
    if (!s.ok || s.data == null) return ApiResult.failure(s.message);
    Payslip? latest;
    final list = await PayrollService.instance.payslips();
    if (list.ok && (list.data?.isNotEmpty ?? false)) {
      final d = await PayrollService.instance.payslip(list.data!.first.id);
      if (d.ok) latest = d.data;
    }
    return ApiResult<_SalaryView>(ok: true, statusCode: 200, message: '', data: _SalaryView(s.data!, latest));
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Salary structure',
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
    final lines = view.latest?.lines ?? const <PayslipLine>[];
    final earnings = lines.where((l) => l.type == 'EARNING' && l.amount > 0).toList()..sort((a, b) => b.amount.compareTo(a.amount));
    final deductions = lines.where((l) => l.type != 'EARNING' && l.amount > 0).toList()..sort((a, b) => b.amount.compareTo(a.amount));
    final palette = [p.primary, p.accent, p.violet, p.success, p.info, p.warning, p.secondary, p.danger];
    final slices = [
      for (var i = 0; i < earnings.length; i++) RingSlice(earnings[i].name, earnings[i].amount, palette[i % palette.length]),
    ];
    final earnTotal = earnings.fold<double>(0, (a, l) => a + l.amount);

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
                const SizedBox(height: 12),
                Divider(color: p.hairline, height: 1),
                const SizedBox(height: 12),
                _Info(icon: Icons.account_tree_outlined, label: tr('Structure'), value: s.structureName.isEmpty ? '—' : s.structureName),
                _Info(
                  icon: Icons.event_available_outlined,
                  label: tr('Effective'),
                  value: '${Fmt.date(s.effectiveFrom)}${s.effectiveTo == null ? ' ${tr('onwards')}' : ' – ${Fmt.date(s.effectiveTo)}'}',
                ),
                if ((s.reason ?? '').isNotEmpty) _Info(icon: Icons.notes_rounded, label: tr('Reason'), value: s.reason!),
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
                children: [
                  RingChart(
                    slices: slices,
                    size: 168,
                    track: p.hairline,
                    center: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(tr('Earnings'), style: context.tt.labelSmall),
                        Text(Fmt.money(earnTotal), style: context.tt.titleSmall!.copyWith(fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (var i = 0; i < earnings.length; i++)
                    _LineRow(color: slices[i].color, name: earnings[i].name, amount: earnings[i].amount, share: earnTotal <= 0 ? 0 : earnings[i].amount / earnTotal),
                  if (view.latest != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('${tr('Based on your latest payslip')} (${view.latest!.monthLabel})', style: context.tt.bodySmall),
                    ),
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
                children: [
                  for (final d in deductions) _LineRow(color: p.danger, name: d.name, amount: d.amount),
                ],
              ),
            ),
          ),
        ],
      ],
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

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 18, color: p.textMuted),
          const SizedBox(width: 10),
          SizedBox(width: 90, child: Text(label, style: context.tt.bodySmall)),
          Expanded(child: Text(value, style: context.tt.bodyMedium!.copyWith(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.color, required this.name, required this.amount, this.share});
  final Color color;
  final String name;
  final double amount;
  final double? share;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 10),
          Expanded(child: Text(name, style: context.tt.bodyMedium)),
          if (share != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text('${(share! * 100).toStringAsFixed(0)}%', style: context.tt.bodySmall!.copyWith(color: p.textMuted)),
            ),
          Text(Fmt.money(amount), style: context.tt.bodyMedium!.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
