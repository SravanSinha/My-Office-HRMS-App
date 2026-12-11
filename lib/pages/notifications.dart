import 'package:flutter/material.dart';

import '../common/common_widgets.dart';
import '../common/navigation.dart';
import '../common/theme_manager.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';
import 'announcements.dart';
import '../services/team_service.dart';
import 'assets.dart';
import 'bonus.dart';
import 'exit_page.dart';
import 'gate_pass.dart';
import 'helpdesk.dart';
import 'loans.dart';
import 'optional_holidays.dart';
import 'payroll.dart';
import 'projects.dart';
import 'reimbursements.dart';
import 'shift_swaps.dart';
import 'shifts.dart';
import 'tax.dart';
import 'team_approvals.dart';
import 'visitors.dart';
import 'worklog.dart';

// =============================================================================
// Deep links
// =============================================================================

/// Opens the screen a notification (or a tapped push) points to.
/// [type] / [id] are `reference_type` / `reference_id`. Informational
/// notifications (no reference) do nothing.
Future<void> openNotificationTarget({String? type, int? id}) async {
  final nav = appNavigatorKey.currentState;
  if (nav == null || type == null) return;

  void tab(int index) {
    nav.popUntil((r) => r.isFirst);
    ShellController.instance.goTo(index);
  }

  Future<void> push(Widget page) => nav.push(MaterialPageRoute<void>(builder: (_) => page));

  // A reporting manager tapping a request of their team goes to Team approvals.
  const teamModule = {
    'leave_application': 'LEAVE',
    'attendance_correction': 'ATTENDANCE_REQUEST',
    'shift_swap': 'SHIFT_SWAP',
    'comp_off_request': 'COMP_OFF',
    'optional_holiday': 'OPTIONAL_HOLIDAY',
    'gate_pass': 'GATEPASS',
    'work_entry': 'WORKLOG',
    'exit': 'EXIT',
  };
  final module = teamModule[type];
  if (module != null && (TeamService.instance.counts[module] ?? 0) > 0) {
    await push(const TeamApprovalsPage());
    return;
  }

  switch (type) {
    case 'leave_application':
      tab(NavTab.leave);
    case 'comp_off_request':
      tab(NavTab.leave);
    case 'optional_holiday':
      await push(const OptionalHolidaysPage());
    case 'gate_pass':
      await push(const GatePassPage());
    case 'exit':
      await push(const ExitPage());
    case 'tax_proof':
      await push(const TaxPage());
    case 'loan':
      await push(const LoansPage());
    case 'bonus_payout':
      await push(const BonusPage());
    case 'attendance_correction':
      tab(NavTab.attendance);
    case 'task':
      if (id != null) await push(TaskDetailPage(taskId: id));
    case 'project':
      if (id != null) await push(ProjectDetailPage(projectId: id));
    case 'reimbursement':
      if (id != null) await push(ReimbursementDetailPage(reimbursementId: id));
    case 'payroll_record':
      if (id != null) await push(PayslipDetailPage(payslipId: id));
    case 'ticket':
      if (id != null) {
        await push(TicketDetailPage(ticketId: id));
      } else {
        await push(const HelpdeskPage());
      }
    case 'visit':
      await push(const MyVisitorsPage());
    case 'asset':
      await push(const MyAssetsPage());
    case 'announcement':
      await push(AnnouncementsPage(focusId: id));
    case 'shift_swap':
      await push(const ShiftSwapsPage());
    case 'work_entry':
      if (id != null) {
        await push(WorkEntryDetailPage(entryId: id));
      } else {
        await push(const WorkDiaryPage());
      }
    default:
    // employee_shift_assignment, employee_shift_assignment_bulk and
    // employee_shift_assignment_pattern all open "My shifts".
      if (type.startsWith('employee_shift_assignment')) await push(const MyShiftsPage());
  }
}

// =============================================================================
// Bell
// =============================================================================

