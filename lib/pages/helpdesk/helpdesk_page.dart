import 'package:flutter/material.dart';

import '../../widgets/attachments.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/filter_sheet.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/helpdesk_model.dart';
import '../../services/helpdesk_service.dart';

final _kPriorities = [
  PickerOption(value: 'LOW', label: tr('Low')),
  PickerOption(value: 'MEDIUM', label: tr('Medium')),
  PickerOption(value: 'HIGH', label: tr('High')),
  PickerOption(value: 'URGENT', label: tr('Urgent')),
];

String _moveLabel(String status) {
  switch (status) {
    case 'CLOSED':
      return 'Close ticket';
    case 'OPEN':
      return 'Reopen';
    case 'IN_PROGRESS':
      return 'Start work';
    case 'ON_HOLD':
      return 'Put on hold';
    case 'RESOLVED':
      return 'Mark resolved';
    default:
      return Fmt.humanize(status);
  }
}

// =============================================================================
// List
// =============================================================================

class HelpdeskPage extends StatefulWidget {
  const HelpdeskPage({super.key});

  @override
  State<HelpdeskPage> createState() => _HelpdeskPageState();
}

class _HelpdeskPageState extends State<HelpdeskPage> {

  FilterValue _dates = const FilterValue();

  Future<void> _openFilters() async {
    final v = await showFilterSheet(context, groups: const [], initial: _dates);
    if (v != null && mounted) setState(() => _dates = v);
  }
  int _view = 0; // 0 raised by me, 1 assigned to me
  String _status = 'ALL';
  int _epoch = 0;

