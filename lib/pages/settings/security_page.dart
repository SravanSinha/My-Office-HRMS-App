import 'package:flutter/material.dart';

import '../../core/navigation.dart';
import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../services/auth_service.dart';
import '../../services/google_auth.dart';
import '../../widgets/common_widgets.dart';
import 'authenticator_pages.dart';
import 'change_password_page.dart';

/// Settings > Sign-in security (batch 57): 2-step sign-in and trusted devices.
class SecurityPage extends StatefulWidget {
  const SecurityPage({super.key});

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  int _epoch = 0;
  bool _busy = false;

  void _reload() => setState(() => _epoch++);

  /// Turning 2-step on or off needs the password.
  Future<void> _toggle(bool enable) async {
    final password = await showAppSheet<String>(
      context,
      title:
          enable ? tr('Turn on 2-step sign-in') : tr('Turn off 2-step sign-in'),
      subtitle: tr('Enter your password to confirm'),
      builder: (_) => const _PasswordSheet(),
    );
    if (password == null || !mounted) return;
    setState(() => _busy = true);
    final r = await AuthService.instance
        .setTwoFactor(enable: enable, password: password);
    if (!mounted) return;
    setState(() => _busy = false);
    final why = r.errorLines.isNotEmpty ? r.errorLines.join('\n') : r.message;
    showAppSnack(context, r.ok ? r.message : why, error: !r.ok);
    if (r.ok) _reload();
  }

  Future<String?> _askPassword(String title) => showAppSheet<String>(
        context,
        title: title,
        subtitle: tr('Enter your password to confirm'),
        builder: (_) => const _PasswordSheet(),
      );

  void _done(ApiResult<dynamic> r) {
    final why = r.errorLines.isNotEmpty ? r.errorLines.join('\n') : r.message;
    showAppSnack(context, r.ok ? r.message : why, error: !r.ok);
  }

