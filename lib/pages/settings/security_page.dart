import 'package:flutter/material.dart';

import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/common_widgets.dart';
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
      title: 'Sign-in security',
      child: ApiLoader<MySecurity>(
        reloadKey: _epoch,
        loader: AuthService.instance.mySecurity,
        builder: (context, s, refresh) {
          final ruleText = switch (s.rule) {
            'REQUIRED' => tr(
                'Your company requires a code by email each time you sign in.'),
            'OPTIONAL' => tr('A code by email each time you sign in.'),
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
