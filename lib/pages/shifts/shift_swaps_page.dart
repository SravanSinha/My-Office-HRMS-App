import 'package:my_office_hrms/widgets/fit_text.dart';
import 'package:flutter/material.dart';

import '../../widgets/approval_stepper.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/approver_line.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/shift_swap_model.dart';
import '../../services/shift_swap_service.dart';

/// Status chip colour for a swap.
StatusKind swapKind(String status) {
  switch (status) {
    case 'APPROVED':
      return StatusKind.success;
    case 'PENDING_APPROVAL':
      return StatusKind.warning;
    case 'PENDING_PEER':
      return StatusKind.info;
    case 'REJECTED':
      return StatusKind.danger;
    default:
      return StatusKind.neutral; // CANCELLED, EXPIRED
  }
}

// =============================================================================
// List: Received / Sent
// =============================================================================

class ShiftSwapsPage extends StatefulWidget {
  const ShiftSwapsPage({super.key});

  @override
  State<ShiftSwapsPage> createState() => _ShiftSwapsPageState();
}

class _ShiftSwapsPageState extends State<ShiftSwapsPage> {
  int _tab = 0; // 0 = received, 1 = sent
  String _filter = 'ALL';
  int _epoch = 0;
  int? _busyId;

  static final _filters = [
    PickerOption(value: 'ALL', label: tr('All')),
    PickerOption(value: 'OPEN', label: tr('Waiting')),
    PickerOption(value: 'APPROVED', label: tr('Approved')),
    PickerOption(value: 'CLOSED', label: tr('Closed')),
  ];

  bool _matches(ShiftSwap s) {
    switch (_filter) {
      case 'OPEN':
        return s.status == 'PENDING_PEER' || s.status == 'PENDING_APPROVAL';
      case 'APPROVED':
        return s.status == 'APPROVED';
      case 'CLOSED':
        return s.status == 'REJECTED' || s.status == 'CANCELLED' || s.status == 'EXPIRED';
      default:
        return true;
    }
  }