  Future<void> _new() async {
    final msg = await pushPage<String>(context, const TicketFormPage());
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      setState(() {
        _view = 0;
        _epoch++;
      });
    }
  }

  Future<void> _open(Ticket t) async {
    final changed = await pushPage<bool>(context, TicketDetailPage(ticketId: t.id));
    if (changed == true && mounted) setState(() => _epoch++);
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Helpdesk'),
      actions: [FilterAction(count: _dates.count, onTap: _openFilters)],
      floatingActionButton: GradientFab(label: tr('New ticket'), icon: Icons.add_rounded, onPressed: _new),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SegmentTabs(
              labels: const ['Raised by me', 'Assigned to me'],
              index: _view,
              onChanged: (i) => setState(() => _view = i),
            ),
          ),
          FilterChipsRow<String>(
            selected: _status,
            onSelected: (v) => setState(() => _status = v),
            options: [
              PickerOption(value: 'ALL', label: tr('All')),
              PickerOption(value: 'OPEN', label: tr('Open')),
              PickerOption(value: 'IN_PROGRESS', label: tr('In progress')),
              PickerOption(value: 'ON_HOLD', label: tr('On hold')),
              PickerOption(value: 'RESOLVED', label: tr('Resolved')),
              PickerOption(value: 'CLOSED', label: tr('Closed')),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ApiLoader<List<Ticket>>(
              reloadKey: '$_view|$_status|$_epoch',
              loader: () => HelpdeskService.instance.myTickets(
                view: _view == 0 ? 'raised' : 'assigned',
                status: _status == 'ALL' ? null : _status,
              ),
              builder: (context, list, refresh) {
                list = list.where((t) => _dates.matchesDate(t.createdAt)).toList();
                if (list.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      EmptyState(
                        icon: Icons.support_agent_rounded,
                        title: _view == 0 ? 'No tickets' : 'Nothing assigned to you',
                        message: _view == 0 && _status == 'ALL'
                            ? 'Need help? Tap "New ticket" to reach the support team.'
                            : 'No tickets match this view.',
                      ),
                    ],
                  );
                }
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  children: [
                    for (var i = 0; i < list.length; i++)
                      FadeSlideIn(
                        delay: Duration(milliseconds: 40 * (i > 8 ? 8 : i)),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _TicketCard(ticket: list[i], showRaiser: _view == 1, onTap: () => _open(list[i])),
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

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, required this.showRaiser, required this.onTap});
  final Ticket ticket;
  final bool showRaiser;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = ticket;
    final who = showRaiser ? t.raisedByName : t.assignedToName;
    return GlassCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(t.subject, style: context.tt.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 10),
              StatusChip(status: t.status, dense: true),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [if (t.code.isNotEmpty) t.code, if (t.categoryName.isNotEmpty) t.categoryName].join(' · '),
            style: context.tt.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusChip(status: t.priority, label: Fmt.humanize(t.priority), dense: true),
              if (who != null)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(showRaiser ? Icons.person_outline_rounded : Icons.support_agent_rounded, size: 14, color: p.textMuted),
                  const SizedBox(width: 4),
                  Text(showRaiser ? who : 'With $who', style: context.tt.bodySmall),
                ])
              else if (!showRaiser)
                Text(tr('Not assigned yet'), style: context.tt.bodySmall),
              Text(Fmt.date(t.createdAt), style: context.tt.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// New ticket
// =============================================================================

class TicketFormPage extends StatefulWidget {
  const TicketFormPage({super.key});

  @override
  State<TicketFormPage> createState() => _TicketFormPageState();
}

class _TicketFormPageState extends State<TicketFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _description = TextEditingController();
  late final Future<ApiResult<List<TicketCategory>>> _catF = HelpdeskService.instance.categories();

  int? _categoryId;
  String _priority = 'MEDIUM';
  String? _file;
  String? _categoryError;
  bool _busy = false;
  ApiResult<dynamic>? _result;

  @override
  void dispose() {
    _subject.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final paths = await chooseAttachments(context);
    if (paths.isEmpty || !mounted) return;
    setState(() => _file = paths.first); // the API takes one file
  }

  Future<void> _submit() async {
    setState(() => _categoryError = _categoryId == null ? 'Choose a category' : null);
    if (!(_formKey.currentState?.validate() ?? false) || _categoryId == null) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    final r = await HelpdeskService.instance.create(
      categoryId: _categoryId!,
      subject: _subject.text.trim(),
      description: _description.text.trim(),
      priority: _priority,
      attachmentPath: _file,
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
    return PageScaffold(
      title: tr('New ticket'),
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            FutureBuilder<ApiResult<List<TicketCategory>>>(
              future: _catF,
              builder: (context, snap) {
                final r = snap.data;
                if (r == null) return const SkeletonBox(height: 56, radius: AppRadius.md);
                if (!r.ok) return ApiBanner.result(r);
                final cats = r.data!;
                if (cats.isEmpty) {
                  return GlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Text(tr('No ticket categories are set up yet. Please contact your admin.'), style: context.tt.bodyMedium),
                  );
                }
                return PickerField<int>(
                  label: tr('Category'),
                  icon: Icons.category_rounded,
                  value: _categoryId,
                  errorText: _categoryError,
                  options: [for (final c in cats) PickerOption(value: c.id, label: c.name, subtitle: c.description)],
                  onChanged: (v) => setState(() {
                    _categoryId = v;
                    _categoryError = null;
                  }),
                );
              },
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _subject,
              label: tr('Subject'),
              icon: Icons.title_rounded,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a subject' : null,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _description,
              label: tr('Describe the problem'),
              icon: Icons.notes_rounded,
              minLines: 4,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Describe the problem' : null,
            ),
            const SizedBox(height: 14),
            PickerField<String>(
              label: tr('Priority'),
              icon: Icons.flag_rounded,
              value: _priority,
              options: _kPriorities,
              onChanged: (v) => setState(() => _priority = v),
            ),
            const SizedBox(height: 14),
            if (_file != null)
              PickedFilesWrap(paths: [_file!], onRemove: (_) => setState(() => _file = null))
            else
              SoftButton(label: tr('Attach a screenshot (optional)'), icon: Icons.attach_file_rounded, onPressed: _attach),
            if (_result != null) ...[
              const SizedBox(height: 14),
              ApiBanner.result(_result!),
            ],
            const SizedBox(height: 22),
            GradientButton(label: tr('Submit ticket'), icon: Icons.send_rounded, loading: _busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Detail
// =============================================================================

class TicketDetailPage extends StatefulWidget {
  const TicketDetailPage({super.key, required this.ticketId});
  final int ticketId;

  @override
  State<TicketDetailPage> createState() => _TicketDetailPageState();
}

class _TicketDetailPageState extends State<TicketDetailPage> {
  final _reply = TextEditingController();
  TicketDetail? _override; // latest detail returned by a write
  String? _file;
  bool _sending = false;
  String? _movingTo;
  bool _changed = false;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final paths = await chooseAttachments(context);
    if (paths.isEmpty || !mounted) return;
    setState(() => _file = paths.first);
  }

  Future<void> _send() async {
    final text = _reply.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final r = await HelpdeskService.instance.comment(ticketId: widget.ticketId, message: text, attachmentPath: _file);
    if (!mounted) return;
    setState(() => _sending = false);
    if (r.ok) {
      _reply.clear();
      setState(() {
        _file = null;
        _override = r.data;
        _changed = true;
      });
      showAppSnack(context, r.message);
    } else {
      showAppSnack(context, r.message, error: true);
    }
  }

  Future<void> _move(String status) async {
    final note = TextEditingController();
    final go = await showAppSheet<bool>(
      context,
      title: _moveLabel(status),
      subtitle: status == 'OPEN' ? 'Tell the team what is still wrong' : 'Add a note (optional)',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppTextField(controller: note, label: tr('Note'), icon: Icons.notes_rounded, minLines: 2, maxLines: 4),
          const SizedBox(height: 16),
          GradientButton(label: _moveLabel(status), onPressed: () => Navigator.of(ctx).pop(true)),
        ],
      ),
    );
    final text = note.text;
    note.dispose();
    if (go != true || !mounted) return;
    setState(() => _movingTo = status);
    final r = await HelpdeskService.instance.updateStatus(ticketId: widget.ticketId, status: status, note: text);
    if (!mounted) return;
    setState(() => _movingTo = null);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      setState(() {
        _override = r.data;
        _changed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: PageScaffold(
        title: tr('Ticket'),
        child: ApiLoader<TicketDetail>(
          loader: () => HelpdeskService.instance.detail(widget.ticketId),
          builder: (context, d, refresh) {
            final live = _override ?? d;
            return _body(context, live);
          },
        ),
      ),
    );
  }

  Widget _body(BuildContext context, TicketDetail d) {
    final p = context.pal;
    final t = d.ticket;
    final visible = d.comments;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        GlassCard(
          radius: AppRadius.xl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(t.subject, style: context.tt.titleLarge)),
                  const SizedBox(width: 10),
                  StatusChip(status: t.status),
                ],
              ),
              const SizedBox(height: 4),
              Text([t.code, t.categoryName].where((e) => e.isNotEmpty).join(' · '), style: context.tt.bodySmall),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 6, children: [
                StatusChip(status: t.priority, label: tr('{0} priority', [Fmt.humanize(t.priority)]), dense: true),
              ]),
              const SizedBox(height: 12),
              Text(t.description, style: context.tt.bodyMedium),
              if (t.attachmentUrl != null) ...[
                const SizedBox(height: 12),
                RemoteAttachment(title: tr('Attachment'), url: t.attachmentUrl, isImage: _looksImage(t.attachmentUrl!)),
              ],
              const SizedBox(height: 8),
              InfoRow(label: tr('Raised by'), value: t.raisedByName, icon: Icons.person_outline_rounded),
              InfoRow(label: tr('Assigned to'), value: t.assignedToName ?? 'Not assigned yet', icon: Icons.support_agent_rounded),
              InfoRow(label: tr('Raised on'), value: Fmt.dateTime(t.createdAt), icon: Icons.event_rounded),
              if (t.resolvedAt != null) InfoRow(label: tr('Resolved'), value: Fmt.dateTime(t.resolvedAt), icon: Icons.task_alt_rounded),
              if (t.closedAt != null) InfoRow(label: tr('Closed'), value: Fmt.dateTime(t.closedAt), icon: Icons.lock_outline_rounded),
            ],
          ),
        ),
        if (d.statusMoves.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final m in d.statusMoves)
                SoftButton(
                  label: _moveLabel(m),
                  expanded: false,
                  danger: m == 'CLOSED',
                  icon: m == 'CLOSED' ? Icons.close_rounded : (m == 'OPEN' ? Icons.replay_rounded : Icons.check_rounded),
                  onPressed: _movingTo == null ? () => _move(m) : null,
                ),
            ],
          ),
        ],
        SectionHeader(title: tr('Conversation')),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(tr('No replies yet.'), style: context.tt.bodyMedium),
          )
        else
          for (final c in visible) _CommentTile(comment: c),
        if (d.canComment) ...[
          const SizedBox(height: 14),
          AppTextField(
            controller: _reply,
            label: tr('Write a reply'),
            icon: Icons.chat_bubble_outline_rounded,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 10),
          if (_file != null) ...[
            PickedFilesWrap(paths: [_file!], onRemove: (_) => setState(() => _file = null)),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              AppIconButton(icon: Icons.attach_file_rounded, onTap: _sending ? null : _attach, tooltip: tr('Attach a file')),
              const SizedBox(width: 12),
              Expanded(child: GradientButton(label: tr('Send reply'), icon: Icons.send_rounded, loading: _sending, onPressed: _send)),
            ],
          ),
        ] else if (t.isClosed)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(tr('This ticket is closed.'), textAlign: TextAlign.center, style: context.tt.bodySmall!.copyWith(color: p.textMuted)),
          ),
      ],
    );
  }

  static bool _looksImage(String url) {
    final n = url.toLowerCase().split('?').first;
    return const ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.heic'].any(n.endsWith);
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment});
  final TicketComment comment;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = comment;
    if (c.isSystem) {
      // History entries: status, assignment and priority changes.
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(Icons.history_rounded, size: 16, color: p.textMuted),
            const SizedBox(width: 8),
            Expanded(child: Text(c.message, style: context.tt.bodySmall)),
            const SizedBox(width: 8),
            Text(Fmt.dateTime(c.createdAt), style: context.tt.labelSmall),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(c.authorName ?? 'Support', style: context.tt.titleSmall)),
                Text(Fmt.dateTime(c.createdAt), style: context.tt.labelSmall),
              ],
            ),
            const SizedBox(height: 6),
            Text(c.message, style: context.tt.bodyMedium),
            if (c.attachmentUrl != null) ...[
              const SizedBox(height: 10),
              RemoteAttachment(title: tr('Attachment'), url: c.attachmentUrl, isImage: c.attachmentIsImage),
            ],
          ],
        ),
      ),
    );
  }
}
