import 'package:flutter/material.dart';

import '../growth/hiring_pages.dart';
import '../growth/kudos_page.dart';
import '../growth/performance_page.dart';
import '../growth/surveys_page.dart';
import '../profile/profile_extras_pages.dart';
import '../profile/profile_page.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/fit_text.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../models/notification_model.dart';
import '../../services/notification_service.dart';
import '../announcements/announcements_page.dart';
import '../../services/team_service.dart';
import '../assets/my_assets_page.dart';
import '../bonus/bonus_page.dart';
import '../exit/resignation_page.dart';
import '../gate_pass/gate_pass_page.dart';
import '../helpdesk/helpdesk_page.dart';
import '../loans/loans_page.dart';
import '../holidays/optional_holidays_page.dart';
import '../payroll/payroll_page.dart';
import '../projects/projects_page.dart';
import '../reimbursements/reimbursements_page.dart';
import '../shifts/shift_swaps_page.dart';
import '../shifts/my_shifts_page.dart';
import '../tax/tax_page.dart';
import '../team/team_approvals_page.dart';
import '../visitors/my_visitors_page.dart';
import '../worklog/work_diary_page.dart';

// =============================================================================
// Deep links
// =============================================================================

/// Opens the screen a notification (or a tapped push) points to.
/// [type] / [id] are `reference_type` / `reference_id`. Informational
/// notifications (no reference) do nothing.
Future<void> openNotificationTarget({String? type, int? id, String? event}) async {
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
    // ---- batches 44-51 ----
    case 'attendance_record' || 'attendance':
      tab(NavTab.attendance);
    case 'survey':
      await push(id == null ? const SurveysPage() : SurveyDetailPage(surveyId: id));
    case 'recognition':
      await push(const KudosPage(initialTab: 1));
    case 'performance_review':
      final ev = (event ?? '').toUpperCase();
      final mine = ev != 'SELF_REVIEW_SUBMITTED';
      await push(id == null ? const PerformancePage() : ReviewDetailPage(reviewId: id, own: mine));
    case 'review_cycle':
      await push(const PerformancePage());
    case 'profile_change_request':
      await push(const MyCorrectionsPage());
    case 'employee_document':
      await push(const MyDocumentsPage());
    case 'referral_reward':
      await push(const ReferralsPage());
    case 'applicant':
      await push(const MyInterviewsPage());
    case 'employee':
      switch ((event ?? '').toUpperCase()) {
        case 'EMPLOYEE_PHOTO_RESET':
          await push(const OneTimePhotoPage());
        case 'JOB_CHANGE' || 'PROBATION_CONFIRMED' || 'PROBATION_EXTENDED' || 'EMPLOYMENT_ENDING':
          await push(const MyHistoryPage());
        default:
          await push(const ProfilePage());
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

/// Bell icon with the unread badge. Opens a small popup with the newest
/// notifications and a link to the Inbox tab.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key, this.onBrand = true});
  final bool onBrand;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotificationCenter.instance,
      builder: (context, _) {
        final n = NotificationCenter.instance.unread;
        return HeaderIconButton(
          onBrand: onBrand,
          icon: n > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
          tooltip: tr('Notifications'),
          badge: n,
          onTap: () => showNotificationPopup(context),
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
  const NotificationsPage({super.key, this.isTab = false, this.headerBottom});

  /// Shown as the Inbox tab of the shell.
  final bool isTab;
  final Widget? headerBottom;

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
    if (n.hasTarget) {
      await openNotificationTarget(type: n.referenceType, id: n.referenceId, event: n.eventCode);
      return;
    }
    if (!mounted) return;
    final deleted = await showNotificationMessage(context, n.asRead());
    if (deleted && mounted)
      setState(() => _items = [
            for (final x in _items)
              if (x.id != n.id) x
          ]);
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
    final ids = [
      for (final n in all)
        if (n.isRead) n.id
    ];
    setState(() => _deletingRead = false);
    if (ids.isEmpty) {
      showAppSnack(context, tr('There are no read notifications to delete.'));
      return;
    }
    final unread = all.length - ids.length;
    final ok = await showConfirmDialog(
      context,
      title: ids.length == 1 ? tr('Delete 1 read notification?') : '${tr('Delete')} ${ids.length} ${tr('read notifications?')}',
      message: unread > 0 ? tr("Unread ones stay. You can't undo this.") : tr("You can't undo this."),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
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

  /// Swiped away: hide it at once, offer Undo for a few seconds, and only
  /// then ask the server to delete it.
  Future<void> _swipeDelete(AppNotification n) async {
    final index = _items.indexWhere((x) => x.id == n.id);
    if (index < 0) return;
    setState(() => _items = [..._items]..removeAt(index));
    if (!n.isRead) _center.set(_center.unread - 1);
    final undone = await showUndoSnack(context, tr('Notification deleted'));
    if (!mounted) return;
    if (undone) {
      setState(() {
        final list = [..._items];
        list.insert(index.clamp(0, list.length), n);
        _items = list;
      });
      if (!n.isRead) _center.set(_center.unread + 1);
      return;
    }
    final r = await _service.delete([n.id]);
    if (!mounted) return;
    if (!r.ok) {
      showAppSnack(context, r.message, error: true);
      _load(silent: true); // put it back in line with the server
    }
  }

  /// Swiped the other way: mark it read (it stays in the list).
  Future<void> _swipeRead(AppNotification n) async {
    if (n.isRead) return;
    setState(() => _items = [for (final x in _items) x.id == n.id ? x.asRead() : x]);
    _center.set(_center.unread - 1);
    final r = await _service.markRead([n.id]);
    if (!mounted) return;
    if (!r.ok) {
      showAppSnack(context, r.message, error: true);
      _load(silent: true);
    } else if (_filter.unreadOnly) {
      setState(() => _items = _items.where((x) => x.id != n.id).toList());
    }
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
    final ids = [
      for (final n in _items)
        if (_selected.contains(n.id) && !n.isRead) n.id
    ];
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
    final unread = _items.where((n) => _selected.contains(n.id) && !n.isRead).length;
    final ok = await showConfirmDialog(
      context,
      title: ids.length == 1 ? tr('Delete this notification?') : '${tr('Delete')} ${ids.length} ${tr('notifications?')}',
      message: unread > 0 ? '$unread ${tr('of them are unread.')} ${tr("You can't undo this.")}' : tr("You can't undo this."),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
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
        title: widget.isTab ? 'Inbox' : 'Notifications',
        subtitle: widget.isTab ? null : 'Updates from across the app',
        isTab: widget.isTab,
        bottom: widget.headerBottom,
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
                    // Right: delete (with Undo). Left: mark as read, only while unread.
                    direction: _selecting ? DismissDirection.none : (n.isRead ? DismissDirection.startToEnd : DismissDirection.horizontal),
                    confirmDismiss: (dir) async {
                      if (dir == DismissDirection.endToStart) {
                        _swipeRead(n);
                        return false;
                      }
                      return true;
                    },
                    onDismissed: (_) => _swipeDelete(n),
                    background: _SwipeBg(
                      left: true,
                      color: context.pal.danger,
                      icon: Icons.delete_outline_rounded,
                      label: tr('Delete'),
                    ),
                    secondaryBackground: _SwipeBg(
                      left: false,
                      color: context.pal.primary,
                      icon: Icons.mark_email_read_outlined,
                      label: tr('Mark read'),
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

/// What shows behind a notification while it is swiped.
class _SwipeBg extends StatelessWidget {
  const _SwipeBg({required this.left, required this.color, required this.icon, required this.label});
  final bool left;
  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final children = [
      Icon(icon, color: color),
      const SizedBox(width: 8),
      Text(label, style: context.tt.labelLarge!.copyWith(color: color, fontWeight: FontWeight.w700)),
    ];
    return Container(
      alignment: left ? Alignment.centerLeft : Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: left ? children : children.reversed.toList(),
      ),
    );
  }
}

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
    case 'PUNCH_IN_REMINDER':
    case 'PUNCH_OUT_REMINDER':
      return (Icons.alarm_rounded, p.warning);
    case 'SURVEY_PUBLISHED':
      return (Icons.how_to_vote_rounded, p.violet);
    case 'RECOGNITION_RECEIVED':
      return (Icons.emoji_events_rounded, p.warning);
    case 'PERFORMANCE_CYCLE_STARTED':
    case 'SELF_REVIEW_SUBMITTED':
    case 'MANAGER_REVIEW_SUBMITTED':
    case 'REVIEW_SENT_BACK':
      return (Icons.track_changes_rounded, p.primary);
    case 'REVIEW_FINALIZED':
      return (Icons.workspace_premium_rounded, p.success);
    case 'TASK_RATED':
      return (Icons.star_rounded, p.warning);
    case 'DOCUMENT_ACK_REQUIRED':
      return (Icons.assignment_late_rounded, p.warning);
    case 'DOCUMENT_EXPIRING':
      return (Icons.event_busy_rounded, p.danger);
    case 'CERTIFICATE_ISSUED':
      return (Icons.workspace_premium_rounded, p.info);
    case 'PROFILE_CHANGE_APPROVED':
      return (Icons.how_to_reg_rounded, p.success);
    case 'PROFILE_CHANGE_REJECTED':
      return (Icons.person_off_rounded, p.danger);
    case 'PROFILE_CHANGE_REQUESTED':
      return (Icons.edit_note_rounded, p.accent);
    case 'JOB_CHANGE':
    case 'PROBATION_CONFIRMED':
      return (Icons.trending_up_rounded, p.violet);
    case 'PROBATION_EXTENDED':
    case 'EMPLOYMENT_ENDING':
      return (Icons.hourglass_bottom_rounded, p.warning);
    case 'REFERRAL_REWARD_DUE':
    case 'REFERRAL_REWARD_APPROVED':
      return (Icons.handshake_rounded, p.success);
    case 'REFERRAL_REWARD_REJECTED':
      return (Icons.handshake_outlined, p.danger);
    case 'SCORECARD_SUBMITTED':
    case 'INTERVIEW_SCHEDULED':
      return (Icons.record_voice_over_rounded, p.info);
    case 'ORGANIZATION_REACTIVATED':
      return (Icons.verified_rounded, p.success);
    case 'ORGANIZATION_STATUS_CHANGED':
      return (Icons.domain_disabled_rounded, p.danger);
    case 'TEMP_PASSWORD_REMINDER':
      return (Icons.key_rounded, p.warning);
    case 'EMPLOYEE_CODE_CHANGED':
      return (Icons.badge_rounded, p.info);
    case 'EMPLOYEE_PHOTO_RESET':
    case 'EMPLOYEE_PHOTO_SET':
      return (Icons.face_rounded, p.accent);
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

// =============================================================================
// Bell popup and full-message sheet
// =============================================================================

/// Switches to the Inbox tab on its Notifications segment.
void openInbox() {
  ShellController.instance.inboxSegment.value = 0;
  ShellController.instance.goTo(NavTab.inbox);
}

/// The quick popup under the bell: the 5 newest notifications, "Mark all
/// read" and "See Inbox". Tapping one opens the same screen the Inbox does.
Future<void> showNotificationPopup(BuildContext context) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    barrierColor: Colors.black.withValues(alpha: 0.28),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, __) => const _BellPopup(),
    // Fade and drop in a few pixels; the card keeps its width, and its
    // height grows smoothly once the list arrives (AnimatedSize below).
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, -0.02), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _BellPopup extends StatefulWidget {
  const _BellPopup();

  @override
  State<_BellPopup> createState() => _BellPopupState();
}

class _BellPopupState extends State<_BellPopup> {
  final _service = NotificationService.instance;
  List<AppNotification>? _items;
  String? _error;
  bool _marking = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _service.list(limit: 5);
    if (!mounted) return;
    setState(() {
      if (r.ok && r.data != null) {
        _items = r.data!.notifications.take(5).toList();
        _error = null;
        NotificationCenter.instance.set(r.data!.unreadCount);
      } else {
        _error = r.message;
      }
    });
  }

  Future<void> _markAll() async {
    setState(() => _marking = true);
    final r = await _service.markAllRead();
    if (!mounted) return;
    setState(() {
      _marking = false;
      if (r.ok) {
        _items = [for (final x in _items ?? const <AppNotification>[]) x.isRead ? x : x.asRead()];
        NotificationCenter.instance.set(0);
      }
    });
    if (!r.ok) showAppSnack(context, r.message, error: true);
  }

  Future<void> _open(AppNotification n) async {
    final nav = Navigator.of(context);
    nav.pop();
    if (!n.isRead) {
      final center = NotificationCenter.instance;
      center.set(center.unread - 1);
      _service.markRead([n.id]).then((r) {
        if (!r.ok) center.refresh();
      });
    }
    if (n.hasTarget) {
      await openNotificationTarget(type: n.referenceType, id: n.referenceId, event: n.eventCode);
      return;
    }
    if (nav.mounted) await showNotificationMessage(nav.context, n.asRead());
  }

  void _seeInbox() {
    Navigator.of(context).pop();
    openInbox();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final mq = MediaQuery.of(context);
    final items = _items;
    final unread = items?.where((n) => !n.isRead).length ?? 0;
    return Stack(
      children: [
        Positioned(
          top: mq.padding.top + 62,
          right: 10,
          left: 10,
          child: Align(
            alignment: Alignment.topRight,
            child: Material(
              color: Colors.transparent,
              child: Container(
                key: const ValueKey('bell-popup'),
                // Fixed width from the first frame, so it never starts wide and shrinks.
                width: (mq.size.width - 20).clamp(0.0, 380.0),
                constraints: BoxConstraints(maxHeight: mq.size.height - mq.padding.top - 90),
                decoration: BoxDecoration(
                  color: p.sheet,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: p.hairline),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 30, offset: const Offset(0, 14))],
                ),
                clipBehavior: Clip.antiAlias,
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: FitText(
                                unread > 0 ? '${tr('Notifications')} · $unread ${tr('new')}' : tr('Notifications'),
                                style: context.tt.titleSmall!.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (unread > 0)
                              TextButton(
                                onPressed: _marking ? null : _markAll,
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  textStyle: context.tt.labelMedium!.copyWith(fontWeight: FontWeight.w700),
                                ),
                                child: Text(tr('Mark all read')),
                              ),
                          ],
                        ),
                      ),
                      Flexible(
                        child: items == null && _error == null
                            ? const Padding(
                                padding: EdgeInsets.all(28),
                                child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4))),
                              )
                            : _error != null
                                ? Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                                    child: Text(_error!, textAlign: TextAlign.center, style: context.tt.bodySmall),
                                  )
                                : items!.isEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
                                        child: Column(
                                          children: [
                                            Icon(Icons.notifications_none_rounded, size: 34, color: p.textMuted),
                                            const SizedBox(height: 6),
                                            Text(tr('You are all caught up.'), style: context.tt.bodySmall),
                                          ],
                                        ),
                                      )
                                    : ListView(
                                        shrinkWrap: true,
                                        padding: EdgeInsets.zero,
                                        children: [for (final n in items) _PopupRow(n: n, onTap: () => _open(n))],
                                      ),
                      ),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          key: const ValueKey('see-inbox'),
                          onTap: _seeInbox,
                          child: Container(
                            decoration: BoxDecoration(border: Border(top: BorderSide(color: p.hairline))),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(tr('See Inbox'),
                                    style: context.tt.labelLarge!.copyWith(color: p.primary, fontWeight: FontWeight.w800)),
                                const SizedBox(width: 4),
                                Icon(Icons.arrow_forward_rounded, size: 17, color: p.primary),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PopupRow extends StatelessWidget {
  const _PopupRow({required this.n, required this.onTap});
  final AppNotification n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (icon, color) = _styleOf(n, p);
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.hairline)),
          gradient: n.isRead
              ? null
              : LinearGradient(colors: [p.primary.withValues(alpha: 0.08), p.primary.withValues(alpha: 0)], stops: const [0, 0.8]),
        ),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(11)),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.bodyMedium!.copyWith(fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w800),
                  ),
                  if (n.body.isNotEmpty) Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(_ago(n.createdAt), style: context.tt.labelSmall!.copyWith(color: p.textMuted)),
                if (!n.isRead) ...[
                  const SizedBox(height: 6),
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle)),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Full message of a notification that has no screen of its own. Returns
/// true when the person deleted it.
Future<bool> showNotificationMessage(BuildContext context, AppNotification n) async {
  final deleted = await showAppSheet<bool>(
    context,
    title: n.title,
    subtitle: _ago(n.createdAt),
    builder: (ctx) {
      final p = ctx.pal;
      final (icon, color) = _styleOf(n, p);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(13)),
                child: Icon(icon, size: 21, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(child: SelectableText(n.body.isEmpty ? n.title : n.body, style: ctx.tt.bodyMedium!.copyWith(height: 1.5))),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SoftButton(
                  label: tr('Delete'),
                  danger: true,
                  onPressed: () async {
                    final r = await NotificationService.instance.delete([n.id]);
                    if (!ctx.mounted) return;
                    if (r.ok) {
                      Navigator.of(ctx).pop(true);
                    } else {
                      showAppSnack(ctx, r.message, error: true);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: GradientButton(label: tr('Done'), height: 46, onPressed: () => Navigator.of(ctx).pop(false))),
            ],
          ),
        ],
      );
    },
  );
  return deleted ?? false;
}
