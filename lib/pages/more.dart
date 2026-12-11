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
          final hubs = visibleHubs(p);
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
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 10),
                child: Text('SERVICES', style: context.tt.labelMedium?.copyWith(color: p.textMuted, letterSpacing: 1.1, fontWeight: FontWeight.w800)),
              ),
              for (var i = 0; i < hubs.length; i++)
                FadeSlideIn(
                  delay: Duration(milliseconds: 50 * (i + 1)),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _HubCard(hub: hubs[i], titles: [for (final id in hubs[i].ids) if (byId[id] != null) byId[id]!.title]),
                  ),
                ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 10),
                child: Text('ACCOUNT', style: context.tt.labelMedium?.copyWith(color: p.textMuted, letterSpacing: 1.1, fontWeight: FontWeight.w800)),
              ),
              MenuList(entries: [byId['profile']!, byId['settings']!]),
              if (auth.organizations.length > 1) ...[
                const SizedBox(height: 10),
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
              ],
              const SizedBox(height: 8),
              SoftButton(label: 'Sign out', icon: Icons.logout_rounded, danger: true, onPressed: () => _logout(context)),
            ],
          );
        },
      ),
    );
  }
}


/// A hub on the More tab: title, what is inside, and a count when something waits.
class _HubCard extends StatelessWidget {
  const _HubCard({required this.hub, required this.titles});
  final Hub hub;
  final List<String> titles;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final badge = hub.id == 'team' ? TeamService.instance.pending : 0;
    return GlassCard(
      onTap: () => pushPage(context, HubPage(hubId: hub.id)),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [hub.color.withValues(alpha: 0.28), hub.color.withValues(alpha: 0.10)],
              ),
            ),
            child: Icon(hub.icon, color: hub.color, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hub.title, style: context.tt.titleSmall),
                const SizedBox(height: 2),
                Text(titles.join(' · '), style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          if (badge > 0) ...[CountBadge(badge), const SizedBox(width: 8)],
          Icon(Icons.chevron_right_rounded, color: p.textMuted),
        ],
      ),
    );
  }
}
