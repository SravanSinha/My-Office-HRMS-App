import 'package:flutter/material.dart';

import '../common/attachments.dart';
import '../common/common_widgets.dart';
import '../common/navigation.dart';
import '../common/theme_manager.dart';
import '../config/api_service.dart';
import '../models/payroll_model.dart';
import '../services/payroll_service.dart';

/// Payroll tab: current salary assignment and the list of payslips.
class PayrollPage extends StatefulWidget {
  const PayrollPage({super.key});

  @override
  State<PayrollPage> createState() => _PayrollPageState();
}

class _PayrollPageState extends State<PayrollPage> {
  int? _year;
  int _epoch = 0;
  late Future<ApiResult<SalaryAssignment>> _salaryF = PayrollService.instance.salary();

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageScaffold(
      isTab: true,
      title: 'Payroll',
      subtitle: 'Salary and payslips',
      child: ApiLoader<List<Payslip>>(
        key: ValueKey(_epoch),
        loader: () {
          _salaryF = PayrollService.instance.salary();
          return PayrollService.instance.payslips();
        },
        builder: (context, all, refresh) {
          final years = {for (final s in all) s.year}..remove(0);
          final yearList = years.toList()..sort((a, b) => b.compareTo(a));
          final year = _year != null && yearList.contains(_year) ? _year : (yearList.isEmpty ? null : yearList.first);
          final shown = all.where((s) => year == null || s.year == year).toList();
          const h = EdgeInsets.symmetric(horizontal: 16);
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
            children: [
              Padding(padding: h, child: FadeSlideIn(child: _SalaryCard(future: _salaryF, lastPayslipGross: all.isEmpty ? null : all.first.gross))),
              const Padding(padding: h, child: SectionHeader(title: 'Payslips')),
              if (yearList.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FilterChipsRow<int>(
                    options: [for (final y in yearList) PickerOption(value: y, label: '$y')],
                    selected: year ?? yearList.first,
                    onSelected: (v) => setState(() => _year = v),
                  ),
                ),
              if (shown.isEmpty)
                const SizedBox(
                  height: 260,
                  child: EmptyState(
                    icon: Icons.receipt_long_rounded,
                    title: 'No payslips yet',
                    message: 'Payslips appear here after your payroll run is finalized.',
                  ),
                )
              else
                for (var i = 0; i < shown.length; i++)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: FadeSlideIn(
                      delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
                      child: GlassCard(
                        onTap: () => pushPage(context, PayslipDetailPage(payslipId: shown[i].id, preview: shown[i])),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                              child: Icon(Icons.receipt_long_rounded, color: p.primary),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(shown[i].monthLabel, style: context.tt.titleSmall),
                                  const SizedBox(height: 2),
                                  Text('Gross ${Fmt.money(shown[i].gross)}', style: context.tt.bodySmall),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(Fmt.money(shown[i].net), style: context.tt.titleSmall),
                                const SizedBox(height: 4),
                                StatusChip(status: shown[i].paymentStatus, dense: true),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _SalaryCard extends StatelessWidget {
  const _SalaryCard({required this.future, this.lastPayslipGross});
  final Future<ApiResult<SalaryAssignment>> future;

  /// Used for "Monthly gross" only when HR has not saved a package amount.
  final double? lastPayslipGross;

  Widget _salaryFigure(BuildContext context, String label, double? value, {String? note}) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p.glassFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.tt.labelMedium),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value == null ? 'Not set' : Fmt.money(value), style: context.tt.titleMedium),
          ),
          if (note != null) Text(note, style: context.tt.labelSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return FutureBuilder<ApiResult<SalaryAssignment>>(
      future: future,
      builder: (context, snap) {
        final r = snap.data;
        if (r == null) return const SkeletonBox(height: 110, radius: AppRadius.xl);
        return GlassCard(
          radius: AppRadius.xl,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [p.primary.withValues(alpha: 0.28), p.secondary.withValues(alpha: 0.1)],
          ),
          child: r.ok && r.data != null
              ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(gradient: p.brand, borderRadius: BorderRadius.circular(16)),
                    child: Icon(Icons.account_balance_wallet_rounded, color: p.onPrimary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Current salary structure', style: context.tt.bodySmall),
                        Text(r.data!.structureName, style: context.tt.titleLarge, maxLines: 2, overflow: TextOverflow.ellipsis),
                        Text(
                          'Effective from ${Fmt.date(r.data!.effectiveFrom)}'
                              '${r.data!.effectiveTo == null ? '' : ' to ${Fmt.date(r.data!.effectiveTo)}'}',
                          style: context.tt.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _salaryFigure(
                      context,
                      'Monthly gross',
                      r.data!.monthlyGross ?? lastPayslipGross,
                      note: r.data!.monthlyGross == null && lastPayslipGross != null ? 'From your last payslip' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: _salaryFigure(context, 'Annual CTC', r.data!.annualCtc)),
                ],
              ),
            ],
          )
              : Row(
            children: [
              Icon(Icons.info_outline_rounded, color: p.textMuted),
              const SizedBox(width: 12),
              Expanded(child: Text(r.message, style: context.tt.bodyMedium)),
            ],
          ),
        );
      },
    );
  }
}

// =============================================================================
// Payslip detail
// =============================================================================

class PayslipDetailPage extends StatelessWidget {
  const PayslipDetailPage({super.key, required this.payslipId, this.preview});
  final int payslipId;
  final Payslip? preview;

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: preview?.monthLabel ?? 'Payslip',
      subtitle: 'Payslip details',
      child: ApiLoader<Payslip>(
        loader: () => PayrollService.instance.payslip(payslipId),
        builder: (context, s, refresh) => _PayslipBody(payslip: s, payrollRecordId: payslipId),
      ),
    );
  }
}

