import 'package:my_office_hrms/widgets/fit_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../widgets/approval_stepper.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/approver_line.dart';
import '../../widgets/form_widgets.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/loan_model.dart';
import '../../services/loan_service.dart';

/// Status chip colour for a loan / advance.
StatusKind loanKind(Loan l) {
  switch (l.status) {
    case 'PENDING':
      return StatusKind.warning;
    case 'APPROVED':
      return StatusKind.info;
    case 'ACTIVE':
      return StatusKind.accent;
    case 'CLOSED':
      return StatusKind.success;
    case 'REJECTED':
      return StatusKind.danger;
    default:
      return StatusKind.neutral; // CANCELLED
  }
}

StatusKind _installmentKind(String status) {
  switch (status) {
    case 'PAID':
      return StatusKind.success;
    case 'PENDING':
      return StatusKind.warning;
    default:
      return StatusKind.neutral; // SKIPPED, CANCELLED
  }
}

// =============================================================================
// My loans & advances
// =============================================================================

class LoansPage extends StatefulWidget {
  const LoansPage({super.key});

  @override
  State<LoansPage> createState() => _LoansPageState();
}

class _LoansPageState extends State<LoansPage> {
  int _epoch = 0;
  String _filter = 'ALL';

  static final _filters = [
    PickerOption(value: 'ALL', label: tr('All')),
    PickerOption(value: 'OPEN', label: tr('Open')),
    PickerOption(value: 'PENDING', label: tr('Pending')),
    PickerOption(value: 'CLOSED', label: tr('Closed')),
  ];

  bool _matches(Loan l) {
    switch (_filter) {
      case 'OPEN':
        return l.status == 'ACTIVE' || l.status == 'APPROVED';
      case 'PENDING':
        return l.status == 'PENDING';
      case 'CLOSED':
        return l.status == 'CLOSED' || l.status == 'REJECTED' || l.status == 'CANCELLED';
      default:
        return true;
    }
  }