/// Bell icon with the unread badge. Opens the inbox.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListenableBuilder(
      listenable: NotificationCenter.instance,
      builder: (context, _) {
        final n = NotificationCenter.instance.unread;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            AppIconButton(
              icon: n > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
              size: 42,
              tooltip: 'Notifications',
              onTap: () => pushPage(context, const NotificationsPage()),
            ),
            if (n > 0)
              Positioned(
                right: -2,
                top: -4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.danger,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.bgTop, width: 1.5),
                  ),
                  child: Text(
                    n > 99 ? '99+' : '$n',
                    style: context.tt.labelSmall!.copyWith(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// =============================================================================
// Inbox
// =============================================================================

class _Filter {
  const _Filter(this.key, this.label, {this.unreadOnly = false, this.prefix});
  final String key;
  final String label;
  final bool unreadOnly;
  final String? prefix; // event_prefix
}

const _filters = <_Filter>[
  _Filter('all', 'All'),
  _Filter('unread', 'Unread', unreadOnly: true),
  _Filter('leave', 'Leave', prefix: 'LEAVE'),
  _Filter('task', 'Tasks', prefix: 'TASK'),
  _Filter('project', 'Projects', prefix: 'PROJECT'),
  _Filter('reimb', 'Reimbursement', prefix: 'REIMBURSEMENT'),
  _Filter('pay', 'Payroll', prefix: 'PAY'),
  _Filter('att', 'Attendance', prefix: 'ATTENDANCE'),
  _Filter('ann', 'Announcements', prefix: 'ANNOUNCEMENT'),
  _Filter('sec', 'Security', prefix: 'PASSWORD'),
];

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  static const int _pageSize = 50;
  final _service = NotificationService.instance;
  final _center = NotificationCenter.instance;

  String _filterKey = 'all';
  List<AppNotification> _items = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _markingAll = false;
  bool _deletingRead = false;
  final Set<int> _selected = {};
  bool get _selecting => _selected.isNotEmpty;
  String? _error;

  _Filter get _filter => _filters.firstWhere((f) => f.key == _filterKey);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final f = _filter;
    final r = await _service.list(unreadOnly: f.unreadOnly, eventPrefix: f.prefix, limit: _pageSize);
    if (!mounted) return;
    final d = r.data;
    if (!r.ok || d == null) {
      setState(() {
        _loading = false;
        _error = silent && _items.isNotEmpty ? null : r.message;
      });
      if (silent) showAppSnack(context, r.message, error: true);
      return;
    }
    setState(() {
      _items = d.notifications;
      _hasMore = d.hasMore;
      _loading = false;
      _error = null;
      final ids = _items.map((e) => e.id).toSet();
      _selected.removeWhere((id) => !ids.contains(id));
    });
    // The unread count is global only when no category is selected.
    if (f.prefix == null) _center.set(d.unreadCount);
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _items.isEmpty) return;
    setState(() => _loadingMore = true);
    final f = _filter;
    final r = await _service.list(unreadOnly: f.unreadOnly, eventPrefix: f.prefix, limit: _pageSize, beforeId: _items.last.id);
    if (!mounted) return;
    final d = r.data;
    if (!r.ok || d == null) {
      setState(() => _loadingMore = false);
      showAppSnack(context, r.message, error: true);
      return;
    }
    setState(() {
      _loadingMore = false;
      _hasMore = d.hasMore;
      final known = _items.map((e) => e.id).toSet();
      _items = [..._items, ...d.notifications.where((n) => !known.contains(n.id))];
    });
  }

  Future<void> _open(AppNotification n) async {
    if (!n.isRead) {
      setState(() => _items = [for (final x in _items) x.id == n.id ? x.asRead() : x]);
      _center.set(_center.unread - 1);
      final r = await _service.markRead([n.id]);
      if (!mounted) return;
      if (!r.ok) {
        // Put it back so the list matches the server.
        setState(() => _items = [for (final x in _items) x.id == n.id ? n : x]);
        _center.refresh();
        showAppSnack(context, r.message, error: true);
      }
    }
    if (n.hasTarget) await openNotificationTarget(type: n.referenceType, id: n.referenceId);
  }

  Future<void> _markAll() async {
    setState(() => _markingAll = true);
    final r = await _service.markAllRead();
    if (!mounted) return;
    setState(() => _markingAll = false);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      setState(() => _items = [for (final x in _items) x.isRead ? x : x.asRead()]);
      _center.set(0);
      if (_filter.unreadOnly) _load(silent: true);
    }
  }

  /// Deletes every notification that is already read (never an unread one).
  /// Older pages that are not loaded yet are fetched first, so the whole
  /// current view is cleared, not only what is on screen.
  Future<void> _deleteRead() async {
    if (_deletingRead) return;
    setState(() => _deletingRead = true);

    final all = [..._items];
    var more = _hasMore;
    var pages = 0;
    while (more && pages < 20 && all.isNotEmpty) {
      final f = _filter;
      final r = await _service.list(unreadOnly: f.unreadOnly, eventPrefix: f.prefix, limit: _pageSize, beforeId: all.last.id);
      if (!mounted) return;
      final d = r.data;
      if (!r.ok || d == null) {
        setState(() => _deletingRead = false);
        showAppSnack(context, r.message, error: true);
        return;
      }
      final known = all.map((e) => e.id).toSet();
      all.addAll(d.notifications.where((n) => !known.contains(n.id)));
      more = d.hasMore;
      pages++;
    }
    final ids = [for (final n in all) if (n.isRead) n.id];
    setState(() => _deletingRead = false);
    if (ids.isEmpty) {
      showAppSnack(context, 'There are no read notifications to delete.');
      return;
    }
    setState(() => _deletingRead = true);
    final r = await _service.delete(ids);
    if (!mounted) return;
    setState(() => _deletingRead = false);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      final gone = ids.toSet();
      setState(() => _items = _items.where((x) => !gone.contains(x.id)).toList());
      _load(silent: true);
    }
  }

  /// Returns true when the server deleted it.
  Future<bool> _delete(AppNotification n) async {
    final r = await _service.delete([n.id]);
    if (!mounted) return false;
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      setState(() => _items = _items.where((x) => x.id != n.id).toList());
      if (!n.isRead) _center.set(_center.unread - 1);
    }
    return r.ok;
  }

  // ----------------------------------------------------------- selection

  void _toggle(AppNotification n) {
    setState(() {
      if (!_selected.add(n.id)) _selected.remove(n.id);
    });
  }

  void _clearSelection() => setState(_selected.clear);

  void _selectAll() {
    setState(() {
      if (_selected.length == _items.length) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll(_items.map((e) => e.id));
      }
    });
  }

  Future<void> _markSelectedRead() async {
    final ids = [for (final n in _items) if (_selected.contains(n.id) && !n.isRead) n.id];
    if (ids.isEmpty) return;
    final set = ids.toSet();
    setState(() {
      _items = [for (final x in _items) set.contains(x.id) ? x.asRead() : x];
      _selected.clear();
    });
    final r = await _service.markRead(ids);
    if (!mounted) return;
    if (r.ok) {
      _center.refresh();
      if (_filter.unreadOnly) _load(silent: true);
    } else {
      showAppSnack(context, r.message, error: true);
      _load(silent: true); // put the list back in line with the server
    }
  }

  Future<void> _deleteSelected() async {
    final ids = _selected.toList();
    if (ids.isEmpty) return;
    final r = await _service.delete(ids);
    if (!mounted) return;
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      final gone = ids.toSet();
      setState(() {
        _items = _items.where((x) => !gone.contains(x.id)).toList();
        _selected.clear();
      });
      _center.refresh();
    }
  }

  Widget _selectionBar(BuildContext context) {
    final p = context.pal;
    final chosen = _items.where((n) => _selected.contains(n.id)).toList();
    final anyUnread = chosen.any((n) => !n.isRead);
    final all = chosen.length == _items.length;
    return Padding(
      key: const ValueKey('selection_bar'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            AppIconButton(icon: Icons.close_rounded, size: 40, tooltip: 'Cancel', onTap: _clearSelection),
            const SizedBox(width: 10),
            Expanded(child: Text('${chosen.length} selected', style: context.tt.titleSmall)),
            AppIconButton(
              icon: all ? Icons.deselect_rounded : Icons.select_all_rounded,
              size: 40,
              tooltip: all ? 'Clear selection' : 'Select all',
              onTap: _selectAll,
            ),
            if (anyUnread) ...[
              const SizedBox(width: 8),
              AppIconButton(icon: Icons.done_all_rounded, size: 40, tooltip: 'Mark as read', onTap: _markSelectedRead),
            ],
            const SizedBox(width: 8),
            AppIconButton(icon: Icons.delete_outline_rounded, size: 40, tooltip: 'Delete', color: p.danger, onTap: _deleteSelected),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _items.any((n) => !n.isRead);
    final hasRead = _items.any((n) => n.isRead);
    return PopScope(
      canPop: !_selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _clearSelection(); // back closes selection first
      },
      child: PageScaffold(
        title: 'Notifications',
        subtitle: 'Updates from across the app',
        actions: [
          if (!_selecting && hasUnread)
            AppIconButton(
              icon: Icons.done_all_rounded,
              tooltip: 'Mark all as read',
              onTap: _markingAll ? null : _markAll,
            ),
          if (!_selecting && hasRead)
            AppIconButton(
              icon: Icons.delete_sweep_rounded,
              tooltip: 'Delete read notifications',
              color: context.pal.danger,
              onTap: _deletingRead ? null : _deleteRead,
            ),
        ],
        child: Column(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOut,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                fit: StackFit.passthrough,
                children: [...previous, if (current != null) current],
              ),
              child: _selecting
                  ? _selectionBar(context)
                  : FilterChipsRow<String>(
                key: const ValueKey('filters'),
                selected: _filterKey,
                onSelected: (v) {
                  if (v == _filterKey) return;
                  setState(() => _filterKey = v);
                  _load();
                },
                options: [for (final f in _filters) PickerOption(value: f.key, label: f.label)],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _body(context)),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const SkeletonList(count: 6);
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: _items.isEmpty
          ? ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          EmptyState(
            icon: Icons.notifications_off_outlined,
            title: _filter.unreadOnly ? 'Nothing unread' : 'No notifications',
            message: _filter.unreadOnly ? 'You are all caught up.' : 'New updates will appear here.',
          ),
        ],
      )
          : ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == _items.length) {
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Center(
                child: SoftButton(
                  label: _loadingMore ? 'Loading…' : 'Load older',
                  icon: Icons.history_rounded,
                  expanded: false,
                  height: 40,
                  onPressed: _loadingMore ? null : _loadMore,
                ),
              ),
            );
          }
          final n = _items[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Dismissible(
              key: ValueKey('notif_${n.id}'),
              direction: _selecting ? DismissDirection.none : DismissDirection.endToStart,
              confirmDismiss: (_) => _delete(n),
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 22),
                decoration: BoxDecoration(
                  color: context.pal.danger.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Icon(Icons.delete_outline_rounded, color: context.pal.danger),
              ),
              child: _NotificationTile(
                n: n,
                selecting: _selecting,
                selected: _selected.contains(n.id),
                onTap: () => _selecting ? _toggle(n) : _open(n),
                onLongPress: () => _toggle(n),
              ),
            ),
          );
        },
      ),
    );
  }
}