  Future<void> _newSwap() async {
    final msg = await pushPage<String>(context, const NewShiftSwapPage());
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  Future<void> _respond(ShiftSwap s, bool accept) async {
    final note = await _askNote(
      context,
      title: accept ? 'Accept this swap?' : 'Decline this swap?',
      subtitle: accept
          ? 'You will work ${s.myShift.name} (${s.myShift.timeRange}) on ${Fmt.date(s.swapDate)}.'
          : '${s.requester.name} will keep their own shift.',
      label: tr('Note (optional)'),
      confirm: accept ? 'Accept' : 'Decline',
      destructive: !accept,
    );
    if (note == null || !mounted) return;
    setState(() => _busyId = s.id);
    final r = await ShiftSwapService.instance.respond(swapId: s.id, accept: accept, note: note);
    if (!mounted) return;
    setState(() => _busyId = null);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  Future<void> _cancel(ShiftSwap s) async {
    final note = await _askNote(
      context,
      title: tr('Cancel this swap?'),
      subtitle: tr('The swap on {0} with {1} will be called off.', [Fmt.date(s.swapDate), s.other.name]),
      label: tr('Reason (optional)'),
      confirm: 'Cancel swap',
      destructive: true,
    );
    if (note == null || !mounted) return;
    setState(() => _busyId = s.id);
    final r = await ShiftSwapService.instance.cancel(swapId: s.id, reason: note);
    if (!mounted) return;
    setState(() => _busyId = null);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Shift swaps'),
      floatingActionButton: GradientFab(label: tr('New swap'), icon: Icons.swap_horiz_rounded, onPressed: _newSwap),
      child: ApiLoader<List<ShiftSwap>>(
        reloadKey: _epoch,
        loader: () => ShiftSwapService.instance.mine(),
        builder: (context, all, refresh) {
          final received = all.where((s) => s.isReceived).toList();
          final sent = all.where((s) => !s.isReceived).toList();
          final waiting = received.where((s) => s.canRespond).length;
          final shown = (_tab == 0 ? received : sent).where(_matches).toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            children: [
              SegmentTabs(
                labels: [
                  waiting > 0 ? 'Received ($waiting)' : 'Received',
                  'Sent',
                ],
                index: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 12),
              FilterChipsRow<String>(options: _filters, selected: _filter, onSelected: (v) => setState(() => _filter = v)),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                SizedBox(
                  height: 320,
                  child: EmptyState(
                    icon: Icons.swap_horiz_rounded,
                    title: _tab == 0 ? 'No swap requests received' : 'No swap requests sent',
                    message: _tab == 0
                        ? 'When a colleague asks to swap shifts with you, it appears here.'
                        : 'Tap "New swap" to ask a colleague to exchange shifts for a day.',
                  ),
                )
              else
                for (var i = 0; i < shown.length; i++)
                  FadeSlideIn(
                    delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _SwapCard(
                        swap: shown[i],
                        busy: _busyId == shown[i].id,
                        onAccept: () => _respond(shown[i], true),
                        onDecline: () => _respond(shown[i], false),
                        onCancel: () => _cancel(shown[i]),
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

/// Bottom sheet with one optional text field. Returns the text, or null when
/// the user backs out.
Future<String?> _askNote(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String label,
  required String confirm,
  bool destructive = false,
}) {
  return showAppSheet<String>(
    context,
    title: title,
    subtitle: subtitle,
    builder: (_) => _NoteSheet(label: label, confirm: confirm, destructive: destructive),
  );
}

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.label, required this.confirm, required this.destructive});
  final String label;
  final String confirm;
  final bool destructive;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          controller: _ctrl,
          label: widget.label,
          icon: Icons.notes_rounded,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: SoftButton(label: tr('Back'), onPressed: () => Navigator.of(context).pop())),
            const SizedBox(width: 12),
            Expanded(
              child: widget.destructive
                  ? SoftButton(label: widget.confirm, danger: true, onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()))
                  : GradientButton(label: widget.confirm, height: 48, onPressed: () => Navigator.of(context).pop(_ctrl.text.trim())),
            ),
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// One swap
// =============================================================================

class _SwapCard extends StatelessWidget {
  const _SwapCard({
    required this.swap,
    required this.busy,
    required this.onAccept,
    required this.onDecline,
    required this.onCancel,
  });

  final ShiftSwap swap;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = swap;
    final date = s.swapDate;
    final notes = <(String, String)>[
      if (s.reason.isNotEmpty) ('Reason', s.reason),
      if (s.peerNote.isNotEmpty) ('${s.isReceived ? 'Your' : 'Their'} note', s.peerNote),
      if (s.reviewNote.isNotEmpty) ('Approver note', s.reviewNote),
      if (s.cancelReason.isNotEmpty) ('Cancelled${s.cancelledByName == null ? '' : ' by ${s.cancelledByName}'}', s.cancelReason),
    ];
    final rejectedBy = s.status == 'REJECTED'
        ? (s.rejectedByRole == 'PEER' ? 'Declined by ${s.isReceived ? 'you' : s.peer.name}' : 'Rejected by approver')
        : null;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---- header
          Row(
            children: [
              Container(
                width: 50,
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                child: Column(
                  children: [
                    Text('${date?.day ?? ''}', style: context.tt.titleMedium),
                    Text(date == null ? '' : Fmt.monthShort(date.month), style: context.tt.labelSmall),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.isReceived ? '${s.requester.name} asked you' : 'You asked ${s.peer.name}',
                      style: context.tt.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      [if (date != null) Fmt.weekdayShort(date), if (s.other.place.isNotEmpty) s.other.place].join(' · '),
                      style: context.tt.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(status: s.status, label: s.statusDisplay, kind: swapKind(s.status), dense: true),
            ],
          ),
          const SizedBox(height: 14),
          // ---- the exchange
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: _ShiftBox(caption: tr('You give'), shift: s.myShift, color: p.orange)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.swap_horiz_rounded, color: p.textMuted),
              ),
              Expanded(child: _ShiftBox(caption: tr('You work'), shift: s.theirShift, color: p.success)),
            ],
          ),
          if (s.status == 'PENDING_PEER' || s.status == 'PENDING_APPROVAL' || s.status == 'APPROVED') ...[
            const SizedBox(height: 14),
            _Progress(status: s.status),
          ],
          if (rejectedBy != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.block_rounded, size: 16, color: p.danger),
                const SizedBox(width: 6),
                Text(rejectedBy, style: context.tt.labelMedium?.copyWith(color: p.danger)),
              ],
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: p.glassFill, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < notes.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    Text(notes[i].$1, style: context.tt.labelSmall),
                    Text(notes[i].$2, style: context.tt.bodyMedium),
                  ],
                ],
              ),
            ),
          ],
          ApprovalStepper(record: s.raw, padding: const EdgeInsets.only(top: 12)),
          // ---- actions
          if (s.canRespond) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: SoftButton(label: tr('Decline'), icon: Icons.close_rounded, danger: true, height: 46, onPressed: busy ? null : onDecline)),
                const SizedBox(width: 12),
                Expanded(child: GradientButton(label: tr('Accept'), icon: Icons.check_rounded, height: 46, loading: busy, onPressed: busy ? null : onAccept)),
              ],
            ),
          ] else if (s.canCancel) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: busy ? null : onCancel,
                style: TextButton.styleFrom(foregroundColor: p.danger),
                icon: busy
                    ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: p.danger))
                    : const Icon(Icons.undo_rounded, size: 18),
                label: Text(tr('Cancel request')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ShiftBox extends StatelessWidget {
  const _ShiftBox({required this.caption, required this.shift, required this.color});
  final String caption;
  final SwapShift shift;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(caption, style: context.tt.labelSmall),
          const SizedBox(height: 4),
          Text(shift.name, style: context.tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          FitText(shift.timeRange, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (shift.crossesMidnight)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(tr('Ends next day'), style: context.tt.labelSmall?.copyWith(color: color)),
            ),
        ],
      ),
    );
  }
}

