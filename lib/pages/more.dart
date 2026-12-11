import 'package:flutter/material.dart';

import '../common/app_drawer.dart';
import '../common/common_widgets.dart';
import '../common/navigation.dart';
import '../common/theme_manager.dart';
import '../services/auth_service.dart';
import '../services/team_service.dart';
import 'profile.dart';
import 'settings.dart';

enum _Style { cards, circles, pills }

const _managerGroup = (title: 'Manager', style: _Style.cards, ids: ['team_approvals', 'my_team']);

const _groups = <({String title, _Style style, List<String> ids})>[
  (title: 'Work', style: _Style.cards, ids: ['projects', 'worklog', 'shifts', 'shift_swaps', 'gate_pass', 'calendar', 'optional_holidays', 'helpdesk']),
  (title: 'Company', style: _Style.circles, ids: ['announcements', 'reimbursements', 'assets', 'visitors']),
  (title: 'Pay & career', style: _Style.cards, ids: ['tax', 'exit']),
  (title: 'Account', style: _Style.pills, ids: ['id_card', 'profile', 'settings']),
];

/// A titled block. The layout follows the kind of options it holds.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.style, required this.entries});
  final String title;
  final _Style style;
  final List<MenuEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final Widget body;
    switch (style) {
      case _Style.cards:
        body = LayoutBuilder(builder: (context, c) {
          final w = (c.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [for (final e in entries) SizedBox(width: w, child: _CardButton(entry: e))],
          );
        });
      case _Style.circles:
        body = GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final e in entries) Expanded(child: _CircleButton(entry: e))],
          ),
        );
      case _Style.pills:
        body = Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final e in entries) _PillButton(entry: e)],
        );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(title.toUpperCase(), style: context.tt.labelMedium?.copyWith(color: context.pal.textMuted, letterSpacing: 1.1, fontWeight: FontWeight.w800)),
        ),
        body,
      ],
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.entry, this.size = 46, this.circle = false});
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

/// Large card button with title and a one-line description.
class _CardButton extends StatelessWidget {
  const _CardButton({required this.entry});
  final MenuEntry entry;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: TeamService.instance,
      builder: (context, _) {
        final badge = entry.id == 'team_approvals' ? TeamService.instance.pending : 0;
        return GlassCard(
          onTap: () => pushPage(context, entry.page()),
          padding: const EdgeInsets.all(14),
          child: SizedBox(
            height: 112,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _IconBadge(entry: entry),
                    const Spacer(),
                    if (badge > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(color: context.pal.danger, borderRadius: BorderRadius.circular(20)),
                        child: Text(badge > 99 ? '99+' : '$badge', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                  ],
                ),
                const Spacer(),
                Text(entry.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                const SizedBox(height: 2),
                Text(entry.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall?.copyWith(fontSize: 11, height: 1.25)),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Round icon button with the label underneath.
class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.entry});
  final MenuEntry entry;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () => pushPage(context, entry.page()),
      child: Column(
        children: [
          _IconBadge(entry: entry, size: 56, circle: true),
          const SizedBox(height: 8),
          Text(
            entry.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.tt.labelMedium?.copyWith(fontWeight: FontWeight.w700, height: 1.15, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

/// Compact horizontal button: icon and label.
class _PillButton extends StatelessWidget {
  const _PillButton({required this.entry});
  final MenuEntry entry;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: () => pushPage(context, entry.page()),
      radius: 999,
      padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _IconBadge(entry: entry, size: 34, circle: true),
          const SizedBox(width: 10),
          Text(entry.title, style: context.tt.titleSmall),
        ],
      ),
    );
  }
}

/// "More" tab: sections that do not have their own bottom-bar slot.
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

  Future<void> _logoutAll(BuildContext context) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Sign out of all devices?',
      message: 'Every phone and browser signed in to your account will need to sign in again.',
      confirmLabel: 'Sign out everywhere',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final res = await AuthService.instance.signOutAllDevices();
    if (!res.ok && context.mounted) showAppSnack(context, res.message, error: true);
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
          final groups = [if (TeamService.instance.isManager) _managerGroup, ..._groups];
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
              const SizedBox(height: 14),
              for (var g = 0; g < groups.length; g++) ...[
                FadeSlideIn(
                  delay: Duration(milliseconds: 60 * (g + 1)),
                  child: _Section(
                    title: groups[g].title,
                    style: groups[g].style,
                    entries: [for (final id in groups[g].ids) if (byId[id] != null) byId[id]!],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (auth.organizations.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    onTap: () => showOrganizationPicker(context),
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(color: p.success.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(15)),
                          child: Icon(Icons.apartment_rounded, color: p.success),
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
                ),
              const SizedBox(height: 8),
              SoftButton(label: 'Sign out', icon: Icons.logout_rounded, danger: true, onPressed: () => _logout(context)),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => _logoutAll(context),
                child: Text('Sign out of all devices', style: context.tt.labelMedium?.copyWith(color: p.textMuted)),
              ),
            ],
          );
        },
      ),
    );
  }
}