// -----------------------------------------------------------------------------

(IconData, Color) _styleOf(AppNotification n, AppPalette p) {
  final rejected = n.title.toLowerCase().contains('rejected');
  switch (n.eventCode) {
    case 'ATTENDANCE_SHIFT_ASSIGNED':
      return (Icons.schedule_rounded, p.info);
    case 'ATTENDANCE_CORRECTION_REVIEWED':
      return rejected ? (Icons.cancel_rounded, p.danger) : (Icons.check_circle_rounded, p.success);
    case 'SHIFT_SWAP_REQUESTED':
    case 'SHIFT_SWAP_ACCEPTED':
      return (Icons.swap_horiz_rounded, p.info);
    case 'SHIFT_SWAP_APPROVED':
      return (Icons.swap_horiz_rounded, p.success);
    case 'SHIFT_SWAP_REJECTED':
      return (Icons.swap_horiz_rounded, p.danger);
    case 'SHIFT_SWAP_CANCELLED':
      return (Icons.swap_horiz_rounded, p.textMuted);
    case 'GATEPASS_REQUESTED':
    case 'GATEPASS_OUT':
    case 'GATEPASS_IN':
      return (Icons.exit_to_app_rounded, p.info);
    case 'GATEPASS_APPROVED':
    case 'GATEPASS_ISSUED':
      return (Icons.exit_to_app_rounded, p.success);
    case 'GATEPASS_REJECTED':
    case 'GATEPASS_REVOKED':
      return (Icons.exit_to_app_rounded, p.danger);
    case 'GATEPASS_CANCELLED':
      return (Icons.exit_to_app_rounded, p.textMuted);
    case 'COMP_OFF_REQUESTED':
      return (Icons.more_time_rounded, p.info);
    case 'COMP_OFF_APPROVED':
      return (Icons.more_time_rounded, p.success);
    case 'COMP_OFF_REJECTED':
      return (Icons.more_time_rounded, p.danger);
    case 'EXIT_SUBMITTED':
    case 'EXIT_WITHDRAWN':
      return (Icons.logout_rounded, p.warning);
    case 'EXIT_APPROVED':
    case 'FNF_APPROVED':
    case 'FNF_PAID':
      return (Icons.logout_rounded, p.success);
    case 'EXIT_REJECTED':
      return (Icons.logout_rounded, p.danger);
    case 'LOAN_REQUESTED':
      return (Icons.account_balance_wallet_rounded, p.info);
    case 'LOAN_APPROVED':
    case 'LOAN_DISBURSED':
      return (Icons.account_balance_wallet_rounded, p.success);
    case 'LOAN_REJECTED':
      return (Icons.account_balance_wallet_rounded, p.danger);
    case 'LOAN_CANCELLED':
      return (Icons.account_balance_wallet_rounded, p.warning);
    case 'BONUS_PAYOUT_PENDING':
      return (Icons.card_giftcard_rounded, p.info);
    case 'BONUS_APPROVED':
      return (Icons.card_giftcard_rounded, p.success);
    case 'TAX_PROOF_SUBMITTED':
    case 'TAX_PROOF_REVIEWED':
      return (Icons.request_page_rounded, p.info);
    case 'WORKLOG_APPROVED':
      return (Icons.verified_rounded, p.success);
    case 'WORKLOG_RETURNED':
      return (Icons.reply_rounded, p.danger);
    case 'LEAVE_APPROVED':
    case 'REIMBURSEMENT_APPROVED':
      return (Icons.check_circle_rounded, p.success);
    case 'LEAVE_REJECTED':
    case 'REIMBURSEMENT_REJECTED':
      return (Icons.cancel_rounded, p.danger);
    case 'REIMBURSEMENT_PAID':
      return (Icons.payments_rounded, p.success);
    case 'PROJECT_TEAM_ALLOCATED':
      return (Icons.group_add_rounded, p.info);
    case 'PROJECT_HEAD_ASSIGNED':
      return (Icons.workspace_premium_rounded, p.success);
    case 'PROJECT_HEAD_REVOKED':
      return (Icons.groups_rounded, p.textMuted);
    case 'TASK_ASSIGNED':
    case 'TASK_REASSIGNED':
      return (Icons.assignment_ind_rounded, p.danger);
    case 'TASK_IN_REVIEW':
      return (Icons.rate_review_rounded, p.info);
    case 'TASK_COMPLETED':
      return (Icons.task_alt_rounded, p.success);
    case 'TASK_REOPENED':
      return (Icons.replay_rounded, p.orange);
    case 'PAYSLIP_FINALIZED':
      return (Icons.receipt_long_rounded, p.success);
    case 'PAYMENT_RECORDED':
      return (Icons.account_balance_wallet_rounded, p.success);
    case 'TICKET_CREATED':
    case 'TICKET_ASSIGNED':
      return (Icons.support_agent_rounded, p.info);
    case 'TICKET_REPLY':
      return (Icons.mark_chat_unread_rounded, p.primary);
    case 'TICKET_STATUS':
      return (Icons.sync_alt_rounded, p.warning);
    case 'VISITOR_ARRIVED':
      return (Icons.how_to_reg_rounded, p.success);
    case 'ASSET_ASSIGNED':
      return (Icons.devices_other_rounded, p.info);
    case 'PASSWORD_CHANGED':
    case 'PASSWORD_RESET_SUCCESSFUL':
      return (Icons.security_rounded, p.danger);
    case 'ANNOUNCEMENT_PUBLISHED':
      return n.title.toLowerCase().contains('pinned') ? (Icons.push_pin_rounded, p.accent) : (Icons.campaign_rounded, p.primary);
    default:
      return (Icons.notifications_rounded, p.primary);
  }
}