/// Colleague -> Approval -> Done.
class _Progress extends StatelessWidget {
  const _Progress({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final step = status == 'PENDING_PEER' ? 0 : (status == 'PENDING_APPROVAL' ? 1 : 2);
    const labels = ['Colleague', 'Approval', 'Confirmed'];
    Widget dot(int i) {
      final done = i < step || (i == 2 && step == 2);
      final active = i == step && !done;
      final c = done ? p.success : (active ? p.warning : p.glassBorder);
      return Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(color: done || active ? c.withValues(alpha: 0.2) : Colors.transparent, shape: BoxShape.circle, border: Border.all(color: c, width: 2)),
        child: done ? Icon(Icons.check_rounded, size: 14, color: p.success) : null,
      );
    }

    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          Column(
            children: [
              dot(i),
              const SizedBox(height: 4),
              Text(labels[i], style: context.tt.labelSmall?.copyWith(color: i <= step ? p.textPrimary : p.textMuted)),
            ],
          ),
          if (i < 2)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Container(height: 2, color: i < step ? p.success : p.glassBorder),
              ),
            ),
        ],
      ],
    );
  }
}

// =============================================================================
// New swap
// =============================================================================

class NewShiftSwapPage extends StatefulWidget {
  const NewShiftSwapPage({super.key});

  @override
  State<NewShiftSwapPage> createState() => _NewShiftSwapPageState();
}

class _NewShiftSwapPageState extends State<NewShiftSwapPage> {
  final _search = TextEditingController();
  final _reason = TextEditingController();

  DateTime? _date;
  ApiResult<SwapPeersResult>? _peers;
  bool _loading = false;
  SwapPeer? _picked;
  bool _busy = false;
  ApiResult<dynamic>? _result;
  int _gen = 0;

