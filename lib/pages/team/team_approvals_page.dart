import 'package:flutter/material.dart';

import '../../widgets/approval_stepper.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/form_widgets.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/attendance_model.dart';
import '../../models/team_model.dart';
import '../../services/team_service.dart';

/// Label and icon of each flow a manager can approve.
const Map<String, (String, IconData)> teamFlows = {
  'LEAVE': ('Leave', Icons.beach_access_rounded),
  'ATTENDANCE_REQUEST': ('Attendance', Icons.fingerprint_rounded),
  'SHIFT_SWAP': ('Shift swap', Icons.swap_horiz_rounded),
  'COMP_OFF': ('Comp-off', Icons.more_time_rounded),
  'OPTIONAL_HOLIDAY': ('Optional holiday', Icons.celebration_rounded),
  'GATEPASS': ('Gate pass', Icons.exit_to_app_rounded),
  'WORKLOG': ('Work diary', Icons.edit_note_rounded),
  'EXIT': ('Resignation', Icons.logout_rounded),
  'LOAN': ('Loan / advance', Icons.account_balance_wallet_rounded),
  'BONUS': ('Bonus payout', Icons.card_giftcard_rounded),
};

String flowLabel(String module) =>
    tr(teamFlows[module]?.$1 ?? Fmt.humanize(module));
IconData flowIcon(String module) =>
    teamFlows[module]?.$2 ?? Icons.approval_rounded;

// =============================================================================
// Team approvals
// =============================================================================

class TeamApprovalsPage extends StatefulWidget {
  const TeamApprovalsPage({super.key, this.isTab = false, this.headerBottom});

  /// Shown inside the Inbox tab (Approvals segment).
  final bool isTab;
  final Widget? headerBottom;

  @override
  State<TeamApprovalsPage> createState() => _TeamApprovalsPageState();
}

class _TeamApprovalsPageState extends State<TeamApprovalsPage> {
  int _epoch = 0;
  String _module = 'ALL';
  String? _busyKey;

  String _key(TeamApprovalItem i) => '${i.module}-${i.id}';

