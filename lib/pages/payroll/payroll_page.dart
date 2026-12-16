import 'package:my_office_hrms/widgets/fit_text.dart';
import 'package:flutter/material.dart';

import '../../widgets/attachments.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/period_picker.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/payroll_model.dart';
import '../../services/payroll_service.dart';
import 'salary_structure_page.dart';

/// Payroll tab: annual CTC (opens Salary structure), a trend of net pay,
/// and payslips filtered by year and month.
class PayrollPage extends StatefulWidget {
  const PayrollPage({super.key});

  @override
  State<PayrollPage> createState() => _PayrollPageState();
}

class _PayrollPageState extends State<PayrollPage> {
  int? _year;
  int? _month; // null = all months
  late Future<ApiResult<SalaryAssignment>> _salaryF = PayrollService.instance.salary();

  int _monthOf(Payslip s) => (s.periodEnd ?? s.periodStart)?.month ?? 0;

  Future<void> _pickPeriod(List<Payslip> all, int year) async {
    final counts = <int, int>{};
    for (final s in all) {
      if (s.year != 0) counts.update(s.year, (v) => v + 1, ifAbsent: () => 1);
    }
    final years = counts.keys.toList()..sort();
    final has = {for (final s in all) '${s.year}-${_monthOf(s)}'};
    final pick = await showPeriodPicker(
      context,
      initial: PeriodPick(year, _month),
      years: years,
      yearCounts: counts,
      countLabel: 'slips',
      allowAllMonths: true,
      enabled: (y, m) => has.contains('$y-$m'),
      marked: (y, m) => has.contains('$y-$m'),
    );
    if (pick != null && mounted) {
      setState(() {
        _year = pick.year;
        _month = pick.month;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageScaffold(
      isTab: true,
      title: 'Payroll',
      child: ApiLoader<List<Payslip>>(
        loader: () {
          _salaryF = PayrollService.instance.salary();
          return PayrollService.instance.payslips();
        },
        builder: (context, all, refresh) {
          final years = {for (final s in all) s.year}..remove(0);
          final yearList = years.toList()..sort((a, b) => b.compareTo(a));
          final year = _year != null && yearList.contains(_year) ? _year : (yearList.isEmpty ? null : yearList.first);
          final ofYear = all.where((s) => year == null || s.year == year).toList();
          final shown = ofYear.where((s) => _month == null || _monthOf(s) == _month).toList();
          const h = EdgeInsets.symmetric(horizontal: 16);
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 28),
            children: [
              Padding(
                padding: h,
                child: FadeSlideIn(child: _CtcCard(future: _salaryF, lastPayslipGross: all.isEmpty ? null : all.first.gross)),
              ),
              if (ofYear.length > 1)
                Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: FadeSlideIn(delay: const Duration(milliseconds: 60), child: _TrendCard(slips: ofYear))),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(tr('Payslips'), style: context.tt.titleMedium),
                    const SizedBox(width: 12),
                    if (year != null)
                      Flexible(
                        child: PressScale(
                        onTap: () => _pickPeriod(all, year),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: p.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: p.primary.withValues(alpha: 0.35)),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.calendar_month_rounded, size: 15, color: p.primary),
                              const SizedBox(width: 6),
                              Text(
                                _month == null ? '$year · ${tr('All months')}' : shortMonthYear(DateTime(year, _month!)),
                                maxLines: 1,
                                softWrap: false,
                                style: context.tt.labelLarge!.copyWith(color: p.primary, fontWeight: FontWeight.w700),
                              ),
                              Icon(Icons.expand_more_rounded, size: 18, color: p.primary),
                            ],
                          ),
                          ),
                        ),
                      ),
                      ),
                  ],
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
                      child: _PayslipRow(slip: shown[i]),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _PayslipRow extends StatelessWidget {
  const _PayslipRow({required this.slip});
  final Payslip slip;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final d = slip.periodEnd ?? slip.periodStart;
    return GlassCard(
      onTap: () => pushPage(context, PayslipDetailPage(payslipId: slip.id, preview: slip)),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.all(4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(d == null ? '—' : Fmt.monthShort(d.month).toUpperCase(),
                    style: context.tt.labelSmall!.copyWith(color: p.primary, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
                Text(d == null ? '' : '${d.year}', style: context.tt.labelSmall!.copyWith(color: p.primary, fontSize: 10)),
              ],
            ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(slip.monthLabel, style: context.tt.titleSmall),
                const SizedBox(height: 2),
                Text('${tr('Gross')} ${Fmt.money(slip.gross)}', style: context.tt.bodySmall),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(Fmt.money(slip.net), style: context.tt.titleSmall!.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              StatusChip(status: slip.paymentStatus, dense: true),
            ],
          ),
        ],
      ),
    );
  }
}

/// Annual CTC at the top of Payroll. Taps through to the salary structure.
class _CtcCard extends StatelessWidget {
  const _CtcCard({required this.future, this.lastPayslipGross});
  final Future<ApiResult<SalaryAssignment>> future;

