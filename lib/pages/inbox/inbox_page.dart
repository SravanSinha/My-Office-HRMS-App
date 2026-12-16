import 'package:flutter/material.dart';

import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../services/notification_service.dart';
import '../../services/team_service.dart';
import '../../widgets/common_widgets.dart';
import '../team/team_approvals_page.dart';
import '../../widgets/fit_text.dart';
import '../announcements/announcements_page.dart';
import 'notifications_page.dart';

/// Inbox tab: Notifications and Announcements for everyone, plus an
/// Approvals segment for reporting managers (people with reportees).
/// Segment values: 0 notifications, 1 approvals, 2 announcements.
class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    final shell = ShellController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([TeamService.instance, shell.inboxSegment]),
      builder: (context, _) {
        final manager = TeamService.instance.isManager;
        var seg = shell.inboxSegment.value;
        if (seg == 1 && !manager) seg = 0;
        const bar = _InboxSegments();
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: switch (seg) {
            1 => const TeamApprovalsPage(key: ValueKey('approvals'), isTab: true, headerBottom: bar),
            2 => const AnnouncementsPage(key: ValueKey('announcements'), isTab: true, headerBottom: bar),
            _ => const NotificationsPage(key: ValueKey('notifications'), isTab: true, headerBottom: bar),
          },
        );
      },
    );
  }
}

class _InboxSegments extends StatelessWidget {
  const _InboxSegments();

  @override
  Widget build(BuildContext context) {
    final shell = ShellController.instance;
    final brand = ThemeManager.instance.headerStyle == HeaderStyle.brand;
    final p = context.pal;
    return ListenableBuilder(
      listenable: Listenable.merge([shell.inboxSegment, NotificationCenter.instance, TeamService.instance]),
      builder: (context, _) {
        final manager = TeamService.instance.isManager;
        final current = shell.inboxSegment.value == 1 && !manager ? 0 : shell.inboxSegment.value;
        // (value, full label, short label for narrow phones, badge)
        final labels = [
          (0, tr('Notifications'), tr('Alerts'), NotificationCenter.instance.unread),
          (2, tr('Announcements'), tr('News'), 0),
          if (manager) (1, tr('Approvals'), tr('Approvals'), TeamService.instance.pending),
        ];
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Container(
            height: 40,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: brand ? Colors.white.withValues(alpha: 0.16) : p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: brand ? Colors.white.withValues(alpha: 0.22) : p.hairline),
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final short = box.maxWidth / labels.length < 118;
                return Row(
                  children: [
                    for (final l in labels)
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => shell.inboxSegment.value = l.$1,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              color: current == l.$1 ? (brand ? Colors.white : p.primarySoft) : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                              border: current == l.$1 && !brand ? Border.all(color: p.primary.withValues(alpha: 0.35)) : null,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: FitText(
                                    short ? l.$3 : l.$2,
                                    style: context.tt.labelLarge!.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: current == l.$1 ? p.primary : (brand ? Colors.white : p.textSecondary),
                                    ),
                                  ),
                                ),
                                if (l.$4 > 0) ...[
                                  const SizedBox(width: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(8)),
                                    child: Text(
                                      l.$4 > 99 ? '99+' : '${l.$4}',
                                      style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}
