import 'package:flutter/material.dart';

import '../common/common_widgets.dart';
import '../common/navigation.dart';
import '../common/theme_manager.dart';
import '../services/auth_service.dart';
import 'profile.dart';
import 'sign_in_activity.dart';

/// Shows the selected organization's details (and a switch option when the user has several).
Future<void> showOrganizationDetails(BuildContext context) async {
  final auth = AuthService.instance;
  final o = auth.selectedOrganization;
  if (o == null) return;
  final multi = auth.organizations.length > 1;
  final switchRequested = await showAppSheet<bool>(
    context,
    title: o.name,
    subtitle: o.code.isNotEmpty ? o.code : null,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(child: AppAvatar(name: o.name, imageUrl: o.logoUrl, size: 72)),
        const SizedBox(height: 16),
        GlassCard(
          child: Column(
            children: [
              InfoRow(label: 'Organization', value: o.name, icon: Icons.apartment_rounded),
              InfoRow(label: 'Legal name', value: o.legalName.isEmpty ? null : o.legalName, icon: Icons.gavel_rounded),
              InfoRow(label: 'Code', value: o.code.isEmpty ? null : o.code, icon: Icons.tag_rounded),
              InfoRow(label: 'Business type', value: o.businessType.isEmpty ? null : o.businessType, icon: Icons.business_center_rounded),
              InfoRow(label: 'Industry', value: o.industry.isEmpty ? null : o.industry, icon: Icons.category_rounded),
              InfoRow(label: 'Email', value: o.email.isEmpty ? null : o.email, icon: Icons.mail_outline_rounded),
              InfoRow(label: 'Phone', value: o.phone.isEmpty ? null : o.phone, icon: Icons.call_outlined),
              InfoRow(label: 'Website', value: o.website.isEmpty ? null : o.website, icon: Icons.language_rounded),
              InfoRow(label: 'Location', value: o.location.isEmpty ? null : o.location, icon: Icons.place_outlined),
            ],
          ),
        ),
        if (multi) ...[
          const SizedBox(height: 14),
          SoftButton(
            label: 'Switch organization',
            icon: Icons.swap_horiz_rounded,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ],
    ),
  );
  if (switchRequested == true && context.mounted) await showOrganizationPicker(context);
}

/// Lets a multi-organization user choose the active organization.
Future<void> showOrganizationPicker(BuildContext context) async {
  final auth = AuthService.instance;
  final picked = await showAppSheet<int>(
    context,
    title: 'Choose organization',
    subtitle: 'Everything in the app follows the selected organization',
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final o in auth.organizations)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              onTap: () => Navigator.of(ctx).pop(o.id),
              borderColor: o.id == auth.selectedOrganization?.id ? ctx.pal.primary : null,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  AppAvatar(name: o.name, imageUrl: o.logoUrl, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(o.name, style: ctx.tt.titleSmall),
                        if (o.code.isNotEmpty) Text(o.code, style: ctx.tt.bodySmall),
                      ],
                    ),
                  ),
                  if (o.id == auth.selectedOrganization?.id) Icon(Icons.check_circle_rounded, color: ctx.pal.primary),
                ],
              ),
            ),
          ),
      ],
    ),
  );
  if (picked == null) return;
  final org = auth.organizations.where((o) => o.id == picked).firstOrNull;
  if (org != null && org.id != auth.selectedOrganization?.id) {
    await auth.selectOrganization(org);
    DataRefresh.instance.bump();
  }
}

/// Opens the theme chooser as a pop-up; a tap applies the theme at once.
Future<void> showThemeChooser(BuildContext context) {
  return showAppSheet<void>(
    context,
    title: 'Choose theme',
    subtitle: 'Applied immediately on this device',
    builder: (ctx) => ListenableBuilder(
      listenable: ThemeManager.instance,
      builder: (context, _) {
        final manager = ThemeManager.instance;
        final columns = MediaQuery.sizeOf(context).width >= 560 ? 3 : 2;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final g in const ['Dark', 'Light', 'Colored']) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
                child: Text(g.toUpperCase(), style: context.tt.labelSmall),
              ),
              GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: 196,
                ),
                children: [
                  for (final preset in ThemeManager.presets.where((t) => t.group == g))
                    _ThemePreviewCard(
                      preset: preset,
                      selected: manager.current.id == preset.id,
                      onTap: () => manager.select(preset),
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    ),
  );
}

