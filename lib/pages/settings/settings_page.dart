import 'package:flutter/material.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/navigation.dart';
import '../../core/permissions/permission_service.dart';
import '../../core/security/app_lock_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/organization_model.dart';
import '../../services/auth_service.dart';
import '../../services/push_service.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;
import '../../widgets/app_drawer.dart' show OrgLogo;
import '../../widgets/common_widgets.dart';
import '../profile/profile_page.dart';
import 'activity_log_page.dart';
import 'appearance_page.dart';
import 'change_password_page.dart';
import 'security_page.dart';

/// The organization sheet: large logo and name, the details in one grouped
/// card, and (for multi-organization users) a radio list to switch.
Future<void> showOrganizationDetails(BuildContext context) async {
  final auth = AuthService.instance;
  final o = auth.selectedOrganization;
  if (o == null) return;
  final picked = await showAppSheet<int>(
    context,
    title: tr('Organization'),
    builder: (ctx) => _OrgSheet(org: o),
  );
  if (picked == null) return;
  final org = auth.organizations.where((x) => x.id == picked).firstOrNull;
  if (org != null && org.id != auth.selectedOrganization?.id) {
    await auth.selectOrganization(org);
    DataRefresh.instance.bump();
  }
}

class _OrgSheet extends StatefulWidget {
  const _OrgSheet({required this.org});
  final OrganizationModel org;

  @override
  State<_OrgSheet> createState() => _OrgSheetState();
}

class _OrgSheetState extends State<_OrgSheet> {
  late OrganizationModel _o = widget.org;

