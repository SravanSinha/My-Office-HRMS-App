import 'package:flutter/material.dart';

import '../common/app_drawer.dart';
import '../common/common_widgets.dart';
import '../common/navigation.dart';
import '../common/theme_manager.dart';
import '../services/auth_service.dart';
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
    if (ok) await AuthService.instance.logout();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageScaffold(
      isTab: true,
      title: 'More',
      child: ListenableBuilder(
        listenable: AuthService.instance,
        builder: (context, _) {
          final auth = AuthService.instance;
          final user = auth.user;
          final org = auth.selectedOrganization;
          final items = menuEntries(p);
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
              for (var i = 0; i < items.length; i++)
                FadeSlideIn(
                  delay: Duration(milliseconds: 50 * (i + 1)),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      onTap: () => pushPage(context, items[i].page()),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(color: items[i].color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(15)),
                            child: Icon(items[i].icon, color: items[i].color),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(items[i].title, style: context.tt.titleSmall),
                                Text(items[i].subtitle, style: context.tt.bodySmall),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: p.textMuted),
                        ],
                      ),
                    ),
                  ),
                ),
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
            ],
          );
        },
      ),
    );
  }
}