Future<void> _signOutEverywhere(BuildContext context) async {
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

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageScaffold(
      title: 'Settings',
      subtitle: 'Account, appearance and security',
      child: ListenableBuilder(
        listenable: Listenable.merge([ThemeManager.instance, AuthService.instance]),
        builder: (context, _) {
          final manager = ThemeManager.instance;
          final auth = AuthService.instance;
          final org = auth.selectedOrganization;
          final multi = auth.organizations.length > 1;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              GlassCard(
                onTap: () => pushPage(context, const ProfilePage()),
                child: Row(
                  children: [
                    AppAvatar(name: auth.user?.fullName ?? '', imageUrl: auth.user?.photoUrl, size: 52),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(auth.user?.fullName ?? '', style: context.tt.titleSmall),
                          Text(auth.user?.roleName ?? '', style: context.tt.bodySmall),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: p.textMuted),
                  ],
                ),
              ),
              const _SettingsHeading('Preferences'),
              _SettingsGroup(children: [
                _SettingsRow(
                  icon: Icons.palette_rounded,
                  color: p.accent,
                  title: 'Theme',
                  subtitle: manager.current.name,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: manager.current.palette.brand,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: p.glassBorder),
                    ),
                  ),
                  onTap: () => showThemeChooser(context),
                ),
              ]),
              if (org != null) ...[
                const _SettingsHeading('Organization'),
                _SettingsGroup(children: [
                  _SettingsRow(
                    icon: Icons.apartment_rounded,
                    color: p.info,
                    title: org.name,
                    subtitle: 'Organization details',
                    onTap: () => showOrganizationDetails(context),
                  ),
                  if (multi)
                    _SettingsRow(
                      icon: Icons.swap_horiz_rounded,
                      color: p.success,
                      title: 'Switch organization',
                      subtitle: '${auth.organizations.length} organizations',
                      onTap: () => showOrganizationPicker(context),
                    ),
                ]),
              ],
              const _SettingsHeading('Security'),
              _SettingsGroup(children: [
                _SettingsRow(
                  icon: Icons.fact_check_outlined,
                  color: p.primary,
                  title: 'Login activity',
                  subtitle: 'Review recent access to your account',
                  onTap: () => pushPage(context, const SignInActivityPage()),
                ),
                _SettingsRow(
                  icon: Icons.devices_rounded,
                  color: p.warning,
                  title: 'Sign out of all devices',
                  subtitle: 'End every active session',
                  onTap: () => _signOutEverywhere(context),
                ),
              ]),
            ],
          );
        },
      ),
    );
  }
}

class _SettingsHeading extends StatelessWidget {
  const _SettingsHeading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Text(
        text.toUpperCase(),
        style: context.tt.labelMedium?.copyWith(color: context.pal.textMuted, letterSpacing: 1.1, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 70, color: p.glassBorder),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.leading,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Pressable(
      scale: 0.99,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            leading ??
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(13)),
                  child: Icon(icon, color: color, size: 21),
                ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 1),
                  Text(subtitle, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: p.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Mini mock-up drawn with the preset's own palette.
class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({required this.preset, required this.selected, required this.onTap});
  final AppThemePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cur = context.pal;
    final t = preset.palette;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: cur.glassFill,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: selected ? cur.primary : cur.glassBorder, width: selected ? 2 : 1),
          boxShadow: selected ? [BoxShadow(color: cur.primary.withValues(alpha: 0.25), blurRadius: 16)] : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  decoration: BoxDecoration(gradient: t.background),
                  child: Stack(
                    children: [
                      Positioned(
                        top: -24,
                        right: -24,
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(colors: [t.orbA.withValues(alpha: 0.55), t.orbA.withValues(alpha: 0)]),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(width: 16, height: 16, decoration: BoxDecoration(gradient: t.brand, shape: BoxShape.circle)),
                                const SizedBox(width: 6),
                                Container(width: 36, height: 6, decoration: BoxDecoration(color: t.textPrimary.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(3))),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              height: 36,
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: t.glassHighlight,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: t.glassBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(width: 40, height: 5, decoration: BoxDecoration(color: t.textPrimary.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(3))),
                                  const SizedBox(height: 5),
                                  Container(width: 62, height: 4, decoration: BoxDecoration(color: t.textMuted, borderRadius: BorderRadius.circular(3))),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Container(
                              height: 16,
                              decoration: BoxDecoration(gradient: t.brand, borderRadius: BorderRadius.circular(8)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Text(preset.name, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: selected ? 1 : 0,
                  child: Icon(Icons.check_circle_rounded, size: 18, color: cur.primary),
                ),
              ],
            ),
            Text(preset.tagline, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