  @override
  void initState() {
    super.initState();
    AuthService.instance.organizationDetail(widget.org.id).then((r) {
      if (mounted && r.ok && r.data != null) setState(() => _o = r.data!);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final auth = AuthService.instance;
    final o = _o;
    final subtitle =
        [o.code, o.industry].where((e) => e.isNotEmpty).join(' · ');
    final rows = <(IconData, String, String)>[
      if (o.legalName.isNotEmpty)
        (Icons.gavel_rounded, 'Legal name', o.legalName),
      if ((o.address.isNotEmpty ? o.address : o.location).isNotEmpty)
        (
          Icons.place_outlined,
          'Address',
          o.address.isNotEmpty ? o.address : o.location
        ),
      if (o.email.isNotEmpty) (Icons.mail_outline_rounded, 'Email', o.email),
      if (o.phone.isNotEmpty) (Icons.call_outlined, 'Phone', o.phone),
      if (o.website.isNotEmpty) (Icons.language_rounded, 'Website', o.website),
      if (o.businessType.isNotEmpty)
        (
          Icons.business_center_outlined,
          'Business type',
          Fmt.humanize(o.businessType)
        ),
      if (o.gstNumber.isNotEmpty)
        (Icons.receipt_long_outlined, 'GST', o.gstNumber),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 10))
              ],
            ),
            child: OrgLogo(name: o.name, url: o.logoUrl, size: 72),
          ),
        ),
        const SizedBox(height: 12),
        Text(o.name,
            textAlign: TextAlign.center,
            style:
                context.tt.titleLarge!.copyWith(fontWeight: FontWeight.w800)),
        if (subtitle.isNotEmpty)
          Text(subtitle,
              textAlign: TextAlign.center, style: context.tt.bodySmall),
        const SizedBox(height: 16),
        if (rows.isNotEmpty)
          Container(
            decoration: BoxDecoration(
                color: p.ground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.hairline)),
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 46, color: p.hairline),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 11),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(rows[i].$1, size: 18, color: p.textMuted),
                        const SizedBox(width: 14),
                        SizedBox(
                            width: 96,
                            child: Text(tr(rows[i].$2),
                                style: context.tt.bodySmall)),
                        Expanded(
                          child: Text(rows[i].$3,
                              textAlign: TextAlign.right,
                              style: context.tt.bodyMedium!
                                  .copyWith(fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (auth.organizations.length > 1) ...[
          const SizedBox(height: 18),
          Text(tr('Switch organization'), style: context.tt.titleSmall),
          const SizedBox(height: 8),
          for (final x in auth.organizations)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Pressable(
                onTap: () => Navigator.of(context).pop(x.id),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: x.id == auth.selectedOrganization?.id
                        ? p.primarySoft
                        : p.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: x.id == auth.selectedOrganization?.id
                            ? p.primary
                            : p.hairline,
                        width: x.id == auth.selectedOrganization?.id ? 1.5 : 1),
                  ),
                  child: Row(
                    children: [
                      OrgLogo(name: x.name, url: x.logoUrl, size: 36),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(x.name, style: context.tt.titleSmall),
                            Text(
                                x.id == auth.selectedOrganization?.id
                                    ? tr('Current')
                                    : (x.code.isEmpty ? '' : x.code),
                                style: context.tt.bodySmall),
                          ],
                        ),
                      ),
                      Icon(
                        x.id == auth.selectedOrganization?.id
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: x.id == auth.selectedOrganization?.id
                            ? p.primary
                            : p.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// Lets a multi-organization user choose the active organization.
Future<void> showOrganizationPicker(BuildContext context) async {
  final auth = AuthService.instance;
  final picked = await showAppSheet<int>(
    context,
    title: tr('Choose organization'),
    subtitle: tr('Everything in the app follows the selected organization'),
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final o in auth.organizations)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              onTap: () => Navigator.of(ctx).pop(o.id),
              borderColor: o.id == auth.selectedOrganization?.id
                  ? ctx.pal.primary
                  : null,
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
                        if (o.code.isNotEmpty)
                          Text(o.code, style: ctx.tt.bodySmall),
                      ],
                    ),
                  ),
                  if (o.id == auth.selectedOrganization?.id)
                    Icon(Icons.check_circle_rounded, color: ctx.pal.primary),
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

/// Opens the appearance page (kept for older callers).
Future<void> showThemeChooser(BuildContext context) =>
    pushPage(context, const AppearancePage());

Future<void> _signOutEverywhere(BuildContext context) async {
  final ok = await showConfirmDialog(
    context,
    title: tr('Sign out of all devices?'),
    message: tr(
        'Every phone and browser signed in to your account will need to sign in again.'),
    confirmLabel: tr('Sign out everywhere'),
    destructive: true,
    icon: Icons.devices_other_rounded,
  );
  if (!ok || !context.mounted) return;
  final res = await AuthService.instance.signOutAllDevices();
  if (!res.ok && context.mounted)
    showAppSnack(context, res.message, error: true);
}

/// Settings hub: who you are and where you work at the top, then
/// Notifications, Appearance, Security and Account.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with WidgetsBindingObserver {
  /// Whether this phone lets the app show notifications (null while checking).
  bool? _push;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back from the phone's settings: show the real state.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPush();
  }

  Future<void> _checkPush() async {
    bool on;
    try {
      on = await PermissionService.instance
          .isGranted(AppPermission.notifications);
    } catch (_) {
      on = false; // no permission plugin (tests, unsupported platform)
    }
    // Switched on in the phone's settings: register this phone for pushes.
    if (on && _push == false) await PushService.instance.onSignedIn();
    if (mounted) setState(() => _push = on);
  }

  Future<void> _setPush(bool on) async {
    if (on) {
      // Ask the phone first. Once switched off in the phone's settings,
      // Android and iOS usually refuse to ask again, so then open the
      // settings (as turning off does); coming back re-checks.
      var ok = false;
      try {
        ok = await PermissionService.instance
            .requestNow(AppPermission.notifications);
      } catch (_) {
        ok = false;
      }
      if (ok) {
        await PushService.instance
            .onSignedIn(); // registers this phone for pushes
        await _checkPush();
        if (mounted) showAppSnack(context, tr('Notifications are on'));
        return;
      }
      if (!mounted) return;
      final go = await showConfirmDialog(
        context,
        title: tr('Turn on notifications?'),
        message: tr(
            'Phone settings will open so you can switch them on for this app.'),
        confirmLabel: tr('Open settings'),
        icon: Icons.notifications_active_outlined,
      );
      if (go) await openAppSettings();
      return;
    }
    // An app cannot take back its own permission: the phone's settings can.
    final go = await showConfirmDialog(
      context,
      title: tr('Turn off notifications?'),
      message: tr(
          'Phone settings will open so you can switch them off. Everything still shows in the Inbox.'),
      confirmLabel: tr('Open settings'),
      warning: true,
      icon: Icons.notifications_off_outlined,
    );
    if (go) await openAppSettings();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageScaffold(
      title: tr('Settings'),
      child: ListenableBuilder(
        listenable: Listenable.merge([
          ThemeManager.instance,
          LanguageManager.instance,
          AppLockService.instance,
          AuthService.instance
        ]),
        builder: (context, _) {
          final tm = ThemeManager.instance;
          final lock = AppLockService.instance;
          final auth = AuthService.instance;
          final user = auth.user;
          final org = auth.selectedOrganization;
          final multiOrg = auth.organizations.length > 1;
          final modeLabel = switch (tm.mode) {
            AppThemeMode.light => tr('Light'),
            AppThemeMode.dark => tr('Dark'),
            AppThemeMode.system => tr('System'),
          };
          final sizeLabel = tm.textScale < 0.95
              ? tr('Small')
              : (tm.textScale > 1.05 ? tr('Large') : tr('Default'));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              // ---- you, and the organization right under you
              if (user != null || org != null)
                FadeSlideIn(
                  child: GlassCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        if (user != null)
                          InkWell(
                            onTap: () => pushPage(context, const ProfilePage()),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  AppAvatar(
                                      name: user.fullName,
                                      imageUrl: user.photoUrl,
                                      size: 52),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(user.fullName,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: context.tt.titleMedium),
                                        Text(
                                          [
                                            user.designationName,
                                            user.employeeCode
                                          ]
                                              .whereType<String>()
                                              .where((e) => e.isNotEmpty)
                                              .join(' · '),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: context.tt.bodySmall,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(tr('View profile'),
                                            style: context.tt.labelMedium!
                                                .copyWith(
                                                    color: p.primary,
                                                    fontWeight:
                                                        FontWeight.w700)),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.chevron_right_rounded,
                                      color: p.textMuted),
                                ],
                              ),
                            ),
                          ),
                        if (user != null && org != null)
                          Divider(
                              height: 1,
                              indent: 14,
                              endIndent: 14,
                              color: p.hairline),
                        if (org != null)
                          InkWell(
                            onTap: () => showOrganizationDetails(context),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              child: Row(
                                children: [
                                  OrgLogo(
                                      name: org.name,
                                      url: org.logoUrl,
                                      size: 36),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(org.name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: context.tt.titleSmall),
                                        Text(
                                          multiOrg
                                              ? tr(
                                                  'Details and switch organization')
                                              : tr('Organization details'),
                                          style: context.tt.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                      multiOrg
                                          ? Icons.unfold_more_rounded
                                          : Icons.chevron_right_rounded,
                                      color: p.textMuted),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              _Heading(tr('Notifications')),
              _Group(children: [
                _Row(
                  icon: _push == false
                      ? Icons.notifications_off_outlined
                      : Icons.notifications_active_outlined,
                  title: tr('Push notifications'),
                  subtitle: _push == null
                      ? tr('Checking…')
                      : (_push!
                          ? tr('On for this phone')
                          : tr('Off: you will only see them in the Inbox')),
                  trailing: Switch(
                      value: _push ?? false,
                      onChanged: _push == null ? null : _setPush),
                ),
              ]),
              _Heading(tr('Appearance')),
              _Group(children: [
                _Row(
                  icon: Icons.palette_outlined,
                  title: tr('Theme and colours'),
                  value: '${tm.current.name} · $modeLabel',
                  onTap: () => pushPage(context, const AppearancePage()),
                  leading: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                        gradient: LinearGradient(colors: tm.current.gradient),
                        borderRadius: BorderRadius.circular(7)),
                  ),
                ),
                _Row(
                  icon: Icons.translate_rounded,
                  title: tr('Language'),
                  value: LanguageManager.instance.current.nativeName,
                  onTap: () => showLanguagePicker(context),
                ),
                _Row(
                  icon: Icons.format_size_rounded,
                  title: tr('Text size'),
                  value: sizeLabel,
                  onTap: () => _showTextSize(context),
                ),
              ]),
              _Heading(tr('Security')),
              _Group(children: [
                if (lock.supported)
                  _Row(
                    icon: lock.kind == BiometricKind.face
                        ? Icons.face_retouching_natural_rounded
                        : Icons.fingerprint_rounded,
                    title: tr('App lock'),
                    subtitle: '${tr('Unlock with')} ${lock.label}',
                    trailing: Switch(
                      value: lock.enabled,
                      onChanged: (v) async {
                        final ok = await lock.setEnabled(v);
                        if (!ok && context.mounted && v)
                          showAppSnack(
                              context, tr('Could not turn on app lock'),
                              error: true);
                      },
                    ),
                  ),
                _Row(
                    icon: Icons.password_rounded,
                    title: tr('Change password'),
                    onTap: () => pushPage(context, const ChangePasswordPage())),
                _Row(
                    icon: Icons.verified_user_outlined,
                    title: tr('Sign-in security'),
                    subtitle: tr('2-step sign-in, trusted devices'),
                    onTap: () => pushPage(context, const SecurityPage())),
                _Row(
                    icon: Icons.history_rounded,
                    title: tr('Activity log'),
                    subtitle: tr('Sign-ins and changes'),
                    onTap: () => pushPage(context, const SignInActivityPage())),
              ]),
              _Heading(tr('Account')),
              _Group(children: [
                _Row(
                    icon: Icons.help_outline_rounded,
                    title: tr('Help and about'),
                    onTap: () => _showAbout(context)),
                _Row(
                    icon: Icons.devices_other_rounded,
                    title: tr('Sign out of all devices'),
                    subtitle: tr('If you lost a phone'),
                    danger: true,
                    onTap: () => _signOutEverywhere(context)),
              ]),
              const SizedBox(height: 18),
              SoftButton(
                label: tr('Sign out'),
                icon: Icons.logout_rounded,
                danger: true,
                onPressed: () async {
                  final ok = await showConfirmDialog(context,
                      title: tr('Sign out?'),
                      message:
                          tr('You will need your password to sign in again.'),
                      confirmLabel: tr('Sign out'),
                      destructive: true,
                      icon: Icons.logout_rounded);
                  if (ok) await AuthService.instance.signOut();
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Small / Default / Large, applied at once.
Future<void> _showTextSize(BuildContext context) {
  const sizes = [(0.9, 'Small'), (1.0, 'Default'), (1.15, 'Large')];
  return showAppSheet<void>(
    context,
    title: tr('Text size'),
    builder: (ctx) => ListenableBuilder(
      listenable: ThemeManager.instance,
      builder: (ctx, _) {
        final tm = ThemeManager.instance;
        final cur =
            tm.textScale < 0.95 ? 0.9 : (tm.textScale > 1.05 ? 1.15 : 1.0);
        return Column(
          children: [
            for (final s in sizes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  onTap: () => tm.setTextScale(s.$1),
                  borderColor: cur == s.$1 ? ctx.pal.primary : null,
                  color: cur == s.$1 ? ctx.pal.primarySoft : null,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Text(tr('Aa'),
                          style: ctx.tt.titleMedium!.copyWith(
                              fontSize: 16 * s.$1,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(width: 14),
                      Expanded(child: Text(tr(s.$2), style: ctx.tt.titleSmall)),
                      if (cur == s.$1)
                        Icon(Icons.check_circle_rounded,
                            color: ctx.pal.primary),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

Future<void> _showAbout(BuildContext context) async {
  await showAppSheet<void>(
    context,
    title: tr('Help and about'),
    builder: (ctx) => Column(
      children: [
        Image.asset('assets/icons/icon_foreground.png', width: 72, height: 72),
        const SizedBox(height: 8),
        Text(tr('My Office HRMS'), style: ctx.tt.titleMedium),
        Text(tr('Employee self-service'), style: ctx.tt.bodySmall),
        const SizedBox(height: 16),
        Text(
            tr('For help with your account, raise a ticket in Helpdesk or contact your HR team.'),
            textAlign: TextAlign.center,
            style: ctx.tt.bodyMedium),
      ],
    ),
  );
}

/// Bottom sheet to pick English, Hindi or Marathi. Applies at once.
Future<void> showLanguagePicker(BuildContext context) {
  return showAppSheet<void>(
    context,
    title: tr('Language'),
    builder: (ctx) => ListenableBuilder(
      listenable: LanguageManager.instance,
      builder: (ctx, _) => Column(
        children: [
          for (final l in AppLanguage.all)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                onTap: () => LanguageManager.instance.select(l.code),
                borderColor: LanguageManager.instance.code == l.code
                    ? ctx.pal.primary
                    : null,
                color: LanguageManager.instance.code == l.code
                    ? ctx.pal.primarySoft
                    : null,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.nativeName, style: ctx.tt.titleSmall),
                          Text(l.name, style: ctx.tt.bodySmall),
                        ],
                      ),
                    ),
                    if (LanguageManager.instance.code == l.code)
                      Icon(Icons.check_circle_rounded, color: ctx.pal.primary),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
        child: Text(text.toUpperCase(),
            style: context.tt.labelSmall!.copyWith(
                letterSpacing: 1.1,
                fontWeight: FontWeight.w800,
                color: context.pal.textMuted)),
      );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 56, color: p.hairline),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(
      {required this.icon,
      required this.title,
      this.subtitle,
      this.value,
      this.onTap,
      this.trailing,
      this.leading,
      this.danger = false});
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? leading;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = danger ? p.danger : p.primary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            IconTile(icon: icon, color: color, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: context.tt.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                          color: danger ? p.danger : p.textPrimary)),
                  if (subtitle != null)
                    Text(subtitle!, style: context.tt.bodySmall),
                ],
              ),
            ),
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            if (value != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(value!,
                    style: context.tt.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              Icon(Icons.chevron_right_rounded, color: p.textMuted),
          ],
        ),
      ),
    );
  }
}
