import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../widgets/attachments.dart';
import '../../widgets/approval_stepper.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/approver_line.dart';
import '../../widgets/filter_sheet.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/expense_model.dart';
import '../../models/project_model.dart';
import '../../services/expense_service.dart';
import '../../services/project_service.dart';

// =============================================================================
// List
// =============================================================================

class ReimbursementsPage extends StatefulWidget {
  const ReimbursementsPage({super.key});

  @override
  State<ReimbursementsPage> createState() => _ReimbursementsPageState();
}

class _ReimbursementsPageState extends State<ReimbursementsPage> {
  final _search = TextEditingController();
  String _status = 'ALL';
  String _query = '';
  int _epoch = 0;

  FilterValue _dates = const FilterValue();

  Future<void> _openFilters() async {
    final v = await showFilterSheet(context, groups: const [], initial: _dates);
    if (v != null && mounted) setState(() => _dates = v);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _newClaim() async {
    final msg = await pushPage<String>(context, const ClaimFormPage());
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      setState(() => _epoch++);
    }
  }

  Future<void> _open(Reimbursement r) async {
    final changed = await pushPage<bool>(context, ReimbursementDetailPage(reimbursementId: r.id));
    if (changed == true && mounted) setState(() => _epoch++);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageScaffold(
      title: tr('Reimbursements'),
      actions: [FilterAction(count: _dates.count, onTap: _openFilters)],
      floatingActionButton: GradientFab(label: tr('New claim'), icon: Icons.add_rounded, onPressed: _newClaim),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: AppTextField(
              controller: _search,
              label: tr('Search claims'),
              icon: Icons.search_rounded,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) => setState(() => _query = v.trim()),
              suffix: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: Icon(Icons.close_rounded, color: p.textMuted),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          FilterChipsRow<String>(
            selected: _status,
            onSelected: (v) => setState(() => _status = v),
            options: [
              PickerOption(value: 'ALL', label: tr('All')),
              PickerOption(value: 'PENDING', label: tr('Pending')),
              PickerOption(value: 'APPROVED', label: tr('Approved')),
              PickerOption(value: 'PAID', label: tr('Paid')),
              PickerOption(value: 'REJECTED', label: tr('Rejected')),
              PickerOption(value: 'CANCELLED', label: tr('Cancelled')),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ApiLoader<List<Reimbursement>>(
              reloadKey: '$_status|$_query|$_epoch',
              loader: () => ExpenseService.instance.mine(
                status: _status == 'ALL' ? null : _status,
                search: _query.isEmpty ? null : _query,
              ),
              builder: (context, list, refresh) {
                list = list.where((r) => _dates.matchesDate(r.expenseDate ?? r.createdAt)).toList();
                if (list.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      EmptyState(
                        icon: Icons.request_quote_rounded,
                        title: tr('No claims'),
                        message: _status == 'ALL' && _query.isEmpty
                            ? 'Tap "New claim" to get an expense reimbursed.'
                            : 'Nothing matches these filters.',
                      ),
                    ],
                  );
                }
                final total = list.fold<double>(0, (s, r) => s + r.amount);
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                      child: Text(
                        '${list.length} ${list.length == 1 ? 'claim' : 'claims'} · ${Fmt.money(total)}',
                        style: context.tt.labelMedium,
                      ),
                    ),
                    for (var i = 0; i < list.length; i++)
                      FadeSlideIn(
                        delay: Duration(milliseconds: 40 * (i > 8 ? 8 : i)),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _ClaimCard(r: list[i], onTap: () => _open(list[i])),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ClaimCard extends StatelessWidget {
  const _ClaimCard({required this.r, required this.onTap});
  final Reimbursement r;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return GlassCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(r.title, style: context.tt.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 10),
              Text(Fmt.money(r.amount), style: context.tt.titleMedium!.copyWith(color: p.primary)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (r.number.isNotEmpty) r.number,
              r.expenseTypeDisplay,
              if (r.expenseDate != null) Fmt.date(r.expenseDate),
            ].join(' · '),
            style: context.tt.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusChip(status: r.status, dense: true),
              if (r.projectName != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.folder_copy_rounded, size: 14, color: p.textMuted),
                    const SizedBox(width: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(r.projectName!, style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Detail
// =============================================================================

class ReimbursementDetailPage extends StatefulWidget {
  const ReimbursementDetailPage({super.key, required this.reimbursementId});
  final int reimbursementId;

  @override
  State<ReimbursementDetailPage> createState() => _ReimbursementDetailPageState();
}

class _ReimbursementDetailPageState extends State<ReimbursementDetailPage> {
  int _epoch = 0;
  bool _changed = false;
  bool _busy = false;

  Future<void> _cancel(Reimbursement r) async {
    final ok = await showConfirmDialog(
      context,
      title: tr('Cancel this claim?'),
      message: tr('{0} ({1}) will be cancelled. This cannot be undone.', [r.title, Fmt.money(r.amount)]),
      confirmLabel: tr('Cancel claim'),
      cancelLabel: tr('Keep'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final res = await ExpenseService.instance.cancel(r.id);
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnack(context, res.message, error: !res.ok);
    if (res.ok) {
      _changed = true;
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: PageScaffold(
        title: tr('Claim'),
        child: ApiLoader<Reimbursement>(
          reloadKey: _epoch,
          loader: () => ExpenseService.instance.detail(widget.reimbursementId),
          builder: (context, r, refresh) {
            final p = context.pal;
            final statusColor = switch (r.status) {
              'APPROVED' || 'PAID' => p.success,
              'REJECTED' => p.danger,
              'PENDING' => p.warning,
              _ => p.textMuted,
            };
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                GlassCard(
                  radius: AppRadius.xl,
                  borderColor: statusColor.withValues(alpha: 0.5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StatusChip(status: r.status),
                          const Spacer(),
                          if (r.number.isNotEmpty) Text(r.number, style: context.tt.bodySmall),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(Fmt.money(r.amount), style: context.tt.displaySmall),
                      const SizedBox(height: 4),
                      Text(r.title, style: context.tt.titleMedium),
                      if (r.description != null) ...[
                        const SizedBox(height: 8),
                        Text(r.description!, style: context.tt.bodyMedium),
                      ],
                    ],
                  ),
                ),
                if (r.status == 'REJECTED' && r.rejectionReason != null) ...[
                  const SizedBox(height: 12),
                  ApiBanner(message: r.rejectionReason!),
                ],
                if (r.reviewNotes != null) ...[
                  const SizedBox(height: 12),
                  GlassCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.rate_review_rounded, color: p.info),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(tr('Reviewer note'), style: context.tt.labelMedium),
                              const SizedBox(height: 2),
                              Text(r.reviewNotes!, style: context.tt.bodyMedium),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                ApprovalStepper(record: r.raw, padding: const EdgeInsets.only(top: 12)),
                SectionHeader(title: tr('Details')),
                GlassCard(
                  child: Column(
                    children: [
                      InfoRow(label: tr('Type'), value: r.expenseTypeDisplay, icon: Icons.category_rounded),
                      InfoRow(label: tr('Expense date'), value: r.expenseDate == null ? null : Fmt.date(r.expenseDate), icon: Icons.event_rounded),
                      InfoRow(
                        label: tr('Project'),
                        value: r.projectName == null ? null : (r.projectCode == null ? r.projectName : '${r.projectName} (${r.projectCode})'),
                        icon: Icons.folder_copy_rounded,
                      ),
                      InfoRow(label: tr('Submitted'), value: r.createdAt == null ? null : Fmt.dateTime(r.createdAt!.toLocal()), icon: Icons.send_rounded),
                      InfoRow(label: tr('Payout UPI ID'), value: r.payeeUpiId, icon: Icons.account_balance_wallet_rounded),
                      InfoRow(label: tr('Payee name'), value: r.payeeName, icon: Icons.person_outline_rounded),
                    ],
                  ),
                ),
                if (r.reviewedAt != null || r.reviewedBy != null) ...[
                  SectionHeader(title: tr('Review')),
                  GlassCard(
                    child: Column(
                      children: [
                        InfoRow(label: tr('Reviewed by'), value: r.reviewedBy, icon: Icons.verified_user_rounded),
                        InfoRow(label: tr('Reviewed on'), value: r.reviewedAt == null ? null : Fmt.dateTime(r.reviewedAt!.toLocal()), icon: Icons.event_available_rounded),
                      ],
                    ),
                  ),
                ],
                if (r.status == 'PAID' || r.paymentDate != null) ...[
                  SectionHeader(title: tr('Payment')),
                  GlassCard(
                    child: Column(
                      children: [
                        InfoRow(label: tr('Paid on'), value: r.paymentDate == null ? null : Fmt.date(r.paymentDate), icon: Icons.event_available_rounded),
                        InfoRow(label: tr('Method'), value: r.paymentMethodDisplay, icon: Icons.payments_rounded),
                        InfoRow(label: tr('Reference'), value: r.paymentReference, icon: Icons.tag_rounded),
                        InfoRow(label: tr('Paid by'), value: r.paidBy, icon: Icons.person_outline_rounded),
                      ],
                    ),
                  ),
                ],
                if (r.upiLink != null) ...[
                  SectionHeader(title: tr('Payout link')),
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('Your admin uses this link to pay you. It is shown for reference only.'),
                          style: context.tt.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        SelectableText(r.upiLink!, style: context.tt.bodySmall!.copyWith(color: p.textSecondary)),
                        const SizedBox(height: 10),
                        SoftButton(
                          label: tr('Copy link'),
                          icon: Icons.copy_rounded,
                          expanded: false,
                          height: 40,
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: r.upiLink!));
                            if (context.mounted) showAppSnack(context, 'Link copied.');
                          },
                        ),
                      ],
                    ),
                  ),
                ],
                if (r.documents.isNotEmpty) ...[
                  SectionHeader(title: tr('Receipts')),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final d in r.documents) RemoteAttachment(title: d.title, url: d.url, isImage: d.isImage),
                    ],
                  ),
                ],
                if (r.canCancel) ...[
                  const SizedBox(height: 24),
                  SoftButton(
                    label: _busy ? 'Cancelling…' : 'Cancel claim',
                    icon: Icons.cancel_outlined,
                    danger: true,
                    onPressed: _busy ? null : () => _cancel(r),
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

// =============================================================================
// New claim
// =============================================================================

class ClaimFormPage extends StatefulWidget {
  const ClaimFormPage({super.key});

  @override
  State<ClaimFormPage> createState() => _ClaimFormPageState();
}

class _ClaimFormPageState extends State<ClaimFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _amount = TextEditingController();
  final _upi = TextEditingController();
  final List<String> _files = [];

  String? _type;
  DateTime _date = DateTime.now();
  int? _projectId;
  bool _busy = false;
  String? _typeError;
  ApiResult<dynamic>? _result;
  late final Future<List<PickerOption<int>>> _projectsF = _loadProjects();

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _amount.dispose();
    _upi.dispose();
    super.dispose();
  }

  /// Projects I can attach a claim to. Built from the ids the API gives:
  /// allocations that carry a project id, plus the projects of my tasks.
  Future<List<PickerOption<int>>> _loadProjects() async {
    final allocF = ProjectService.instance.myProjects();
    final tasksF = ProjectService.instance.myTasks();
    final alloc = await allocF;
    final tasks = await tasksF;
    final byId = <int, String>{};
    for (final a in alloc.data ?? const <ProjectAllocation>[]) {
      final id = a.projectId;
      if (id != null) byId[id] = a.name;
    }
    for (final t in tasks.data ?? const <TaskModel>[]) {
      final id = t.projectId;
      if (id != null && t.projectName.isNotEmpty) byId.putIfAbsent(id, () => t.projectName);
    }
    return [for (final e in byId.entries) PickerOption(value: e.key, label: e.value)];
  }

  Future<void> _addFiles() async {
    final paths = await chooseAttachments(context);
    if (paths.isEmpty || !mounted) return;
    setState(() {
      for (final p in paths) {
        if (!_files.contains(p)) _files.add(p);
      }
    });
  }

  Future<void> _submit() async {
    setState(() => _typeError = _type == null ? 'Choose an expense type' : null);
    if (!(_formKey.currentState?.validate() ?? false) || _type == null) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    final amount = double.parse(_amount.text.trim().replaceAll(',', ''));
    final r = await ExpenseService.instance.create(
      title: _title.text.trim(),
      description: _description.text,
      expenseType: _type!,
      amount: amount.toStringAsFixed(2),
      expenseDate: Fmt.ymd(_date),
      projectId: _projectId,
      payeeUpiId: _upi.text,
      documentPaths: _files,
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

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return PageScaffold(
      title: tr('New claim'),
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            AppTextField(
              controller: _title,
              label: tr('Title'),
              icon: Icons.title_rounded,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
            ),
            const SizedBox(height: 14),
            PickerField<String>(
              label: tr('Expense type'),
              icon: Icons.category_rounded,
              value: _type,
              errorText: _typeError,
              options: [for (final t in kExpenseTypes) PickerOption(value: t.$1, label: t.$2)],
              onChanged: (v) => setState(() {
                _type = v;
                _typeError = null;
              }),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _amount,
              label: tr('Amount (₹)'),
              icon: Icons.currency_rupee_rounded,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              validator: (v) {
                final n = double.tryParse((v ?? '').trim().replaceAll(',', ''));
                return (n == null || n <= 0) ? 'Enter an amount greater than 0' : null;
              },
            ),
            const SizedBox(height: 14),
            DateField(
              label: tr('Expense date'),
              value: _date,
              firstDate: DateTime(now.year - 2),
              lastDate: DateTime(now.year, now.month, now.day),
              onChanged: (d) => setState(() => _date = d),
            ),
            FutureBuilder<List<PickerOption<int>>>(
              future: _projectsF,
              builder: (context, snap) {
                final options = snap.data ?? const <PickerOption<int>>[];
                if (options.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: PickerField<int>(
                    label: tr('Project (optional)'),
                    icon: Icons.folder_copy_rounded,
                    value: _projectId,
                    options: options,
                    onChanged: (v) => setState(() => _projectId = v),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _description,
              label: tr('Description (optional)'),
              icon: Icons.notes_rounded,
              maxLines: 4,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _upi,
              label: tr('Payout UPI ID (optional)'),
              hint: tr('Leave empty to use the UPI ID on your profile'),
              icon: Icons.account_balance_wallet_rounded,
              keyboardType: TextInputType.emailAddress,
            ),
            SectionHeader(title: tr('Receipts')),
            if (_files.isNotEmpty) ...[
              PickedFilesWrap(paths: _files, onRemove: (f) => setState(() => _files.remove(f))),
              const SizedBox(height: 10),
            ],
            SoftButton(
              label: _files.isEmpty ? 'Add receipt or invoice' : 'Add more',
              icon: Icons.attach_file_rounded,
              onPressed: _busy ? null : _addFiles,
            ),
            if (_result != null) ...[
              const SizedBox(height: 16),
              ApiBanner.result(_result!),
            ],
            const ApproverLine(module: 'REIMBURSEMENT'),
            const SizedBox(height: 22),
            GradientButton(label: tr('Submit claim'), icon: Icons.send_rounded, loading: _busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