  /// Batch 61: authenticator app setup (password first, unless the login
  /// has none because it signed up with Google).
  Future<void> _setupApp(MySecurity s) async {
    String? password;
    if (s.hasPassword) {
      password = await _askPassword(tr('Set up authenticator app'));
      if (password == null || !mounted) return;
    }
    setState(() => _busy = true);
    final r = await AuthService.instance.startAppSetup(password: password);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok || r.data == null) return _done(r);
    final on = await pushPage<bool>(context, AuthenticatorSetupPage(setup: r.data!));
    if (on == true && mounted) {
      showAppSnack(context, 'Authenticator app is on');
      _reload();
    }
  }

  Future<void> _newCodes(MySecurity s) async {
    final ok = await showConfirmDialog(
      context,
      title: tr('Make new recovery codes?'),
      message: tr('Your old recovery codes will stop working.'),
      confirmLabel: tr('Make new codes'),
      icon: Icons.key_rounded,
    );
    if (ok != true || !mounted) return;
    String? password;
    if (s.hasPassword) {
      password = await _askPassword(tr('New recovery codes'));
      if (password == null || !mounted) return;
    }
    setState(() => _busy = true);
    final r = await AuthService.instance.newRecoveryCodes(password: password);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return _done(r);
    await pushPage<void>(
      context,
      Builder(builder: (ctx) => RecoveryCodesPage(codes: r.data ?? const [], onDone: () => Navigator.of(ctx).pop())),
    );
    if (mounted) _reload();
  }

  Future<void> _disableApp(MySecurity s) async {
    final got = await showAppSheet<(String?, String)>(
      context,
      title: tr('Turn off authenticator app'),
      subtitle: tr('Codes will come by email instead.'),
      builder: (_) => _DisableSheet(askPassword: s.hasPassword),
    );
    if (got == null || !mounted) return;
    setState(() => _busy = true);
    final r = await AuthService.instance.disableApp(password: got.$1, code: got.$2);
    if (!mounted) return;
    setState(() => _busy = false);
    _done(r);
    if (r.ok) _reload();
  }

  /// Batch 61b: link Google from here (e.g. after a login email change).
  Future<void> _connectGoogle() async {
    setState(() => _busy = true);
    final r = await AuthService.instance.connectGoogle();
    if (!mounted) return;
    setState(() => _busy = false);
    if (r == null) return;
    switch (r.kind) {
      case GoogleConnectKind.linked:
        showAppSnack(context, 'Google account linked');
        _reload();
      case GoogleConnectKind.otherAccount:
        showAppSnack(context, tr('{0} is not your login email. Pick the Google account with your login email.', [r.detail]),
            error: true);
      case GoogleConnectKind.needsCode:
        showAppSnack(context,
            'Your 2-step rule needs a code. Sign out, then use "Continue with Google" once on the sign-in screen to link it.',
            error: true);
      case GoogleConnectKind.failed:
        showAppSnack(context, r.detail, error: true);
    }
  }

  Future<void> _unlinkGoogle() async {
    final password = await _askPassword(tr('Remove Google sign-in'));
    if (password == null || !mounted) return;
    setState(() => _busy = true);
    final r = await AuthService.instance.unlinkGoogle(password: password);
    if (!mounted) return;
    setState(() => _busy = false);
    _done(r);
    if (r.ok) _reload();
  }

  Future<void> _forget(TrustedDevice? d) async {
    final ok = await showConfirmDialog(
      context,
      title: d == null ? tr('Forget all devices?') : tr('Forget this device?'),
      message: tr('It will need the emailed code at the next sign-in.'),
      confirmLabel: tr('Forget'),
      destructive: true,
      icon: Icons.phonelink_erase_rounded,
    );
    if (ok != true || !mounted) return;
    final r = await AuthService.instance.forgetDevice(deviceId: d?.id);
    if (!mounted) return;
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageScaffold(
      title: tr('Sign-in security'),
      child: ApiLoader<MySecurity>(
        reloadKey: _epoch,
        loader: AuthService.instance.mySecurity,
        builder: (context, s, refresh) {
          final ruleText = switch (s.rule) {
            'REQUIRED' => s.method == 'APP'
                ? tr('Your company requires a code from your authenticator app each time you sign in.')
                : tr('Your company requires a code by email each time you sign in.'),
            'OPTIONAL' => s.method == 'APP'
                ? tr('A code from your authenticator app each time you sign in.')
                : tr('A code by email each time you sign in.'),
            _ => tr('Your company has not turned on 2-step sign-in.'),
          };
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              GlassCard(
                padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading:
                          Icon(Icons.verified_user_outlined, color: p.primary),
                      title: Text(tr('2-step sign-in'),
                          style: context.tt.titleSmall),
                      subtitle: Text(ruleText, style: context.tt.bodySmall),
                      // The switch only when the company lets each person choose.
                      trailing: s.canChoose
                          ? Switch(
                              key: const ValueKey('two-factor-switch'),
                              value: s.myChoice,
                              onChanged: _busy ? null : _toggle)
                          : Text(s.twoFactorOn ? tr('On') : tr('Off'),
                              style: context.tt.labelLarge!
                                  .copyWith(color: p.textMuted)),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.password_rounded, color: p.primary),
                      title: Text(tr('Change password'),
                          style: context.tt.titleSmall),
                      subtitle: s.passwordChangedAt == null
                          ? null
                          : Text(
                              '${tr('Last changed')} ${Fmt.date(s.passwordChangedAt!.toLocal())}',
                              style: context.tt.bodySmall),
                      trailing:
                          Icon(Icons.chevron_right_rounded, color: p.textMuted),
                      onTap: () => pushPage<void>(
                          context,
                          ChangePasswordPage(
                              required: s.passwordChangeRequired)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                key: const ValueKey('security-tier'),
                s.tier == 'EMPLOYEE' ? tr('The employee rule applies to you.') : tr('The admin 2-step rule applies to you.'),
                style: context.tt.bodySmall!.copyWith(color: p.textMuted),
              ),
              if (s.appAllowed || s.appConfigured) ...[
                const SizedBox(height: 16),
                SectionHeader(title: tr('Authenticator app')),
                GlassCard(
                  key: const ValueKey('authenticator-card'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.phonelink_lock_rounded, color: p.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    s.appConfigured ? tr('Codes come from your authenticator app') : tr('Use an app instead of email codes'),
                                    style: context.tt.titleSmall),
                                const SizedBox(height: 2),
                                Text(
                                  s.appConfigured
                                      ? [
                                          if (s.appSince != null) tr('On since {0}', [Fmt.date(s.appSince!.toLocal())]),
                                          tr('{0} recovery codes left', [s.recoveryCodesLeft]),
                                        ].join(' · ')
                                      : tr('Google Authenticator, Microsoft Authenticator or any similar app. Works without internet.'),
                                  style: context.tt.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (!s.appConfigured)
                        GradientButton(
                          key: const ValueKey('authenticator-setup'),
                          label: tr('Set up'),
                          icon: Icons.qr_code_2_rounded,
                          loading: _busy,
                          onPressed: () => _setupApp(s),
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: SoftButton(
                                key: const ValueKey('recovery-new'),
                                label: tr('New recovery codes'),
                                icon: Icons.key_rounded,
                                onPressed: _busy ? null : () => _newCodes(s),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SoftButton(
                                key: const ValueKey('authenticator-off'),
                                label: tr('Turn off'),
                                icon: Icons.power_settings_new_rounded,
                                danger: true,
                                onPressed: _busy ? null : () => _disableApp(s),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
              if (s.googleAvailable || s.googleLinked) ...[
                const SizedBox(height: 16),
                SectionHeader(title: tr('Google')),
                GlassCard(
                  key: const ValueKey('google-card'),
                  padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.account_circle_outlined, color: p.primary),
                    title: Text(s.googleLinked ? tr('Google account linked') : tr('Google account not linked'),
                        style: context.tt.titleSmall),
                    subtitle: Text(
                      s.googleLinked
                          ? (s.hasPassword
                              ? tr('You can sign in with Google or your password.')
                              : tr('Set a password first (Forgot password on the sign-in screen), then you can remove Google sign-in.'))
                          : tr('Link Google to sign in with one tap. Use the Google account with your login email.'),
                      style: context.tt.bodySmall,
                    ),
                    trailing: s.googleLinked && s.hasPassword
                        ? TextButton(
                            key: const ValueKey('google-remove'),
                            onPressed: _busy ? null : _unlinkGoogle,
                            style: TextButton.styleFrom(foregroundColor: p.danger),
                            child: Text(tr('Remove')),
                          )
                        : !s.googleLinked && GoogleAuth.instance.available
                            ? TextButton(
                                key: const ValueKey('google-connect'),
                                onPressed: _busy ? null : _connectGoogle,
                                child: Text(tr('Connect')),
                              )
                            : null,
                  ),
                ),
              ],
              if (s.devices.isNotEmpty || s.trustDays > 0) ...[
                const SizedBox(height: 16),
                SectionHeader(title: tr('Trusted devices')),
                Text(tr('These skip the emailed code until the date shown.'),
                    style: context.tt.bodySmall),
                const SizedBox(height: 10),
                if (s.devices.isEmpty)
                  GlassCard(
                      child: Text(tr('No trusted devices.'),
                          style: context.tt.bodyMedium))
                else ...[
                  GlassCard(
                    padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                    child: Column(
                      children: [
                        for (final (i, d) in s.devices.indexed) ...[
                          if (i > 0) const Divider(height: 1),
                          ListTile(
                            key: ValueKey('device-${d.id}'),
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                                d.name.contains('Android') ||
                                        d.name.contains('iPhone')
                                    ? Icons.smartphone_rounded
                                    : Icons.computer_rounded,
                                color: p.textMuted),
                            title:
                                Text(tr(d.name), style: context.tt.titleSmall),
                            subtitle: d.expiresAt == null
                                ? null
                                : Text(
                                    '${tr('Until')} ${Fmt.date(d.expiresAt!.toLocal())}',
                                    style: context.tt.bodySmall),
                            trailing: TextButton(
                              onPressed: () => _forget(d),
                              style: TextButton.styleFrom(
                                  foregroundColor: p.danger),
                              child: Text(tr('Forget')),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SoftButton(
                      label: tr('Forget all devices'),
                      icon: Icons.phonelink_erase_rounded,
                      danger: true,
                      onPressed: () => _forget(null)),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet();

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _done() {
    if (_c.text.isEmpty) return;
    Navigator.of(context).pop(_c.text);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppTextField(
          key: const ValueKey('confirm-password'),
          controller: _c,
          label: tr('Password'),
          icon: Icons.lock_outline_rounded,
          obscure: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _done(),
        ),
        const SizedBox(height: 16),
        GradientButton(
            key: const ValueKey('confirm-password-ok'),
            label: tr('Confirm'),
            onPressed: _done),
      ],
    );
  }
}


/// Turn off the authenticator app: the password (if the login has one) and
/// a code from the app or a recovery code.
class _DisableSheet extends StatefulWidget {
  const _DisableSheet({required this.askPassword});
  final bool askPassword;

  @override
  State<_DisableSheet> createState() => _DisableSheetState();
}

class _DisableSheetState extends State<_DisableSheet> {
  final _password = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  void _done() {
    if ((widget.askPassword && _password.text.isEmpty) || _code.text.trim().length < 6) return;
    Navigator.of(context).pop((widget.askPassword ? _password.text : null, _code.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.askPassword) ...[
          AppTextField(
            key: const ValueKey('disable-password'),
            controller: _password,
            label: tr('Password'),
            icon: Icons.lock_outline_rounded,
            obscure: true,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
        ],
        AppTextField(
          key: const ValueKey('disable-code'),
          controller: _code,
          label: tr('Code from the app, or a recovery code'),
          icon: Icons.pin_outlined,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _done(),
        ),
        const SizedBox(height: 16),
        GradientButton(key: const ValueKey('disable-ok'), label: tr('Turn off'), onPressed: _done),
      ],
    );
  }
}
