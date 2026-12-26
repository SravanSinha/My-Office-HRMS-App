import 'package:flutter/material.dart';

import '../../widgets/approval_stepper.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/approver_line.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/leave_model.dart';
import '../../services/comp_off_service.dart';
import '../../services/leave_service.dart';
import 'comp_off_page.dart';

class LeavePage extends StatefulWidget {
  const LeavePage({super.key});

  @override
  State<LeavePage> createState() => _LeavePageState();
}

class _LeavePageState extends State<LeavePage> {
  int _tab = 0;
  int _epoch = 0;

  /// The comp-off tab only exists when the organization uses comp-off.
  bool _compOffOn = false;

  @override
  void initState() {
    super.initState();
    _checkCompOff();
    ShellController.instance.leaveApply.addListener(_onApplyRequest);
  }

  @override
  void dispose() {
    ShellController.instance.leaveApply.removeListener(_onApplyRequest);
    super.dispose();
  }

  void _onApplyRequest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _apply();
    });
  }

  Future<void> _checkCompOff() async {
    final r = await CompOffService.instance.mine();
    if (!mounted) return;
    final on = r.ok && (r.data?.summary.enabled ?? false);
    if (on != _compOffOn) {
      setState(() {
        _compOffOn = on;
        if (!on && _tab > 1) _tab = 0;
      });
    }
  }

  Future<void> _apply() async {
    final msg = await showAppSheet<String>(
      context,
      title: tr('Apply for leave'),
      subtitle: tr('Pending days are reserved until it is reviewed'),
      builder: (_) => const _ApplySheet(),
    );
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  Future<void> _requestCompOff() async {
    final msg = await showCompOffRequestSheet(context);
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      setState(() => _epoch++);
    }
  }

  Widget _body() {
    switch (_tab) {
      case 0:
        return const _BalancesTab();
      case 1:
        return _ApplicationsTab(onChanged: () => setState(() => _epoch++));
      default:
        return CompOffTab(onChanged: () => setState(() {}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final compOffTab = _compOffOn && _tab == 2;
    return PageScaffold(
      isTab: true,
      title: tr('Leave'),
      floatingActionButton: compOffTab
          ? GradientFab(label: tr('Request'), icon: Icons.more_time_rounded, onPressed: _requestCompOff)
          : GradientFab(label: tr('Apply'), icon: Icons.add_rounded, onPressed: _apply),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SegmentTabs(
              labels: [
                'Balances',
                'Applications',
                if (_compOffOn) 'Comp-off',
              ],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: KeyedSubtree(
                key: ValueKey('$_tab$_epoch'),
                child: _body(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Balances
// =============================================================================

class _BalancesTab extends StatefulWidget {
  const _BalancesTab();

  @override
  State<_BalancesTab> createState() => _BalancesTabState();
}

class _BalancesTabState extends State<_BalancesTab> {
  late int _year = DateTime.now().year;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().year;
    return Column(
      children: [
        FilterChipsRow<int>(
          options: [for (final y in [now - 1, now, now + 1]) PickerOption(value: y, label: '$y')],
          selected: _year,
          onSelected: (y) => setState(() => _year = y),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ApiLoader<List<LeaveBalance>>(
            reloadKey: _year,
            loader: () => LeaveService.instance.balances(leaveYear: _year),
            builder: (context, list, refresh) {
              if (list.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: 360,
                      child: EmptyState(
                        icon: Icons.beach_access_rounded,
                        title: tr('No balances for {0}', [_year]),
                        message: tr('Your admin sets up yearly leave balances.'),
                      ),
                    ),
                  ],
                );
              }
              final totalAvail = list.fold<double>(0, (s, b) => s + b.available);
              final p = context.pal;
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                children: [
                  FadeSlideIn(
                    child: GlassCard(
                      radius: AppRadius.xl,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [p.primary.withValues(alpha: 0.3), p.secondary.withValues(alpha: 0.12)],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(tr('Total available'), style: context.tt.bodyMedium),
                                const SizedBox(height: 4),
                                Text(tr('{0} days', [Fmt.days(totalAvail)]), style: context.tt.displaySmall),
                              ],
                            ),
                          ),
                          Icon(Icons.beach_access_rounded, size: 46, color: p.primary.withValues(alpha: 0.8)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < list.length; i++)
                    FadeSlideIn(
                      delay: Duration(milliseconds: 60 * (i + 1)),
                      child: Padding(padding: const EdgeInsets.only(bottom: 12), child: _BalanceCard(balance: list[i])),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.balance});
  final LeaveBalance balance;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final b = balance;
    final total = b.opening + b.allocated;
    Widget stat(String label, double v, Color c) => Expanded(
          child: Column(
            children: [
              Text(Fmt.days(v), style: context.tt.titleMedium!.copyWith(color: c)),
              const SizedBox(height: 2),
              Text(label, style: context.tt.bodySmall),
            ],
          ),
        );
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(b.leaveTypeName, style: context.tt.titleMedium)),
              Text(tr('{0} left', [Fmt.days(b.available)]), style: context.tt.titleSmall!.copyWith(color: p.success)),
            ],
          ),
          const SizedBox(height: 12),
          AppProgress(value: total <= 0 ? 0 : (b.used + b.pending) / total, color: p.primary, height: 9),
          const SizedBox(height: 14),
          Row(
            children: [
              stat('Opening', b.opening, p.textPrimary),
              stat('Allocated', b.allocated, p.textPrimary),
              stat('Used', b.used, p.danger),
              stat('Pending', b.pending, p.warning),
              stat('Available', b.available, p.success),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Applications
// =============================================================================

class _ApplicationsTab extends StatefulWidget {
  const _ApplicationsTab({required this.onChanged});
  final VoidCallback onChanged;

  @override
  State<_ApplicationsTab> createState() => _ApplicationsTabState();
}

class _ApplicationsTabState extends State<_ApplicationsTab> {
  String _status = 'ALL';
  int? _year;
  int _epoch = 0;

  static final _filters = [
    PickerOption(value: 'ALL', label: tr('All')),
    PickerOption(value: 'PENDING', label: tr('Pending')),
    PickerOption(value: 'APPROVED', label: tr('Approved')),
    PickerOption(value: 'REJECTED', label: tr('Rejected')),
    PickerOption(value: 'CANCELLED', label: tr('Cancelled')),
  ];

  Future<void> _cancel(LeaveApplication a) async {
    final ok = await showConfirmDialog(
      context,
      title: tr('Cancel this leave?'),
      message: a.status.toUpperCase() == 'APPROVED'
          ? 'Your approved leave will be cancelled and the days returned to your balance.'
          : 'Your pending request will be withdrawn.',
      confirmLabel: tr('Cancel leave'),
      cancelLabel: tr('Keep it'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    final r = await LeaveService.instance.cancel(a.id);
    if (!mounted) return;
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ApiLoader<List<LeaveApplication>>(
      reloadKey: _epoch,
      refreshable: false,
      loader: () => LeaveService.instance.myApplications(),
      builder: (context, all, refresh) {
        final p = context.pal;
        final years = {for (final a in all) a.startDate?.year ?? 0}..remove(0);
        final yearList = years.toList()..sort((a, b) => b.compareTo(a));
        final year = _year != null && yearList.contains(_year) ? _year : (yearList.isEmpty ? null : yearList.first);
        final filtered = all.where((a) {
          if (year != null && a.startDate?.year != year) return false;
          if (_status != 'ALL' && a.status.toUpperCase() != _status) return false;
          return true;
        }).toList()
          ..sort((a, b) => (b.startDate ?? DateTime(2000)).compareTo(a.startDate ?? DateTime(2000)));

        return Column(
          children: [
            FilterChipsRow<String>(
              options: _filters,
              selected: _status,
              onSelected: (v) => setState(() => _status = v),
              trailing: yearList.length > 1
                  ? FilterDropdown<int>(
                      title: tr('Year'),
                      options: [for (final y in yearList) PickerOption(value: y, label: '$y')],
                      selected: year ?? yearList.first,
                      onSelected: (v) => setState(() => _year = v),
                      allValue: yearList.first,
                    )
                  : null,
            ),
            const SizedBox(height: 10),
            Expanded(
              child: RefreshIndicator(
                onRefresh: refresh,
                color: p.primary,
                backgroundColor: p.sheet,
                child: filtered.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: 340,
                            child: EmptyState(
                              icon: Icons.event_note_rounded,
                              title: tr('No applications'),
                              message: tr('Tap "Apply" to request leave.'),
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                        children: [
                          for (final a in filtered)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _ApplicationCard(application: a, onCancel: a.canCancel ? () => _cancel(a) : null),
                            ),
                        ],
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ApplicationCard extends StatelessWidget {
  const _ApplicationCard({required this.application, this.onCancel});
  final LeaveApplication application;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final a = application;
    final same = a.startDate != null && a.endDate != null && Fmt.ymd(a.startDate!) == Fmt.ymd(a.endDate!);
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(a.leaveTypeName, style: context.tt.titleMedium)),
              StatusChip(status: a.status),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.date_range_rounded, size: 17, color: p.textMuted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  same ? Fmt.date(a.startDate) : '${Fmt.date(a.startDate)}  →  ${Fmt.date(a.endDate)}',
                  style: context.tt.titleSmall,
                ),
              ),
              Text(tr('{0} day(s)', [Fmt.days(a.totalDays)]), style: context.tt.labelMedium),
            ],
          ),
          if (a.reason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(a.reason, style: context.tt.bodyMedium),
          ],
          if (a.reviewRemarks != null || a.reviewedByName != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: p.glassFill, borderRadius: BorderRadius.circular(12)),
              child: Text(
                [
                  if (a.reviewedByName != null) 'Reviewed by ${a.reviewedByName}',
                  if (a.reviewRemarks != null) a.reviewRemarks!,
                ].join(' · '),
                style: context.tt.bodySmall,
              ),
            ),
          ],
          ApprovalStepper(record: a.raw),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text(tr('Applied {0}', [Fmt.date(a.createdAt)]), style: context.tt.bodySmall)),
              if (onCancel != null)
                GestureDetector(
                  onTap: onCancel,
                  child: Text(tr('Cancel'), style: context.tt.labelMedium!.copyWith(color: p.danger)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Apply sheet
// =============================================================================

class _ApplySheet extends StatefulWidget {
  const _ApplySheet();

  @override
  State<_ApplySheet> createState() => _ApplySheetState();
}

class _ApplySheetState extends State<_ApplySheet> {
  final _reason = TextEditingController();
  late final Future<List<ApiResult<Object?>>> _loadF;

  int? _typeId;
  DateTime? _start;
  DateTime? _end;
  bool _busy = false;
  ApiResult<dynamic>? _result;
  final Map<String, String> _errors = {};

  @override
  void initState() {
    super.initState();
    // Balances are always re-fetched before the form is shown.
    _loadF = Future.wait<ApiResult<Object?>>([
      LeaveService.instance.types(),
      LeaveService.instance.balances(),
    ]);
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    _errors.clear();
    if (_typeId == null) _errors['type'] = 'Choose a leave type';
    if (_start == null) _errors['start'] = 'Choose a start date';
    if (_end == null) _errors['end'] = 'Choose an end date';
    if (_start != null && _end != null && _end!.isBefore(_start!)) _errors['end'] = 'End date is before the start date';
    if (_reason.text.trim().isEmpty) _errors['reason'] = 'Please add a reason';
    if (_errors.isNotEmpty) {
      setState(() {});
      return;
    }
    setState(() {
      _busy = true;
      _result = null;
    });
    final r = await LeaveService.instance.apply(
      leaveTypeId: _typeId!,
      startDate: Fmt.ymd(_start!),
      endDate: Fmt.ymd(_end!),
      reason: _reason.text.trim(),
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
    return FutureBuilder<List<ApiResult<Object?>>>(
      future: _loadF,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Column(
            children: [
              SkeletonBox(height: 56, radius: AppRadius.md),
              SizedBox(height: 14),
              SkeletonBox(height: 56, radius: AppRadius.md),
              SizedBox(height: 14),
              SkeletonBox(height: 56, radius: AppRadius.md),
            ],
          );
        }
        final typesRes = snap.data![0];
        final balRes = snap.data![1];
        if (!typesRes.ok) return ApiBanner.result(typesRes);
        final types = (typesRes.data as List).cast<LeaveType>();
        final balances = balRes.ok ? (balRes.data as List).cast<LeaveBalance>() : <LeaveBalance>[];
        if (types.isEmpty) {
          return EmptyState(
            icon: Icons.beach_access_rounded,
            title: tr('No leave types yet'),
            message: tr('Your admin has not created any leave types.'),
          );
        }
        final year = (_start ?? DateTime.now()).year;
        final bal = balances.where((b) => b.leaveTypeId == _typeId && b.leaveYear == year).firstOrNull;
        final p = context.pal;
        final days = (_start != null && _end != null && !_end!.isBefore(_start!))
            ? _end!.difference(_start!).inDays + 1
            : null;
        final now = DateTime.now();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            PickerField<int>(
              label: tr('Leave type'),
              icon: Icons.category_rounded,
              value: _typeId,
              errorText: _errors['type'],
              options: [
                for (final t in types)
                  PickerOption(
                    value: t.id,
                    label: '${t.name} (${t.code})',
                    subtitle: '${Fmt.days(t.annualAllocation)} days a year${t.isPaid ? ' · Paid' : ' · Unpaid'}'
                        '${t.carryForward ? (t.maxCarryForwardDays != null ? ' · Carry forward up to ${Fmt.days(t.maxCarryForwardDays!)}' : ' · Carries forward') : ''}',
                  ),
              ],
              onChanged: (v) => setState(() => _typeId = v),
            ),
            if (_typeId != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(
                  bal == null ? 'No balance found for $year.' : 'You have ${bal.available.toStringAsFixed(2)} days available',
                  style: context.tt.bodySmall!.copyWith(color: bal == null ? p.warning : p.success),
                ),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: DateField(
                    label: tr('From'),
                    value: _start,
                    errorText: _errors['start'],
                    firstDate: DateTime(now.year - 1),
                    lastDate: DateTime(now.year + 2, 12, 31),
                    onChanged: (d) => setState(() {
                      _start = d;
                      if (_end != null && _end!.isBefore(d)) _end = d;
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DateField(
                    label: tr('To'),
                    value: _end,
                    errorText: _errors['end'],
                    initialPickerDate: _start,
                    firstDate: _start ?? DateTime(now.year - 1),
                    lastDate: DateTime(now.year + 2, 12, 31),
                    onChanged: (d) => setState(() => _end = d),
                  ),
                ),
              ],
            ),
            if (days != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(
                  tr('About {0} calendar day(s). The final count is calculated by the server.', [days]),
                  style: context.tt.bodySmall,
                ),
              ),
            const SizedBox(height: 14),
            TextField(
              controller: _reason,
              minLines: 3,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              style: context.tt.bodyLarge,
              decoration: InputDecoration(labelText: tr('Reason'), alignLabelWithHint: true, errorText: _errors['reason']),
            ),
            if (_result != null) ...[
              const SizedBox(height: 14),
              ApiBanner.result(_result!),
            ],
            const ApproverLine(module: 'LEAVE'),
            const SizedBox(height: 18),
            GradientButton(label: tr('Submit application'), loading: _busy, onPressed: _submit),
          ],
        );
      },
    );
  }
}
