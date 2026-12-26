import 'package:flutter/material.dart';

import '../../widgets/approval_stepper.dart';
import '../../widgets/attachments.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/approver_line.dart';
import '../../widgets/form_widgets.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/exit_model.dart';
import '../../services/exit_service.dart';

StatusKind exitKind(String status) {
  switch (status) {
    case 'PENDING':
      return StatusKind.warning;
    case 'APPROVED':
      return StatusKind.info;
    case 'COMPLETED':
      return StatusKind.success;
    case 'REJECTED':
      return StatusKind.danger;
    default:
      return StatusKind.neutral; // WITHDRAWN
  }
}

String exitStatusLabel(String status) => status == 'APPROVED' ? 'Serving notice' : Fmt.humanize(status);

/// Resignation: status of the latest exit, or the resign form.
class ExitPage extends StatefulWidget {
  const ExitPage({super.key});

  @override
  State<ExitPage> createState() => _ExitPageState();
}

class _ExitPageState extends State<ExitPage> {
  int _epoch = 0;
  bool _busy = false;

  Future<void> _resign(ExitRules rules) async {
    final msg = await pushPage<String>(context, ResignPage(rules: rules));
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  Future<void> _withdraw(ExitRequest e) async {
    final note = await askNote(
      context,
      title: tr('Withdraw your resignation?'),
      subtitle: tr('It has not been approved yet, so you can still take it back.'),
      label: tr('Note (optional)'),
      confirm: 'Withdraw',
      destructive: true,
    );
    if (note == null || !mounted) return;
    setState(() => _busy = true);
    final r = await ExitService.instance.withdraw(e.id, note: note);
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  Future<void> _settlement() async {
    setState(() => _busy = true);
    final r = await ExitService.instance.settlementPdf();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok || r.data == null) {
      showAppSnack(context, r.message, error: true);
      return;
    }
    await saveDownloadedFile(context, r.data!);
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Resignation'),
      child: ApiLoader<ExitStatusData>(
        reloadKey: _epoch,
        loader: () => ExitService.instance.status(),
        builder: (context, data, refresh) {
          final e = data.exit;
          final rules = data.rules;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              if (e != null) _ExitCard(exit: e, busy: _busy, onWithdraw: () => _withdraw(e), onSettlement: _settlement),
              if (e == null || !e.isOpen) ...[
                if (e != null) const SizedBox(height: 16),
                _NewResignation(rules: rules, onTap: () => _resign(rules)),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _NewResignation extends StatelessWidget {
  const _NewResignation({required this.rules, required this.onTap});
  final ExitRules rules;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: p.danger.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(15)),
                child: Icon(Icons.logout_rounded, color: p.danger),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(tr('Submit your resignation'), style: context.tt.titleMedium)),
            ],
          ),
          const SizedBox(height: 12),
          if (rules.allowResignation) ...[
            Text(
              tr('Your notice period is {0} days. If you leave earlier, the days not served may be recovered from your settlement.', [rules.noticeDays]),
              style: context.tt.bodyMedium,
            ),
            const SizedBox(height: 14),
            GradientButton(label: tr('Resign'), icon: Icons.edit_note_rounded, onPressed: onTap),
          ] else
            Text(tr('Resignations are not taken in the app here. Please speak to HR.'), style: context.tt.bodyMedium),
        ],
      ),
    );
  }
}

