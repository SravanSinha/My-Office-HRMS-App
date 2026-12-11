import 'package:flutter/material.dart';

import '../common/app_drawer.dart';
import '../common/common_widgets.dart';
import '../common/navigation.dart';
import '../common/theme_manager.dart';
import '../services/auth_service.dart';
import '../services/team_service.dart';
import 'hubs.dart';
import 'profile.dart';
import 'settings.dart';

/// Short labels for the round buttons.
const Map<String, String> _shortLabels = {
  'reimbursements': 'Claims',
  'loans': 'Loans',
  'bonus': 'Bonus',
  'tax': 'Tax',
};

/// "More" tab: every section that has no bottom-bar slot. Each block uses the
/// button shape that suits its content: cards for options that need a short
/// description, round buttons for short labels, pills for small utilities.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  Future<void> _logout(BuildContext context) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Sign out?',
      message: 'You will need to sign in again to use the app.',
      confirmLabel: 'Sign out',
      destructive: true,
    );
    if (ok) await AuthService.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageScaffold(
      isTab: true,
      title: 'More',
      child: ListenableBuilder(
        listenable: Listenable.merge([AuthService.instance, TeamService.instance]),
        builder: (context, _) {
          final auth = AuthService.instance;
          final user = auth.user;
          final org = auth.selectedOrganization;
          final byId = {for (final e in menuEntries(p)) e.id: e};
          List<MenuEntry> pick(List<String> ids) => [for (final id in ids) if (byId[id] != null) byId[id]!];
          final manager = TeamService.instance.isManager;

          final blocks = <Widget>[
            _Block(
              title: 'Shifts & schedule',
              hubId: 'time',
              children: [_CardGrid(entries: pick(const ['shifts', 'shift_swaps', 'gate_pass', 'calendar', 'optional_holidays']))],
            ),
            _Block(
              title: 'Claims & finance',
              hubId: 'finance',
              children: [_CircleRow(entries: pick(const ['reimbursements', 'loans', 'bonus', 'tax']))],
            ),
            _Block(
              title: 'Work & company',
              hubId: 'work',
              children: [
                _CardGrid(entries: pick(const ['projects', 'worklog'])),
                const SizedBox(height: 10),
                _PillWrap(entries: pick(const ['helpdesk', 'assets', 'visitors', 'announcements'])),
              ],
            ),
            if (manager)
              _Block(
                title: 'Team',
                hubId: 'team',
                children: [_CardGrid(entries: pick(const ['team_approvals', 'my_team']))],
              ),
            _Block(
              title: 'Account',
              children: [_PillWrap(entries: pick(const ['profile', 'id_card', 'settings']))],
            ),
          ];

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              FadeSlideIn(
                child: GlassCard(
                  radius: AppRadius.xl,
                  onTap: () => pushPage(context, const ProfilePage()),
                  child: Row(
                    children: [
                      AppAvatar(name: user?.fullName ?? '', imageUrl: user?.photoUrl, size: 62),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(user?.fullName ?? '', style: context.tt.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                            if (user != null && user.email.isNotEmpty)
                              Text(user.email, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              children: [
                                StatusChip(status: 'ROLE', label: user?.roleName ?? 'Employee', kind: StatusKind.accent, dense: true),
                                if (org != null) StatusChip(status: 'ORG', label: org.name, kind: StatusKind.info, dense: true),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: p.textMuted),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              for (var i = 0; i < blocks.length; i++)
                FadeSlideIn(delay: Duration(milliseconds: 50 * (i + 1)), child: blocks[i]),
              if (auth.organizations.length > 1) ...[
                GlassCard(
                  onTap: () => showOrganizationPicker(context),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(color: p.success.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(13)),
                        child: Icon(Icons.apartment_rounded, color: p.success, size: 21),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Switch organization', style: context.tt.titleSmall),
                            Text(org?.name ?? '', style: context.tt.bodySmall),
                          ],
                        ),
                      ),
                      Icon(Icons.unfold_more_rounded, color: p.textMuted),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              SoftButton(label: 'Sign out', icon: Icons.logout_rounded, danger: true, onPressed: () => _logout(context)),
            ],
          );
        },
      ),
    );
  }
}

/// A titled block with an optional "See all" that opens the hub page.
class _Block extends StatelessWidget {
  const _Block({required this.title, required this.children, this.hubId});
  final String title;
  final String? hubId;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 2, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    style: context.tt.labelMedium?.copyWith(color: p.textMuted, letterSpacing: 1.1, fontWeight: FontWeight.w800),
                  ),
                ),
                if (hubId != null)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => pushPage(context, HubPage(hubId: hubId!)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Text('See all', style: context.tt.labelMedium?.copyWith(color: p.primary, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.entry, this.size = 44, this.circle = false});
  final MenuEntry entry;
  final double size;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(size * 0.32),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [entry.color.withValues(alpha: 0.28), entry.color.withValues(alpha: 0.10)],
        ),
      ),
      child: Icon(entry.icon, color: entry.color, size: size * 0.48),
    );
  }
}

/// Two cards per row; a last odd card takes the full width.
class _CardGrid extends StatelessWidget {
  const _CardGrid({required this.entries});
  final List<MenuEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, c) {
      final half = (c.maxWidth - 10) / 2;
      final lastAlone = entries.length.isOdd;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (var i = 0; i < entries.length; i++)
            SizedBox(
              width: (lastAlone && i == entries.length - 1) ? c.maxWidth : half,
              child: _CardButton(entry: entries[i], wide: lastAlone && i == entries.length - 1),
            ),
        ],
      );
    });
  }
}

class _CardButton extends StatelessWidget {
  const _CardButton({required this.entry, this.wide = false});
  final MenuEntry entry;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final badge = entry.id == 'team_approvals' ? TeamService.instance.pending : 0;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(entry.title, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        Text(entry.subtitle, style: context.tt.bodySmall?.copyWith(fontSize: 11, height: 1.25), maxLines: 2, overflow: TextOverflow.ellipsis),
      ],
    );
    return GlassCard(
      onTap: () => pushPage(context, entry.page()),
      padding: const EdgeInsets.all(14),
      child: wide
          ? Row(
              children: [
                _IconBadge(entry: entry),
                const SizedBox(width: 14),
                Expanded(child: text),
                if (badge > 0) ...[CountBadge(badge), const SizedBox(width: 8)],
                Icon(Icons.chevron_right_rounded, color: p.textMuted),
              ],
            )
          : SizedBox(
              height: 104,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [_IconBadge(entry: entry), const Spacer(), CountBadge(badge)]),
                  const Spacer(),
                  text,
                ],
              ),
            ),
    );
  }
}

/// Round buttons with a short label, evenly spread in one card.
class _CircleRow extends StatelessWidget {
  const _CircleRow({required this.entries});
  final List<MenuEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final e in entries)
            Expanded(
              child: Pressable(
                onTap: () => pushPage(context, e.page()),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _IconBadge(entry: e, size: 50, circle: true),
                    const SizedBox(height: 8),
                    Text(
                      _shortLabels[e.id] ?? e.title,
                      style: context.tt.labelMedium,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small rounded buttons that wrap onto the next line.
class _PillWrap extends StatelessWidget {
  const _PillWrap({required this.entries});
  final List<MenuEntry> entries;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final e in entries)
          Pressable(
            onTap: () => pushPage(context, e.page()),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: p.glassFill,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: p.glassBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(e.icon, size: 18, color: e.color),
                  const SizedBox(width: 8),
                  Text(e.title, style: context.tt.labelLarge),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
