import 'package:flutter/material.dart';

import '../../widgets/attachments.dart';
import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../models/communication_model.dart';
import '../../services/communication_service.dart';

/// Badge for an announcement priority (NORMAL grey, HIGH orange, URGENT red).
class PriorityChip extends StatelessWidget {
  const PriorityChip({super.key, required this.priority, this.dense = false});
  final String priority;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final (label, kind) = switch (priority.toUpperCase()) {
      'URGENT' => ('Urgent', StatusKind.danger),
      'HIGH' => ('High', StatusKind.orange),
      _ => ('Normal', StatusKind.neutral),
    };
    return StatusChip(status: priority, label: label, kind: kind, dense: dense);
  }
}

/// Full announcement with description and attachments.
Future<void> showAnnouncementSheet(BuildContext context, Announcement a) {
  return showAppSheet<void>(
    context,
    title: a.title,
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            PriorityChip(priority: a.priority),
            if (a.isPinned) const StatusChip(status: 'PINNED', label: 'Pinned', kind: StatusKind.accent),
          ],
        ),
        const SizedBox(height: 14),
        Text(a.description, style: ctx.tt.bodyLarge),
        if (a.attachments.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Attachments', style: ctx.tt.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in a.attachments) RemoteAttachment(title: f.title, url: f.url, isImage: f.isImage),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Text(
          [
            if (a.createdByName.isNotEmpty) 'Posted by ${a.createdByName}',
            if (a.createdAt != null) Fmt.dateTime(a.createdAt!.toLocal()),
          ].join(' · '),
          style: ctx.tt.bodySmall,
        ),
        if (a.expiresAt != null) Text('Expires ${Fmt.dateTime(a.expiresAt!.toLocal())}', style: ctx.tt.bodySmall),
      ],
    ),
  );
}

class AnnouncementsPage extends StatefulWidget {
  const AnnouncementsPage({super.key, this.focusId, this.isTab = false, this.headerBottom});

  /// Shown inside the Inbox tab.
  final bool isTab;
  final Widget? headerBottom;

  /// When set (deep link from a notification), that announcement opens once loaded.
  final int? focusId;

  @override
  State<AnnouncementsPage> createState() => _AnnouncementsPageState();
}

class _AnnouncementsPageState extends State<AnnouncementsPage> {
  String _filter = 'ALL';
  bool _focusHandled = false;

  void _maybeFocus(List<Announcement> list) {
    final id = widget.focusId;
    if (_focusHandled || id == null) return;
    _focusHandled = true;
    for (final a in list) {
      if (a.id == id) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) showAnnouncementSheet(context, a);
        });
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: widget.isTab ? 'Inbox' : 'Announcements',
      subtitle: widget.isTab ? null : 'News from your organization',
      isTab: widget.isTab,
      bottom: widget.headerBottom,
      child: Column(
        children: [
          FilterChipsRow<String>(
            selected: _filter,
            onSelected: (v) => setState(() => _filter = v),
            options: const [
              PickerOption(value: 'ALL', label: 'All'),
              PickerOption(value: 'URGENT', label: 'Urgent'),
              PickerOption(value: 'HIGH', label: 'High'),
              PickerOption(value: 'NORMAL', label: 'Normal'),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ApiLoader<List<Announcement>>(
              reloadKey: _filter,
              loader: () => CommunicationService.instance.announcements(priority: _filter == 'ALL' ? null : _filter),
              builder: (context, list, refresh) {
                _maybeFocus(list);
                // Pinned first, then as the server ordered them.
                final sorted = [...list]..sort((a, b) => (b.isPinned ? 1 : 0) - (a.isPinned ? 1 : 0));
                if (sorted.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      EmptyState(
                        icon: Icons.campaign_rounded,
                        title: 'No announcements',
                        message: _filter == 'ALL' ? 'You are all caught up.' : 'Nothing with this priority right now.',
                      ),
                    ],
                  );
                }
                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: sorted.length,
                  itemBuilder: (context, i) => FadeSlideIn(
                    delay: Duration(milliseconds: 40 * (i > 8 ? 8 : i)),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _AnnouncementCard(a: sorted[i]),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({required this.a});
  final Announcement a;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final accent = switch (a.priority) {
      'URGENT' => p.danger,
      'HIGH' => p.orange,
      _ => null,
    };
    return GlassCard(
      onTap: () => showAnnouncementSheet(context, a),
      borderColor: accent?.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PriorityChip(priority: a.priority, dense: true),
              if (a.isPinned) ...[
                const SizedBox(width: 8),
                Icon(Icons.push_pin_rounded, size: 16, color: p.accent),
              ],
              const Spacer(),
              if (a.createdAt != null) Text(Fmt.date(a.createdAt!.toLocal()), style: context.tt.bodySmall),
            ],
          ),
          const SizedBox(height: 10),
          Text(a.title, style: context.tt.titleMedium),
          const SizedBox(height: 4),
          Text(a.description, style: context.tt.bodyMedium, maxLines: 3, overflow: TextOverflow.ellipsis),
          if (a.attachments.isNotEmpty || a.expiresAt != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (a.attachments.isNotEmpty) ...[
                  Icon(Icons.attach_file_rounded, size: 16, color: p.textMuted),
                  const SizedBox(width: 4),
                  Text('${a.attachments.length}', style: context.tt.bodySmall),
                  const SizedBox(width: 12),
                ],
                if (a.expiresAt != null)
                  Flexible(
                    child: Text('Expires ${Fmt.date(a.expiresAt!.toLocal())}', style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