class _ExitCard extends StatelessWidget {
  const _ExitCard({required this.exit, required this.busy, required this.onWithdraw, required this.onSettlement});
  final ExitRequest exit;
  final bool busy;
  final VoidCallback onWithdraw;
  final VoidCallback onSettlement;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final e = exit;
    final s = e.settlement;
    final checklist = e.checklist;
    final done = checklist.where((c) => !c.isPending).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(Fmt.humanize(e.exitType.isEmpty ? 'Resignation' : e.exitType), style: context.tt.titleMedium)),
                  StatusChip(status: e.status, label: exitStatusLabel(e.status), kind: exitKind(e.status), dense: true),
                ],
              ),
              const SizedBox(height: 8),
              InfoRow(label: tr('Submitted on'), value: Fmt.date(e.submittedOn), icon: Icons.event_note_rounded),
              InfoRow(label: tr('Last working day'), value: Fmt.date(e.lastWorkingDay ?? e.requestedLastDay), icon: Icons.event_available_rounded),
              InfoRow(label: tr('Notice period'), value: '${e.noticeDays} days', icon: Icons.timelapse_rounded),
              if (e.reasonCategory.isNotEmpty) InfoRow(label: tr('Reason'), value: Fmt.humanize(e.reasonCategory), icon: Icons.help_outline_rounded),
              if (e.reason.isNotEmpty) Text(e.reason, style: context.tt.bodyMedium),
              if (e.noticeShortfallDays > 0 && !e.noticeRecoveryWaived)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: p.warning.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.warning.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, color: p.warning, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr('{0} notice day(s) are not served; they may be recovered from your settlement.', [e.noticeShortfallDays]),
                            style: context.tt.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (e.reviewNote.isNotEmpty || e.reviewedByName != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: p.glassFill, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    [if (e.reviewedByName != null) 'Reviewed by ${e.reviewedByName}', if (e.reviewNote.isNotEmpty) e.reviewNote].join(' · '),
                    style: context.tt.bodySmall,
                  ),
                ),
              ],
              ApprovalStepper(record: e.raw),
              if (e.canWithdraw) ...[
                const SizedBox(height: 14),
                SoftButton(label: tr('Withdraw resignation'), icon: Icons.undo_rounded, danger: true, onPressed: busy ? null : onWithdraw),
              ],
            ],
          ),
        ),
        if (checklist.isNotEmpty) ...[
          SectionHeader(title: tr('Exit checklist')),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: AppProgress(value: done / checklist.length, color: p.success, height: 9)),
                    const SizedBox(width: 12),
                    Text(tr('{0} of {1}', [done, checklist.length]), style: context.tt.labelMedium),
                  ],
                ),
                const SizedBox(height: 10),
                for (final c in checklist)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Icon(
                          c.status == 'DONE'
                              ? Icons.check_circle_rounded
                              : (c.status == 'NOT_APPLICABLE' ? Icons.remove_circle_outline_rounded : Icons.radio_button_unchecked_rounded),
                          size: 20,
                          color: c.status == 'DONE' ? p.success : p.textMuted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.title, style: context.tt.bodyMedium),
                              if (c.owner.isNotEmpty) Text(c.owner, style: context.tt.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (s != null && e.settlementReady) ...[
          SectionHeader(title: tr('Full & final settlement')),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.netPayable < 0 ? 'To be recovered' : 'Net payable', style: context.tt.bodyMedium),
                          Text(Fmt.money(s.netPayable.abs()), style: context.tt.headlineSmall),
                        ],
                      ),
                    ),
                    StatusChip(
                      status: s.status,
                      kind: s.status == 'PAID' ? StatusKind.success : StatusKind.info,
                      dense: true,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                InfoRow(label: tr('Total earnings'), value: Fmt.money(s.totalEarnings)),
                InfoRow(label: tr('Total deductions'), value: Fmt.money(s.totalDeductions)),
                if (s.dueDate != null) InfoRow(label: tr('Due date'), value: Fmt.date(s.dueDate)),
                if (s.paidOn != null) InfoRow(label: tr('Paid on'), value: Fmt.date(s.paidOn)),
                if (s.paymentMode != null) InfoRow(label: tr('Mode'), value: s.paymentMode),
                if (s.paymentReference != null) InfoRow(label: tr('Reference'), value: s.paymentReference),
                for (final l in s.lines)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.name, style: context.tt.bodyMedium),
                              if (l.explanation != null) Text(l.explanation!, style: context.tt.bodySmall),
                            ],
                          ),
                        ),
                        Text(
                          '${l.isDeduction ? '−' : '+'} ${Fmt.money(l.amount)}',
                          style: context.tt.titleSmall!.copyWith(color: l.isDeduction ? p.danger : p.success),
                        ),
                      ],
                    ),
                  ),
                for (final w in s.warnings)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('• $w', style: context.tt.bodySmall!.copyWith(color: p.warning)),
                  ),
                const SizedBox(height: 14),
                GradientButton(label: tr('Download settlement (PDF)'), icon: Icons.download_rounded, loading: busy, onPressed: busy ? null : onSettlement),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// =============================================================================