  /// Used for "Monthly gross" only when HR has not saved a package amount.
  final double? lastPayslipGross;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return FutureBuilder<ApiResult<SalaryAssignment>>(
      future: future,
      builder: (context, snap) {
        final r = snap.data;
        if (r == null) return const SkeletonBox(height: 132, radius: AppRadius.lg);
        if (!r.ok || r.data == null) {
          return GlassCard(
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, color: p.textMuted),
                const SizedBox(width: 12),
                Expanded(child: Text(r.message, style: context.tt.bodyMedium)),
              ],
            ),
          );
        }
        final s = r.data!;
        final gross = s.monthlyGross ?? lastPayslipGross;
        return PressScale(
          onTap: () => pushPage(context, SalaryStructurePage(lastPayslipGross: lastPayslipGross)),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(gradient: p.header, borderRadius: BorderRadius.circular(AppRadius.lg), boxShadow: p.cardShadows),
            child: Stack(
              children: [
                Positioned(
                  right: -40,
                  top: -20,
                  width: 220,
                  height: 140,
                  child: CustomPaint(painter: RibbonPainter(color: Colors.white.withValues(alpha: 0.14))),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: FitText(tr('Annual CTC'), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.labelLarge!.copyWith(color: Colors.white.withValues(alpha: 0.85))),
                          ),
                          const SizedBox(width: 8),
                          const Spacer(),
                          Flexible(
                            child: FitText(tr('Salary structure'), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.labelMedium!.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                          ),
                          const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 18),
                        ],
                      ),
                      const SizedBox(height: 6),
                      s.annualCtc == null
                          ? Text(tr('Not set'), style: context.tt.headlineSmall!.copyWith(color: Colors.white, fontWeight: FontWeight.w800))
                          : CountUpText(
                              value: s.annualCtc!,
                              format: (v) => Fmt.money(v.roundToDouble()),
                              style: context.tt.headlineSmall!.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                            ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _miniFigure(context, tr('Monthly gross'), gross == null ? tr('Not set') : Fmt.money(gross)),
                          const SizedBox(width: 24),
                          Expanded(child: _miniFigure(context, tr('Structure'), s.structureName.isEmpty ? '—' : s.structureName)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _miniFigure(BuildContext context, String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.tt.labelSmall!.copyWith(color: Colors.white.withValues(alpha: 0.75))),
          FitText(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall!.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
        ],
      );
}

/// Small bar chart of net pay per month for the selected year.
class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.slips});
  final List<Payslip> slips;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final sorted = [...slips]..sort((a, b) => (a.periodEnd ?? a.periodStart ?? DateTime(0)).compareTo(b.periodEnd ?? b.periodStart ?? DateTime(0)));
    final last = sorted.length > 12 ? sorted.sublist(sorted.length - 12) : sorted;
    final maxNet = last.fold<double>(0, (m, s) => s.net > m ? s.net : m);
    final avg = last.isEmpty ? 0.0 : last.fold<double>(0, (a, s) => a + s.net) / last.length;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SplitRow(
            left: Text(tr('Net pay trend'), style: context.tt.titleSmall),
            right: Text('${tr('Average')} ${Fmt.money(avg.roundToDouble())}', style: context.tt.bodySmall),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < last.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: maxNet <= 0 ? 0 : last[i].net / maxNet),
                            duration: Duration(milliseconds: 500 + 40 * i),
                            curve: Curves.easeOutCubic,
                            builder: (context, v, _) => Container(
                              height: 4 + 64 * v,
                              decoration: BoxDecoration(
                                color: i == last.length - 1 ? p.primary : p.primary.withValues(alpha: 0.32),
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            Fmt.monthShort((last[i].periodEnd ?? last[i].periodStart)?.month ?? 1).substring(0, 1),
                            style: context.tt.labelSmall!.copyWith(color: p.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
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
            for (final l in earnings)
              l.isOffDayPay ? _OffDayPayRow(line: l) : _amountRow(context, l.name, l.amount, color: p.success, note: l.explanation),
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

/// Pay for working on weekly offs / holidays: tinted, opens the days.
class _OffDayPayRow extends StatelessWidget {
  const _OffDayPayRow({required this.line});
  final PayslipLine line;

  void _open(BuildContext context) {
    final p = context.pal;
    showAppSheet<void>(
      context,
      title: line.name,
      subtitle: 'Days you worked on an off day',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final d in line.offDays)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: p.success.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(12)),
                    child: Text(d.day == null ? '-' : '${d.day!.day}', style: ctx.tt.titleSmall!.copyWith(color: p.success)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(d.day == null ? d.dayType : '${Fmt.weekdayShort(d.day!)}, ${Fmt.date(d.day)}', style: ctx.tt.bodyMedium),
                        Text(
                          '${d.dayType} · ${Fmt.days(d.days)} day${d.days == 1 ? '' : 's'} × ${_x(d.multiplier)}',
                          style: ctx.tt.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Text(Fmt.money(d.amount), style: ctx.tt.titleSmall!.copyWith(color: p.success)),
                ],
              ),
            ),
          if (line.explanation != null) ...[
            const SizedBox(height: 8),
            Text(line.explanation!, style: ctx.tt.bodySmall),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Text(tr('Total'), style: ctx.tt.titleSmall)),
              Text(Fmt.money(line.amount), style: ctx.tt.titleMedium!.copyWith(color: p.success)),
            ],
          ),
        ],
      ),
    );
  }

  static String _x(double m) => '${m % 1 == 0 ? m.toStringAsFixed(0) : m.toStringAsFixed(2)}x';

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final n = line.offDays.length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Pressable(
        onTap: () => _open(context),
        child: Container(
          key: const ValueKey('off-day-pay'),
          padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
          decoration: BoxDecoration(
            color: p.success.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.success.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Icon(Icons.event_available_rounded, size: 18, color: p.success),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(line.name, style: context.tt.bodyMedium),
                    if (n > 0) Text('$n ${n == 1 ? 'day' : 'days'} · ${tr('Tap to see')}', style: context.tt.bodySmall),
                  ],
                ),
              ),
              Text(Fmt.money(line.amount), style: context.tt.bodyMedium!.copyWith(color: p.success, fontWeight: FontWeight.w700)),
              Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
