import 'package:flutter/material.dart';

import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../services/notification_service.dart';
import '../../services/team_service.dart';
import '../../widgets/common_widgets.dart';
import '../team/team_approvals_page.dart';
import 'notifications_page.dart';

/// Inbox tab: notifications for everyone, plus an Approvals segment for
/// reporting managers (people with reportees).
class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    final shell = ShellController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([TeamService.instance, shell.inboxSegment]),
      builder: (context, _) {
        final manager = TeamService.instance.isManager;
        final seg = manager ? shell.inboxSegment.value : 0;
        final bar = manager ? const _InboxSegments() : null;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: seg == 1
              ? TeamApprovalsPage(key: const ValueKey('approvals'), isTab: true, headerBottom: bar)
              : NotificationsPage(key: const ValueKey('notifications'), isTab: true, headerBottom: bar),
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
        final labels = [
          (tr('Notifications'), NotificationCenter.instance.unread),
          (tr('Approvals'), TeamService.instance.pending),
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
            child: Row(
              children: [
                for (var i = 0; i < labels.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => shell.inboxSegment.value = i,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: shell.inboxSegment.value == i ? (brand ? Colors.white : p.primarySoft) : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                          border: shell.inboxSegment.value == i && !brand ? Border.all(color: p.primary.withValues(alpha: 0.35)) : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              labels[i].$1,
                              style: context.tt.labelLarge!.copyWith(
                                fontWeight: FontWeight.w700,
                                color: shell.inboxSegment.value == i
                                    ? p.primary
                                    : (brand ? Colors.white : p.textSecondary),
                              ),
                            ),
                            if (labels[i].$2 > 0) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(8)),
                                child: Text(
                                  labels[i].$2 > 99 ? '99+' : '${labels[i].$2}',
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
            ),
          ),
        );
      },
    );
  }
}