// Resign form
// =============================================================================

class ResignPage extends StatefulWidget {
  const ResignPage({super.key, required this.rules});
  final ExitRules rules;

  @override
  State<ResignPage> createState() => _ResignPageState();
}

class _ResignPageState extends State<ResignPage> {
  final _reason = TextEditingController();
  String? _category;
  DateTime? _lastDay;
  bool _busy = false;
  ApiResult<dynamic>? _result;
  String? _localError;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  DateTime get _noticeEnd {
    final t = DateTime.now();
    return DateTime(t.year, t.month, t.day).add(Duration(days: widget.rules.noticeDays));
  }

  int get _shortfall {
    final d = _lastDay;
    if (d == null) return 0;
    final diff = _noticeEnd.difference(d).inDays;
    return diff > 0 ? diff : 0;
  }

  Future<void> _submit() async {
    if (_category == null) return setState(() => _localError = 'Choose a reason.');
    if (_reason.text.trim().isEmpty) return setState(() => _localError = 'Please tell us a little more.');
    final ok = await showConfirmDialog(
      context,
      title: tr('Submit resignation?'),
      message: tr('This is sent to your approver. You can withdraw it until it is approved.'),
      confirmLabel: tr('Submit'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _result = null;
      _localError = null;
    });
    final r = await ExitService.instance.resign(
      reasonCategory: _category!,
      reason: _reason.text,
      requestedLastDay: _lastDay == null ? null : Fmt.ymd(_lastDay!),
    );
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(r.message);
      return;
    }
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final rules = widget.rules;
    final today = DateTime.now();
    final first = DateTime(today.year, today.month, today.day);
    return PageScaffold(
      title: tr('Resign'),
      subtitle: tr('Notice period {0} days', [rules.noticeDays]),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          PickerField<String>(
            label: tr('Reason'),
            icon: Icons.help_outline_rounded,
            options: [for (final r in rules.reasons) PickerOption(value: r.code, label: r.label)],
            value: _category,
            onChanged: (v) => setState(() => _category = v),
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _reason,
            label: tr('Tell us more'),
            icon: Icons.notes_rounded,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 14),
          DateField(
            label: tr('Preferred last working day (optional)'),
            value: _lastDay,
            firstDate: first,
            lastDate: first.add(const Duration(days: 365)),
            initialPickerDate: _noticeEnd,
            onChanged: (d) => setState(() => _lastDay = d),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              _lastDay == null
                  ? 'If you leave this empty, it will be ${Fmt.date(_noticeEnd)} (after your notice period).'
                  : 'Your notice period ends on ${Fmt.date(_noticeEnd)}.',
              style: context.tt.bodySmall,
            ),
          ),
          if (_shortfall > 0)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.warning.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.warning.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: p.warning),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tr('{0} day(s) of notice would not be served. They may be recovered from your final settlement.', [_shortfall]),
                        style: context.tt.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_localError != null) ...[
            const SizedBox(height: 14),
            ApiBanner(message: _localError!),
          ],
          if (_result != null) ...[
            const SizedBox(height: 14),
            ApiBanner.result(_result!),
          ],
          const ApproverLine(module: 'EXIT'),
          const SizedBox(height: 20),
          GradientButton(label: tr('Submit resignation'), icon: Icons.send_rounded, loading: _busy, onPressed: _busy ? null : _submit),
        ],
      ),
    );
  }
}