String _ago(DateTime? at) {
  if (at == null) return '';
  final d = DateTime.now().difference(at);
  if (d.inMinutes < 1) return 'Just now';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  if (d.inDays == 1) return 'Yesterday';
  if (d.inDays < 7) return '${d.inDays}d ago';
  return Fmt.date(at.toLocal());
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.n,
    required this.onTap,
    required this.onLongPress,
    this.selecting = false,
    this.selected = false,
  });
  final AppNotification n;
  final bool selecting;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (icon, color) = _styleOf(n, p);
    return GestureDetector(
      onLongPress: onLongPress,
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        borderColor: selected ? p.primary : (n.isRead ? null : color.withValues(alpha: 0.45)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (selecting) ...[
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? p.primary : Colors.transparent,
                    border: Border.all(color: selected ? p.primary : p.textMuted, width: 2),
                  ),
                  child: selected ? Icon(Icons.check_rounded, size: 16, color: p.onPrimary) : null,
                ),
              ),
              const SizedBox(width: 12),
            ],
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, size: 22, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          n.title,
                          style: n.isRead ? context.tt.titleSmall : context.tt.titleSmall!.copyWith(fontWeight: FontWeight.w800),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (!n.isRead) ...[
                        const SizedBox(width: 8),
                        Container(width: 9, height: 9, decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(n.body, style: context.tt.bodyMedium, maxLines: 3, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(_ago(n.createdAt), style: context.tt.bodySmall),
                      if (n.isHigh) ...[
                        const SizedBox(width: 10),
                        Container(width: 7, height: 7, decoration: BoxDecoration(color: p.danger, shape: BoxShape.circle)),
                        const SizedBox(width: 5),
                        Text('Important', style: context.tt.bodySmall!.copyWith(color: p.danger)),
                      ],
                      const Spacer(),
                      if (n.hasTarget) Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
