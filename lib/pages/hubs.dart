import 'package:flutter/material.dart';

import '../common/app_drawer.dart';
import '../common/common_widgets.dart';
import '../common/navigation.dart';
import '../common/theme_manager.dart';
import '../services/team_service.dart';

/// A group of related options inside a hub.
class HubSection {
  const HubSection(this.title, this.ids);
  final String title;

  /// Ids of [menuEntries].
  final List<String> ids;
}

/// A hub is one entry of the side menu / More tab that opens a page listing
/// the related options, so the menu itself stays short.
class Hub {
  const Hub({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.sections,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<HubSection> sections;

  List<String> get ids => [for (final s in sections) ...s.ids];
}

/// Hubs in menu order. "team" is only for reporting managers.
List<Hub> hubsFor(AppPalette p) => [
  Hub(
    id: 'time',
    title: 'Shifts & schedule',
    subtitle: 'Shifts, calendar, gate pass',
    icon: Icons.schedule_rounded,
    color: p.accent,
    sections: const [
      HubSection('Schedule', ['shifts', 'shift_swaps', 'calendar']),
      HubSection('Requests', ['gate_pass', 'optional_holidays']),
    ],
  ),
  Hub(
    id: 'finance',
    title: 'Claims & finance',
    subtitle: 'Claims, loans, bonus, tax',
    icon: Icons.account_balance_wallet_rounded,
    color: p.success,
    sections: const [
      HubSection('Claims & advances', ['reimbursements', 'loans']),
      HubSection('Earnings & tax', ['bonus', 'tax']),
    ],
  ),
  Hub(
    id: 'work',
    title: 'Work & company',
    subtitle: 'Projects, helpdesk, assets',
    icon: Icons.work_rounded,
    color: p.info,
    sections: const [
      HubSection('My work', ['projects', 'worklog']),
      HubSection('Support & facilities', ['helpdesk', 'assets', 'visitors']),
      HubSection('Company', ['announcements']),
      HubSection('Employment', ['id_card', 'exit']),
    ],
  ),
  Hub(
    id: 'team',
    title: 'Team',
    subtitle: 'Approvals and your reportees',
    icon: Icons.groups_rounded,
    color: p.primary,
    sections: const [
      HubSection('Manage', ['team_approvals', 'my_team']),
    ],
  ),
];

/// Hubs the signed-in user can see.
List<Hub> visibleHubs(AppPalette p) => [
  for (final h in hubsFor(p))
    if (h.id != 'team' || TeamService.instance.isManager) h,
];

/// Small red count badge.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});
  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: context.pal.danger, borderRadius: BorderRadius.circular(20)),
      child: Text(
        count > 99 ? '99+' : '$count',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// Rows of options in one card, with dividers.
class MenuList extends StatelessWidget {
  const MenuList({super.key, required this.entries});
  final List<MenuEntry> entries;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListenableBuilder(
      listenable: TeamService.instance,
      builder: (context, _) {
        return GlassCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0) Divider(height: 1, indent: 70, color: p.glassBorder),
                _MenuRow(
                  entry: entries[i],
                  badge: entries[i].id == 'team_approvals' ? TeamService.instance.pending : 0,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.entry, required this.badge});
  final MenuEntry entry;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final e = entry;
    return Pressable(
      scale: 0.99,
      onTap: () => pushPage(context, e.page()),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: e.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(13)),
              child: Icon(e.icon, color: e.color, size: 21),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.title, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 1),
                  Text(e.subtitle, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            if (badge > 0) ...[CountBadge(badge), const SizedBox(width: 8)],
            Icon(Icons.chevron_right_rounded, color: p.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Page of one hub: its options grouped under small headings.
class HubPage extends StatelessWidget {
  const HubPage({super.key, required this.hubId});
  final String hubId;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final hub = hubsFor(p).firstWhere((h) => h.id == hubId, orElse: () => hubsFor(p).first);
    final byId = {for (final e in menuEntries(p)) e.id: e};
    return PageScaffold(
      title: hub.title,
      subtitle: hub.subtitle,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          for (var i = 0; i < hub.sections.length; i++) ...[
            Padding(
              padding: EdgeInsets.fromLTRB(4, i == 0 ? 2 : 14, 4, 10),
              child: Text(
                hub.sections[i].title.toUpperCase(),
                style: context.tt.labelMedium?.copyWith(color: p.textMuted, letterSpacing: 1.1, fontWeight: FontWeight.w800),
              ),
            ),
            FadeSlideIn(
              delay: Duration(milliseconds: 50 * i),
              child: MenuList(entries: [for (final id in hub.sections[i].ids) if (byId[id] != null) byId[id]!]),
            ),
          ],
        ],
      ),
    );
  }
}