  Future<void> _decide(TeamApprovalItem item, bool approve) async {
    String note = '';
    if (approve) {
      final ok = await showConfirmDialog(
        context,
        title: tr('Approve this {0} request?', [flowLabel(item.module).toLowerCase()]),
        message: '${item.employeeName}: ${item.summary}',
        confirmLabel: tr('Approve'),
      );
      if (!ok || !mounted) return;
    } else {
      final n = await askNote(
        context,
        title: tr('Reject this request?'),
        subtitle: '${item.employeeName}: ${item.summary}',
        label: tr('Reason (the employee will see it)'),
        confirm: 'Reject',
        destructive: true,
        mustFill: true,
      );
      if (n == null || !mounted) return;
      note = n;
    }
    setState(() => _busyKey = _key(item));
    final r =
        await TeamService.instance.review(item, approve: approve, note: note);
    if (!mounted) return;
    setState(() => _busyKey = null);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      setState(() =>
          _epoch++); // with two levels the item leaves the list after my step
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: widget.isTab ? 'Inbox' : 'Team approvals',
      isTab: widget.isTab,
      tabs: widget.headerBottom,
      actions: [
        AppIconButton(
          icon: Icons.history_rounded,
          size: 42,
          tooltip: tr('Team requests'),
          onTap: () => pushPage<void>(context, const TeamHistoryPage()),
        ),
      ],
      child: ApiLoader<TeamPending>(
        reloadKey: _epoch,
        loader: () => TeamService.instance.pendingItems(),
        builder: (context, data, refresh) {
          final modules = data.counts.keys.toList();
          final selected =
              _module == 'ALL' || modules.contains(_module) ? _module : 'ALL';
          final shown = data.items
              .where((i) => selected == 'ALL' || i.module == selected)
              .toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 40),
            children: [
              if (modules.length > 1)
                FilterChipsRow<String>(
                  options: [
                    PickerOption(value: 'ALL', label: tr('All ({0})', [data.total])),
                    for (final m in modules)
                      PickerOption(
                          value: m,
                          label: '${flowLabel(m)} (${data.counts[m]})'),
                  ],
                  selected: selected,
                  onSelected: (v) => setState(() => _module = v),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: shown.isEmpty
                    ? SizedBox(
                        height: 340,
                        child: EmptyState(
                          icon: Icons.task_alt_rounded,
                          title: tr('All caught up'),
                          message:
                              tr('No requests from your team are waiting for you.'),
                        ),
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < shown.length; i++)
                            FadeSlideIn(
                              delay:
                                  Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _ApprovalCard(
                                  item: shown[i],
                                  busy: _busyKey == _key(shown[i]),
                                  onApprove: () => _decide(shown[i], true),
                                  onReject: () => _decide(shown[i], false),
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard(
      {required this.item,
      required this.busy,
      required this.onApprove,
      required this.onReject});
  final TeamApprovalItem item;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppAvatar(name: item.employeeName, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.employeeName,
                        style: context.tt.titleSmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    Text(
                      [
                        item.employeeCode,
                        if (item.submittedAt != null)
                          'Sent ${Fmt.dateTime(item.submittedAt)}'
                      ].where((e) => e.isNotEmpty).join(' · '),
                      style: context.tt.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: p.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(flowIcon(item.module), size: 14, color: p.primary),
                    const SizedBox(width: 5),
                    Text(flowLabel(item.module),
                        style: context.tt.labelSmall!.copyWith(
                            color: p.primary, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(item.summary, style: context.tt.bodyMedium),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                  child: SoftButton(
                      label: tr('Reject'),
                      icon: Icons.close_rounded,
                      danger: true,
                      height: 46,
                      onPressed: busy ? null : onReject)),
              const SizedBox(width: 12),
              Expanded(
                  child: GradientButton(
                      label: tr('Approve'),
                      icon: Icons.check_rounded,
                      height: 46,
                      loading: busy,
                      onPressed: busy ? null : onApprove)),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Requests of the team (history)
// =============================================================================

class TeamHistoryPage extends StatefulWidget {
  const TeamHistoryPage({super.key});

  @override
  State<TeamHistoryPage> createState() => _TeamHistoryPageState();
}

class _TeamHistoryPageState extends State<TeamHistoryPage> {
  late final List<String> _modules = TeamService.instance.modules;
  late String _module = _modules.isEmpty ? '' : _modules.first;
  String _status = 'ALL';

  static final _statuses = [
    PickerOption(value: 'ALL', label: tr('All')),
    PickerOption(value: 'PENDING', label: tr('Pending')),
    PickerOption(value: 'APPROVED', label: tr('Approved')),
    PickerOption(value: 'REJECTED', label: tr('Rejected')),
  ];

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Team requests'),
      child: _modules.isEmpty
          ? EmptyState(
              icon: Icons.groups_rounded,
              title: tr('Nothing to show'),
              message:
                  tr('You can see your team\'s requests once you may approve at least one type of request.'),
            )
          : Column(
              children: [
                FilterChipsRow<String>(
                    trailing: FilterDropdown<String>(
                      title: tr('Request type'),
                      options: [
                        for (final m in _modules)
                          PickerOption(value: m, label: flowLabel(m))
                      ],
                      selected: _module,
                      onSelected: (v) => setState(() => _module = v),
                    ),
                    options: [
                      ..._statuses,
                      if (_module == 'GATEPASS')
                        PickerOption(
                            value: 'AWAITING_ME', label: tr('Waiting for me')),
                    ],
                    selected: _module != 'GATEPASS' && _status == 'AWAITING_ME'
                        ? 'ALL'
                        : _status,
                    onSelected: (v) => setState(() => _status = v)),
                const SizedBox(height: 10),
                Expanded(
                  child: ApiLoader<List<Map<String, dynamic>>>(
                    reloadKey: '$_module-$_status',
                    loader: () => TeamService.instance.history(_module,
                        status: _status == 'ALL' ||
                                (_status == 'AWAITING_ME' &&
                                    _module != 'GATEPASS')
                            ? null
                            : _status),
                    builder: (context, rows, refresh) {
                      if (rows.isEmpty) {
                        return ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            SizedBox(
                              height: 320,
                              child: EmptyState(
                                  icon: Icons.inbox_rounded,
                                  title: tr('No requests'),
                                  message: tr('Nothing here for this filter.')),
                            ),
                          ],
                        );
                      }
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                        children: [
                          for (final r in rows)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _HistoryCard(
                                  module: _module, raw: r, onReviewed: refresh),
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

/// A request of someone in the team. The rows of the eight lists differ, so
/// the card reads the common keys and ignores what is missing.
class _HistoryCard extends StatefulWidget {
  const _HistoryCard(
      {required this.module, required this.raw, this.onReviewed});
  final String module;
  final Map<String, dynamic> raw;
  final Future<void> Function()? onReviewed;

  @override
  State<_HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends State<_HistoryCard> {
  String get module => widget.module;
  Map<String, dynamic> get raw => widget.raw;
  bool _busy = false;

  /// Batch 53: the server says I can act on this item at my step.
  bool get _canReview =>
      (module == 'GATEPASS' || module == 'WORKLOG') &&
      Json.boolOf(Json.map(raw['actions'])['can_review'], false);

  Future<void> _review(bool approve) async {
    final worklog = module == 'WORKLOG';
    String note = '';
    if (approve) {
      final ok = await showConfirmDialog(
        context,
        title:
            worklog ? tr('Verify this entry?') : tr('Approve this gate pass?'),
        message: _who,
        confirmLabel: worklog ? tr('Verify') : tr('Approve'),
      );
      if (!ok || !mounted) return;
    } else {
      final n = await askNote(
        context,
        title:
            worklog ? tr('Return this entry?') : tr('Reject this gate pass?'),
        subtitle: _who,
        label: tr('Reason (the employee will see it)'),
        confirm: worklog ? tr('Return') : tr('Reject'),
        destructive: true,
        mustFill: true,
      );
      if (n == null || !mounted) return;
      note = n;
    }
    setState(() => _busy = true);
    final r = await TeamService.instance.reviewFromList(
        module, Json.intOf(raw['id']) ?? 0,
        approve: approve, note: note);
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      await widget.onReviewed?.call();
    }
  }

  String get _who => _s('employee_name') ?? _person(raw['employee']);

  String? _s(String key) => Json.str(raw[key]);

  String _person(dynamic v) => v is Map
      ? (Json.str(v['name']) ?? Json.str(v['full_name']) ?? '')
      : (Json.str(v) ?? '');

  DateTime? _d(String key) => Json.date(raw[key]);

  static String _hm(String? v) {
    final d = v == null ? null : DateTime.tryParse(v);
    return d == null ? (v ?? '—') : Fmt.time(d.toLocal());
  }

  String _range(String a, String b) {
    final x = _d(a), y = _d(b);
    if (x == null) return '';
    if (y == null || Fmt.ymd(x) == Fmt.ymd(y)) return Fmt.date(x);
    return '${Fmt.date(x)} → ${Fmt.date(y)}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    String who = _s('employee_name') ?? _person(raw['employee']);
    String title = '';
    String detail = '';
    switch (module) {
      case 'LEAVE':
        title = _s('leave_type_name') ?? 'Leave';
        detail = [
          _range('start_date', 'end_date'),
          if (_s('total_days') != null) '${_s('total_days')} day(s)'
        ].where((e) => e.isNotEmpty).join(' · ');
      case 'ATTENDANCE_REQUEST':
        final pair = raw['_pair'];
        if (pair is Map) {
          final c = AttendanceCorrection(raw),
              o = AttendanceCorrection(Json.map(pair));
          title = tr('Missed day');
          detail = [
            if (_d('work_date') != null) Fmt.date(_d('work_date')),
            '${tr('In')} ${_hm(c.newValue)} · ${tr('Out')} ${_hm(o.newValue)}',
          ].join(' · ');
        } else {
          title = Fmt.humanize(_s('field_name') ?? 'Correction');
          detail = [
            if (_d('work_date') != null) Fmt.date(_d('work_date')),
            if (_s('new_value') != null) 'to ${_s('new_value')}'
          ].join(' · ');
        }
      case 'SHIFT_SWAP':
        who = _person(raw['requester']);
        title = 'Swap with ${_person(raw['peer'])}';
        detail = Fmt.date(_d('swap_date'));
      case 'COMP_OFF':
        title = 'Comp-off';
        detail = [
          'Worked ${Fmt.date(_d('work_date'))}',
          if (_s('days') != null) '${_s('days')} day(s)'
        ].join(' · ');
      case 'OPTIONAL_HOLIDAY':
        final h = Json.map(raw['holiday']);
        title = Json.str(h['name']) ?? 'Optional holiday';
        detail = Fmt.date(Json.date(h['date']));
      case 'GATEPASS':
        title = 'Gate pass ${_s('pass_number') ?? ''}'.trim();
        detail = [
          Fmt.date(_d('pass_date')),
          if (_s('out_time') != null) 'out ${_s('out_time')}'
        ].join(' · ');
      case 'WORKLOG':
        title = _s('title') ?? 'Work entry';
        detail = [
          if (_d('work_date') != null) Fmt.date(_d('work_date')),
          if (raw['duration_minutes'] != null)
            Fmt.minutes(Json.intOf(raw['duration_minutes']) ?? 0)
        ].join(' · ');
      case 'EXIT':
        title = 'Resignation';
        detail =
            'Last day ${Fmt.date(_d('last_working_day') ?? _d('requested_last_day'))}';
      default:
        title = flowLabel(module);
    }
    final status = (_s('status') ?? '').toUpperCase();
    final reason = _s('reason') ?? _s('review_remarks') ?? '';
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(flowIcon(module), size: 20, color: p.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: context.tt.titleSmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    if (who.isNotEmpty)
                      Text(who,
                          style: context.tt.bodySmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              if (status.isNotEmpty) StatusChip(status: status, dense: true),
            ],
          ),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(detail, style: context.tt.bodyMedium),
          ],
          if (reason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(reason, style: context.tt.bodySmall),
          ],
          ApprovalStepper(record: raw),
          if (_canReview) ...[
            const SizedBox(height: 10),
            Row(
              key: ValueKey('review-${raw['id']}'),
              children: [
                Expanded(
                  child: SoftButton(
                    label: module == 'WORKLOG' ? tr('Return') : tr('Reject'),
                    danger: true,
                    height: 40,
                    onPressed: _busy ? null : () => _review(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GradientButton(
                    label: module == 'WORKLOG' ? tr('Verify') : tr('Approve'),
                    height: 40,
                    loading: _busy,
                    onPressed: () => _review(true),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
