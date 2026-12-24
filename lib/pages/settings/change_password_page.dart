import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/common_widgets.dart';

/// Settings > Security > Change password (`accounts/change-password/`).
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key, this.required = false});

  /// Batch 57: opened because the company wants a new password.
  final bool required;

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _form = GlobalKey<FormState>();
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _show = false;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    final r = await AuthService.instance.changePassword(
      oldPassword: _old.text,
      newPassword: _new.text,
      confirmPassword: _confirm.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    // The company's password rules come back under errors.new_password.
    final why = r.errorLines.isNotEmpty ? r.errorLines.join('\n') : r.message;
    showAppSnack(context, r.ok ? tr('Password changed') : why, error: !r.ok);
    if (r.ok) {
      AuthService.instance.passwordChangeRequired = false;
      AuthService.instance.fetchProfile();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final eye = IconButton(
      icon: Icon(
          _show ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          color: p.textMuted),
      onPressed: () => setState(() => _show = !_show),
    );
    return PageScaffold(
      title: tr('Change password'),
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            if (widget.required)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GlassCard(
                  key: const ValueKey('password-required'),
                  color: Color.alphaBlend(
                      p.warning.withValues(alpha: 0.12), p.surface),
                  borderColor: p.warning.withValues(alpha: 0.5),
                  child: Text(
                      tr('Your company asks you to set a new password.'),
                      style: context.tt.bodyMedium),
                ),
              ),
            GlassCard(
              child: Column(
                children: [
                  AppTextField(
                    controller: _old,
                    label: tr('Current password'),
                    icon: Icons.lock_outline_rounded,
                    obscure: !_show,
                    suffix: eye,
                    validator: (v) => (v ?? '').isEmpty ? tr('Required') : null,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    controller: _new,
                    label: tr('New password'),
                    icon: Icons.password_rounded,
                    obscure: !_show,
                    validator: (v) {
                      final s = v ?? '';
                      if (s.length < 6) return tr('Use at least 6 characters');
                      if (s == _old.text)
                        return tr('Choose a different password');
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    controller: _confirm,
                    label: tr('Confirm new password'),
                    icon: Icons.password_rounded,
                    obscure: !_show,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    validator: (v) =>
                        v != _new.text ? tr('Passwords do not match') : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            GradientButton(
                label: tr('Update password'),
                loading: _busy,
                onPressed: _busy ? null : _submit),
          ],
        ),
      ),
    );
  }
}