  Future<void> _apply() async {
    final msg = await pushPage<String>(context, const ApplyLoanPage());
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      setState(() => _epoch++);
    }
  }

  Future<void> _open(Loan l) async {
    final changed = await pushPage<bool>(context, LoanDetailPage(loanId: l.id, number: l.number));
    if (changed == true && mounted) setState(() => _epoch++);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageScaffold(
      title: tr('Loans & advances'),
      floatingActionButton: GradientFab(label: tr('Apply'), icon: Icons.add_rounded, onPressed: _apply),
      child: ApiLoader<LoanList>(
        reloadKey: _epoch,
        loader: () => LoanService.instance.mine(),
        builder: (context, data, refresh) {
          final shown = data.loans.where(_matches).toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            children: [
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(child: _Stat(label: tr('Outstanding'), value: Fmt.money(data.outstanding), color: p.danger)),
                    Container(width: 1, height: 38, color: p.glassBorder),
                    Expanded(child: _Stat(label: tr('Monthly deduction'), value: Fmt.money(data.monthlyDeduction), color: p.primary)),
                    Container(width: 1, height: 38, color: p.glassBorder),
                    Expanded(child: _Stat(label: tr('Active'), value: '${data.active}', color: p.accent)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilterChipsRow<String>(options: _filters, selected: _filter, onSelected: (v) => setState(() => _filter = v)),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                SizedBox(
                  height: 320,
                  child: EmptyState(
                    icon: Icons.account_balance_wallet_outlined,
                    title: tr('Nothing here yet'),
                    message: tr('Tap "Apply" to request a salary advance or a loan.'),
                  ),
                )
              else
                for (var i = 0; i < shown.length; i++)
                  FadeSlideIn(
                    delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: LoanCard(loan: shown[i], onTap: () => _open(shown[i])),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: context.tt.titleMedium!.copyWith(color: color))),
        const SizedBox(height: 3),
        FitText(label, style: context.tt.labelSmall, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

/// One loan / advance in the list.
class LoanCard extends StatelessWidget {
  const LoanCard({super.key, required this.loan, this.onTap});
  final Loan loan;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final l = loan;
    final running = l.status == 'ACTIVE';
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: (l.isAdvance ? p.accent : p.primary).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(l.isAdvance ? Icons.payments_rounded : Icons.account_balance_rounded, color: l.isAdvance ? p.accent : p.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(Fmt.money(l.amount), style: context.tt.titleMedium),
                    Text(
                      [l.loanTypeLabel, l.number].where((e) => e.isNotEmpty).join(' · '),
                      style: context.tt.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(status: l.status, label: l.statusLabel, kind: loanKind(l), dense: true),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              MiniFact(icon: Icons.calendar_view_month_rounded, text: '${l.installments} × ${Fmt.money(l.emi)}'),
              if (l.policyName.isNotEmpty) MiniFact(icon: Icons.policy_outlined, text: l.policyName),
              if (l.createdAt != null) MiniFact(icon: Icons.event_rounded, text: tr('Requested {0}', [Fmt.date(l.createdAt)])),
            ],
          ),
          if (running) ...[
            const SizedBox(height: 12),
            AppProgress(value: l.progress, color: p.success),
            const SizedBox(height: 6),
            Text(tr('{0} left to recover', [Fmt.money(l.outstanding)]), style: context.tt.bodySmall),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// Detail
// =============================================================================

class LoanDetailPage extends StatefulWidget {
  const LoanDetailPage({super.key, required this.loanId, required this.number});
  final int loanId;
  final String number;

  @override
  State<LoanDetailPage> createState() => _LoanDetailPageState();
}

class _LoanDetailPageState extends State<LoanDetailPage> {
  int _epoch = 0;
  bool _busy = false;
  bool _changed = false;

  Future<void> _cancel(Loan l) async {
    final ok = await showConfirmDialog(
      context,
      title: tr('Cancel this request?'),
      message: tr('{0} for {1} will be withdrawn.', [l.number, Fmt.money(l.amount)]),
      confirmLabel: tr('Cancel request'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final r = await LoanService.instance.cancel(l.id);
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      _changed = true;
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: PageScaffold(
        title: widget.number.isEmpty ? 'Loan details' : widget.number,
        child: ApiLoader<Loan>(
          reloadKey: _epoch,
          loader: () => LoanService.instance.detail(widget.loanId),
          builder: (context, l, refresh) {
            final schedule = l.schedule;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                GlassCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l.loanTypeLabel, style: context.tt.bodySmall),
                                const SizedBox(height: 2),
                                Text(Fmt.money(l.amount), style: context.tt.headlineSmall),
                              ],
                            ),
                          ),
                          StatusChip(status: l.status, label: l.statusLabel, kind: loanKind(l)),
                        ],
                      ),
                      if (l.status == 'ACTIVE' || l.status == 'CLOSED') ...[
                        const SizedBox(height: 14),
                        AppProgress(value: l.status == 'CLOSED' ? 1 : l.progress, color: p.success),
                        const SizedBox(height: 6),
                        Text(
                          l.status == 'CLOSED'
                              ? 'Fully recovered'
                              : '${Fmt.money(l.recovered)} recovered · ${Fmt.money(l.outstanding)} left',
                          style: context.tt.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 8),
                      InfoRow(label: tr('Installment'), value: '${l.installments} × ${Fmt.money(l.emi)}', icon: Icons.calendar_view_month_rounded),
                      InfoRow(label: tr('Interest'), value: l.interestRate == 0 ? 'No interest' : '${Fmt.days(l.interestRate)}% a year', icon: Icons.percent_rounded),
                      if (l.policyName.isNotEmpty) InfoRow(label: tr('Policy'), value: l.policyName, icon: Icons.policy_outlined),
                      if (l.amountRequested > 0 && l.amountRequested != l.amount)
                        InfoRow(label: tr('You asked for'), value: Fmt.money(l.amountRequested), icon: Icons.request_quote_outlined),
                      InfoRow(label: tr('Requested'), value: Fmt.date(l.createdAt), icon: Icons.event_rounded),
                      if (l.disbursedOn != null) InfoRow(label: tr('Paid out'), value: Fmt.date(l.disbursedOn), icon: Icons.account_balance_wallet_outlined),
                      if (l.firstDueOn != null) InfoRow(label: tr('First recovery'), value: Fmt.date(l.firstDueOn), icon: Icons.event_available_rounded),
                      if (l.closedOn != null) InfoRow(label: tr('Closed on'), value: Fmt.date(l.closedOn), icon: Icons.task_alt_rounded),
                      if (l.closedReason.isNotEmpty) InfoRow(label: tr('Closed because'), value: l.closedReason, icon: Icons.info_outline_rounded),
                      if (l.reason.isNotEmpty) InfoRow(label: tr('Reason'), value: l.reason, icon: Icons.notes_rounded),
                      if (l.reviewNote.isNotEmpty) InfoRow(label: tr('Note from HR'), value: l.reviewNote, icon: Icons.comment_outlined),
                      ApprovalStepper(record: l.raw),
                    ],
                  ),
                ),
                if (l.perquisiteNote != null) ...[
                  const SizedBox(height: 12),
                  ApiBanner(message: l.perquisiteNote!),
                ],
                if (schedule.isNotEmpty) ...[
                  SectionHeader(title: tr('Repayment schedule')),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Column(
                      children: [
                        for (var i = 0; i < schedule.length; i++) ...[
                          if (i > 0) Divider(height: 1, color: p.glassBorder),
                          _InstallmentRow(item: schedule[i]),
                        ],
                      ],
                    ),
                  ),
                ],
                if (l.repayments.any((r) => !r.isReversed)) ...[
                  SectionHeader(title: tr('Payments received')),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Column(
                      children: [
                        for (final r in l.repayments.where((r) => !r.isReversed))
                          InfoRow(
                            label: [Fmt.date(r.paidOn), if (r.kind.isNotEmpty) Json.humanize(r.kind)].join(' · '),
                            value: Fmt.money(r.amount),
                            icon: Icons.check_circle_outline_rounded,
                          ),
                      ],
                    ),
                  ),
                ],
                if (l.canCancel) ...[
                  const SizedBox(height: 20),
                  SoftButton(
                    label: tr('Cancel request'),
                    icon: Icons.close_rounded,
                    danger: true,
                    onPressed: _busy ? null : () => _cancel(l),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _InstallmentRow extends StatelessWidget {
  const _InstallmentRow({required this.item});
  final LoanInstallment item;

  @override
  Widget build(BuildContext context) {
    final i = item;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(width: 28, child: Text('${i.sequence}', style: context.tt.labelLarge)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(Fmt.money(i.amount), style: context.tt.titleSmall),
                Text(
                  i.status == 'PAID' && i.paidOn != null ? 'Recovered ${Fmt.date(i.paidOn)}' : 'Due ${Fmt.date(i.dueOn)}',
                  style: context.tt.bodySmall,
                ),
              ],
            ),
          ),
          StatusChip(status: i.status, label: Json.humanize(i.status), kind: _installmentKind(i.status), dense: true),
        ],
      ),
    );
  }
}

// =============================================================================
// Apply
// =============================================================================

class ApplyLoanPage extends StatefulWidget {
  const ApplyLoanPage({super.key});

  @override
  State<ApplyLoanPage> createState() => _ApplyLoanPageState();
}

class _ApplyLoanPageState extends State<ApplyLoanPage> {
  final _amount = TextEditingController();
  final _installments = TextEditingController(text: '1');
  final _reason = TextEditingController();

  late Future<ApiResult<LoanOptions>> _options = LoanService.instance.options();
  LoanPolicy? _policy;
  LoanPreview? _preview;
  bool _previewing = false;
  bool _busy = false;
  ApiResult<dynamic>? _result;
  String? _localError;
  Timer? _debounce;
  int _previewToken = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _amount.dispose();
    _installments.dispose();
    _reason.dispose();
    super.dispose();
  }

  double? get _amountValue => double.tryParse(_amount.text.trim());
  int? get _installmentsValue => int.tryParse(_installments.text.trim());

  void _queuePreview() {
    _debounce?.cancel();
    final a = _amountValue;
    final n = _installmentsValue;
    if (_policy == null || a == null || a <= 0 || n == null || n < 1) {
      setState(() {
        _preview = null;
        _previewing = false;
      });
      return;
    }
    setState(() => _previewing = true);
    _debounce = Timer(const Duration(milliseconds: 600), _loadPreview);
  }

  Future<void> _loadPreview() async {
    final policy = _policy;
    final a = _amountValue;
    final n = _installmentsValue;
    if (policy == null || a == null || n == null) return;
    final token = ++_previewToken;
    final r = await LoanService.instance.preview(policyId: policy.id, amount: _amount.text.trim(), installments: n);
    if (!mounted || token != _previewToken) return;
    setState(() {
      _previewing = false;
      _preview = r.data;
      // A refusal (not a rule problem) is shown as it came.
      _result = r.ok ? null : r;
    });
  }

  Future<void> _submit() async {
    final policy = _policy;
    if (policy == null) return setState(() => _localError = 'Choose what you want to apply for.');
    final a = _amountValue;
    if (a == null || a <= 0) return setState(() => _localError = 'Enter the amount you need.');
    final n = _installmentsValue;
    if (n == null || n < 1) return setState(() => _localError = 'Enter the number of installments.');
    setState(() {
      _busy = true;
      _result = null;
      _localError = null;
    });
    final r = await LoanService.instance.apply(
      policyId: policy.id,
      amount: _amount.text.trim(),
      installments: n,
      reason: _reason.text,
    );
    if (!mounted) return;
    if (r.ok) {
      DataRefresh.instance.bump();
      Navigator.of(context).pop(r.message);
      return;
    }
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  void _choose(LoanPolicy p) {
    setState(() {
      _policy = p;
      _preview = null;
      _result = null;
      _localError = null;
      if (_installmentsValue == null || _installmentsValue! > p.maxInstallments) {
        _installments.text = '1';
      }
    });
    _queuePreview();
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Apply'),
      child: FutureBuilder<ApiResult<LoanOptions>>(
        future: _options,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(16), child: SkeletonList(count: 3));
          }
          final r = snap.data;
          if (r == null || !r.ok || r.data == null) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ApiBanner(message: r?.message ?? 'Could not load the options.'),
                const SizedBox(height: 12),
                SoftButton(label: tr('Try again'), icon: Icons.refresh_rounded, onPressed: () => setState(() => _options = LoanService.instance.options())),
              ],
            );
          }
          final options = r.data!;
          if (options.policies.isEmpty) {
            return EmptyState(
              icon: Icons.account_balance_wallet_outlined,
              title: tr('Nothing to apply for'),
              message: tr('Your company has not opened any loan or advance for employees. Please speak to HR.'),
            );
          }
          return _form(context, options);
        },
      ),
    );
  }

  Widget _form(BuildContext context, LoanOptions options) {
    final p = context.pal;
    final policy = _policy;
    final preview = _preview;
    final problems = preview?.problems ?? const <String>[];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        if (options.openCount > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('You have ${options.openCount} open request${options.openCount == 1 ? '' : 's'} or loan${options.openCount == 1 ? '' : 's'}.', style: context.tt.bodySmall),
          ),
        Text(tr('What do you need?'), style: context.tt.titleSmall),
        const SizedBox(height: 10),
        for (final o in options.policies)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _PolicyTile(policy: o, selected: policy?.id == o.id, onTap: () => _choose(o)),
          ),
        if (policy != null) ...[
          const SizedBox(height: 8),
          AppTextField(
            controller: _amount,
            label: policy.maxAmount == null ? 'Amount (₹)' : 'Amount (₹) · up to ${Fmt.money(policy.maxAmount, symbol: false)}',
            icon: Icons.currency_rupee_rounded,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => _queuePreview(),
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _installments,
            label: tr('Installments · up to {0}', [policy.maxInstallments]),
            icon: Icons.calendar_view_month_rounded,
            keyboardType: TextInputType.number,
            maxLength: 3,
            onChanged: (_) => _queuePreview(),
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _reason,
            label: tr('Reason'),
            icon: Icons.notes_rounded,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 16),
          if (_previewing)
            const SkeletonBox(height: 110, radius: AppRadius.lg)
          else if (preview != null) ...[
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: _Stat(label: 'EMI', value: Fmt.money(preview.emi), color: p.primary)),
                      Container(width: 1, height: 38, color: p.glassBorder),
                      Expanded(child: _Stat(label: tr('Interest'), value: Fmt.money(preview.totalInterest), color: p.warning)),
                      Container(width: 1, height: 38, color: p.glassBorder),
                      Expanded(child: _Stat(label: tr('Total payable'), value: Fmt.money(preview.totalPayable), color: p.success)),
                    ],
                  ),
                  if (preview.schedule.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: EdgeInsets.zero,
                        title: Text(tr('Repayment schedule'), style: context.tt.titleSmall),
                        children: [
                          for (final row in preview.schedule)
                            InfoRow(label: '${row.sequence}. ${Fmt.date(row.dueOn)}', value: Fmt.money(row.amount)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (problems.isNotEmpty) ...[
              const SizedBox(height: 12),
              ApiBanner(message: tr('This request cannot be accepted yet.'), errors: problems),
            ],
          ],
        ],
        if (_localError != null) ...[
          const SizedBox(height: 14),
          ApiBanner(message: _localError!),
        ],
        if (_result != null) ...[
          const SizedBox(height: 14),
          ApiBanner.result(_result!),
        ],
        const ApproverLine(module: 'LOAN'),
        const SizedBox(height: 20),
        GradientButton(
          label: tr('Submit request'),
          icon: Icons.send_rounded,
          loading: _busy,
          onPressed: _busy || policy == null ? null : _submit,
        ),
      ],
    );
  }
}