class _PayslipBody extends StatelessWidget {
  const _PayslipBody({required this.payslip, required this.payrollRecordId});
  final Payslip payslip;
  final int payrollRecordId;

  Widget _amountRow(BuildContext context, String label, double v, {Color? color, bool bold = false, bool plain = false, String? note}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: context.tt.bodyMedium),
                if (note != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(note, style: context.tt.bodySmall)),
              ],
            ),
          ),
          Text(
            plain ? v.toStringAsFixed(0) : Fmt.money(v),
            style: (bold ? context.tt.titleSmall : context.tt.bodyMedium)!.copyWith(
              color: color ?? context.pal.textPrimary,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, String title, List<Widget> rows) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: context.tt.titleMedium),
            const SizedBox(height: 6),
            ...rows,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = payslip;
    final lines = s.lines;
    final earnings = lines.where((l) => l.type == 'EARNING').toList();
    final deductions = lines.where((l) => l.type == 'DEDUCTION').toList();
    final others = lines.where((l) => l.type != 'EARNING' && l.type != 'DEDUCTION').toList();

    // Statutory deductions also arrive as deduction line items (PF, VPF, ESI,
    // PT, LWF, ...). Show them here only when no line item already carries them.
    final lineCodes = {for (final l in lines) l.code.toUpperCase()};
    final statutory = <(String, double, String?)>[
      ('Provident fund (employee)', s.pfEmployee, 'PF'),
      ('Voluntary PF', s.vpfEmployee, 'VPF'),
      ('ESI (employee)', s.esiEmployee, 'ESI'),
      ('Professional tax', s.pt, 'PT'),
      ('TDS', s.tds, 'TDS'),
      ('LWF (employee)', s.lwfEmployee, 'LWF'),
      ('Other deductions', s.otherDeductions, null),
    ].where((e) => e.$2 != 0 && (e.$3 == null || !lineCodes.contains(e.$3))).toList();

    final employer = <(String, double)>[
      ('PF (employer)', s.pfEmployer),
      ('EPS', s.eps),
      ('EDLI', s.edli),
      ('ESI (employer)', s.esiEmployer),
      ('LWF (employer)', s.lwfEmployer),
    ].where((e) => e.$2 != 0).toList();

    Widget dayStat(String label, double v) => Expanded(
      child: Column(
        children: [
          Text(Fmt.days(v), style: context.tt.titleMedium),
          const SizedBox(height: 2),
          Text(label, style: context.tt.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        FadeSlideIn(
          child: GlassCard(
            radius: AppRadius.xl,
            padding: const EdgeInsets.all(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p.primary.withValues(alpha: 0.34), p.secondary.withValues(alpha: 0.14)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Net pay', style: context.tt.bodyMedium)),
                    StatusChip(status: s.paymentStatus),
                  ],
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(Fmt.money(s.net), style: context.tt.displaySmall!.copyWith(fontSize: 36)),
                ),
                const SizedBox(height: 4),
                Text('${Fmt.date(s.periodStart)} – ${Fmt.date(s.periodEnd)}', style: context.tt.bodySmall),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _mini(context, 'Gross', Fmt.money(s.gross))),
                    Expanded(child: _mini(context, 'Deductions', Fmt.money(s.totalDeductions))),
                    Expanded(child: _mini(context, 'Remaining', Fmt.money(s.remaining))),
                  ],
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: _DownloadButton(payrollRecordId: payrollRecordId),
        ),
        if (s.requiresReview || s.reviewNotes != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ApiBanner(message: s.reviewNotes ?? 'This payslip is under review.'),
          ),
        _card(context, 'Attendance summary', [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                dayStat('Present', s.presentDays),
                dayStat('Half days', s.halfDays),
                dayStat('Absent', s.absentDays),
                dayStat('Paid leave', s.paidLeaveDays),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                dayStat('Unpaid leave', s.unpaidLeaveDays),
                dayStat('Holidays', s.holidayDays),
                dayStat('Weekly off', s.weeklyOffDays),
                dayStat('Overtime (h)', s.overtimeHours),
              ],
            ),
          ),
          Divider(color: p.glassBorder),
          if (s.lateMinutes > 0) _amountRow(context, 'Late arrivals (minutes)', s.lateMinutes.toDouble(), plain: true),
          if (s.weeklyOffCreditDays > 0) ...[
            _amountRow(context, 'Weekly off worked (days)', s.weeklyOffWorkedDays, plain: true),
            _amountRow(context, 'Credited against absence (days)', s.weeklyOffCreditDays, plain: true),
          ],
          if (s.lateOvertimeAdjustedMinutes > 0)
            _amountRow(context, 'Late offset by overtime (minutes)', s.lateOvertimeAdjustedMinutes.toDouble(), plain: true),
          _amountRow(context, 'Monthly salary', s.monthlySalary),
          _amountRow(context, 'Per day rate', s.perDayRate),
        ]),
        if (earnings.isNotEmpty)
          _card(context, 'Earnings', [
            for (final l in earnings) _amountRow(context, l.name, l.amount, color: p.success, note: l.explanation),
          ]),
        if (deductions.isNotEmpty)
          _card(context, 'Deductions', [
            for (final l in deductions) _amountRow(context, l.name, l.amount, color: p.danger, note: l.explanation),
          ]),
        if (others.isNotEmpty)
          _card(context, 'Summary', [
            for (final l in others) _amountRow(context, l.name, l.amount),
          ]),
        if (statutory.isNotEmpty)
          _card(context, 'Statutory & other deductions', [
            for (final e in statutory) _amountRow(context, e.$1, e.$2, color: p.danger),
          ]),
        if (employer.isNotEmpty)
          _card(context, 'Employer contributions', [
            for (final e in employer) _amountRow(context, e.$1, e.$2),
          ]),
        _card(context, 'Totals', [
          _amountRow(context, 'Gross earnings', s.gross),
          _amountRow(context, 'Total deductions', s.totalDeductions, color: p.danger),
          Divider(color: p.glassBorder),
          _amountRow(context, 'Net pay', s.net, bold: true, color: p.success),
          _amountRow(context, 'Paid', s.paidAmount),
          _amountRow(context, 'Remaining', s.remaining, color: s.remaining > 0 ? p.warning : null),
        ]),
        if (s.payments.isNotEmpty)
          _card(context, 'Payments', [
            for (final pay in s.payments)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(color: p.success.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                      child: Icon(Icons.check_rounded, color: p.success, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(Fmt.date(pay.paymentDate), style: context.tt.titleSmall),
                          Text(
                            [Fmt.humanize(pay.mode), if (pay.reference != null) pay.reference!].join(' · '),
                            style: context.tt.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Text(Fmt.money(pay.amount), style: context.tt.titleSmall),
                  ],
                ),
              ),
          ]),
      ],
    );
  }

  Widget _mini(BuildContext context, String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: context.tt.bodySmall),
      const SizedBox(height: 2),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: context.tt.titleSmall)),
    ],
  );
}

class _DownloadButton extends StatefulWidget {
  const _DownloadButton({required this.payrollRecordId});
  final int payrollRecordId;

  @override
  State<_DownloadButton> createState() => _DownloadButtonState();
}

class _DownloadButtonState extends State<_DownloadButton> {
  bool _busy = false;

  Future<void> _download() async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await PayrollService.instance.downloadPayslip(widget.payrollRecordId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!res.ok || res.data == null) {
      showAppSnack(context, res.message, error: true); // backend message as is
      return;
    }
    await saveDownloadedFile(context, res.data!);
  }

  @override
  Widget build(BuildContext context) {
    return GradientButton(
      label: 'Download payslip (PDF)',
      icon: Icons.download_rounded,
      loading: _busy,
      onPressed: _download,
    );
  }
}