  @override
  void dispose() {
    _search.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadPeers() async {
    final d = _date;
    if (d == null) return;
    final gen = ++_gen;
    setState(() {
      _loading = true;
      _picked = null;
      _result = null;
    });
    final r = await ShiftSwapService.instance.peers(swapDate: Fmt.ymd(d), search: _search.text);
    if (!mounted || gen != _gen) return;
    setState(() {
      _peers = r;
      _loading = false;
    });
  }

  Future<void> _send() async {
    final d = _date, peer = _picked;
    if (d == null || peer == null) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    final r = await ShiftSwapService.instance.create(peerId: peer.id, swapDate: Fmt.ymd(d), reason: _reason.text);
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
    final today = DateTime.now();
    final first = DateTime(today.year, today.month, today.day);
    final peers = _peers;
    final data = peers?.data;
    return PageScaffold(
      title: tr('New swap'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _StepTitle(number: 1, title: tr('Choose the day')),
          DateField(
            label: tr('Swap date'),
            value: _date,
            firstDate: first,
            lastDate: first.add(const Duration(days: 90)),
            initialPickerDate: first.add(const Duration(days: 1)),
            onChanged: (d) {
              setState(() => _date = d);
              _loadPeers();
            },
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(tr('Up to 90 days ahead, and before either shift starts.'), style: context.tt.bodySmall),
          ),
          if (_date != null) ...[
            const SizedBox(height: 22),
            _StepTitle(number: 2, title: tr('Choose a colleague')),
            if (_loading)
              const SkeletonBox(height: 140, radius: AppRadius.lg)
            else if (peers != null && !peers.ok)
              ApiBanner.result(peers)
            else if (data != null) ...[
              if (data.myShift != null)
                GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(Icons.schedule_rounded, color: p.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tr('Your shift on {0}', [Fmt.dayMonth(_date)]), style: context.tt.bodySmall),
                            Text('${data.myShift!.name}  ·  ${data.myShift!.timeRange}', style: context.tt.titleSmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _search,
                label: tr('Search by name'),
                icon: Icons.search_rounded,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _loadPeers(),
                suffix: IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: _loadPeers),
              ),
              const SizedBox(height: 12),
              if (data.peers.isEmpty)
                GlassCard(
                  child: Text(
                    'No colleague is available to swap with on this day. They need to be on a different shift, '
                    'working that day, with no leave or attendance recorded.',
                    style: context.tt.bodyMedium,
                  ),
                )
              else
                for (final peer in data.peers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _PeerTile(
                      peer: peer,
                      selected: _picked?.id == peer.id,
                      onTap: () => setState(() => _picked = peer),
                    ),
                  ),
            ],
          ],
          if (_picked != null && _date != null && data?.myShift != null) ...[
            const SizedBox(height: 18),
            _StepTitle(number: 3, title: tr('Confirm')),
            GlassCard(
              gradient: LinearGradient(colors: [p.primary.withValues(alpha: 0.18), p.accent.withValues(alpha: 0.08)]),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${Fmt.weekdayShort(_date!)}, ${Fmt.date(_date)}', style: context.tt.labelMedium),
                  const SizedBox(height: 8),
                  _summaryLine(context, 'You', _picked!.shift?.name ?? '—', _picked!.shift?.timeRange ?? '', p.success),
                  const SizedBox(height: 8),
                  _summaryLine(context, _picked!.name, data!.myShift!.name, data.myShift!.timeRange, p.orange),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _reason,
              label: tr('Reason (optional)'),
              icon: Icons.notes_rounded,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
            ),
            if (_result != null) ...[
              const SizedBox(height: 14),
              ApiBanner.result(_result!),
            ],
            const ApproverLine(module: 'SHIFT_SWAP'),
            const SizedBox(height: 20),
            GradientButton(label: tr('Send request'), icon: Icons.send_rounded, loading: _busy, onPressed: _send),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                tr('{0} must accept first. Your company may also need an approval.', [_picked!.name]),
                textAlign: TextAlign.center,
                style: context.tt.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryLine(BuildContext context, String who, String shift, String time, Color color) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: who, style: context.tt.titleSmall),
              TextSpan(text: tr(' will work '), style: context.tt.bodyMedium),
              TextSpan(text: shift, style: context.tt.titleSmall),
              if (time.isNotEmpty) TextSpan(text: '  ($time)', style: context.tt.bodySmall),
            ]),
          ),
        ),
      ],
    );
  }
}

class _StepTitle extends StatelessWidget {
  const _StepTitle({required this.number, required this.title});
  final int number;
  final String title;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(gradient: p.brand, shape: BoxShape.circle),
            child: Text('$number', style: context.tt.labelMedium?.copyWith(color: p.onPrimary)),
          ),
          const SizedBox(width: 10),
          Text(title, style: context.tt.titleMedium),
        ],
      ),
    );
  }
}

class _PeerTile extends StatelessWidget {
  const _PeerTile({required this.peer, required this.selected, required this.onTap});
  final SwapPeer peer;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final shift = peer.shift;
    return GlassCard(
      onTap: onTap,
      borderColor: selected ? p.primary : null,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          AppAvatar(name: peer.name, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(peer.name, style: context.tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                Text(
                  [peer.code, peer.designation, peer.department].where((e) => e.isNotEmpty).join(' · '),
                  style: context.tt.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (shift != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Icon(Icons.schedule_rounded, size: 14, color: p.accent),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text('${shift.name}  ·  ${shift.timeRange}', style: context.tt.labelMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, color: selected ? p.primary : p.textMuted),
        ],
      ),
    );
  }
}