class _PolicyTile extends StatelessWidget {
  const _PolicyTile({required this.policy, required this.selected, required this.onTap});
  final LoanPolicy policy;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final o = policy;
    final facts = <String>[
      if (o.maxAmount != null) 'Up to ${Fmt.money(o.maxAmount)}',
      'Up to ${o.maxInstallments} installment${o.maxInstallments == 1 ? '' : 's'}',
      o.interestRate == 0 ? 'No interest' : '${Fmt.days(o.interestRate)}% a year',
    ];
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      borderColor: selected ? p.primary : null,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: (o.isAdvance ? p.accent : p.primary).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(13)),
            child: Icon(o.isAdvance ? Icons.payments_rounded : Icons.account_balance_rounded, color: o.isAdvance ? p.accent : p.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(o.name, style: context.tt.titleSmall),
                const SizedBox(height: 2),
                Text(facts.join(' · '), style: context.tt.bodySmall),
                if (o.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(o.description, style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
                if (!o.serviceOk)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Needs ${o.minServiceMonths} month${o.minServiceMonths == 1 ? '' : 's'} of service; you have ${o.serviceMonths}.',
                      style: context.tt.bodySmall!.copyWith(color: p.danger),
                    ),
                  ),
              ],
            ),
          ),
          Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: selected ? p.primary : p.textMuted),
        ],
      ),
    );
  }
}
