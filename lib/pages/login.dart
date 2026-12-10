import 'dart:async';

import 'package:flutter/material.dart';

import '../common/common_widgets.dart';
import '../common/theme_manager.dart';
import '../config/api_service.dart';
import '../services/auth_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _auth = AuthService.instance;

  bool _obscure = true;
  bool _loading = false;
  ApiResult<dynamic>? _error;

  @override
  void initState() {
    super.initState();
    final msg = _auth.sessionMessage;
    if (msg != null) {
      _auth.sessionMessage = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showAppSnack(context, msg, error: true);
      });
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await _auth.login(_username.text, _password.text);
    if (!mounted) return;
    // On success the root switches to the app shell and disposes this page.
    if (!res.ok) {
      setState(() {
        _loading = false;
        _error = res;
      });
    }
  }

  Future<void> _forgot() async {
    final message = await showAppSheet<String>(
      context,
      title: 'Reset password',
      subtitle: 'Verify your email, then choose a new password',
      builder: (_) => const _ForgotPasswordFlow(),
    );
    if (message != null && mounted) showAppSnack(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final h = MediaQuery.sizeOf(context).height;
    final headerH = (h * 0.27).clamp(190.0, 260.0);
    return Scaffold(
      backgroundColor: p.bgBottom,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground()),
          // Gradient banner (teal -> blue -> purple) behind the wavy white sheet.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: headerH,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [p.accent, p.secondary, p.primary],
                ),
              ),
            ),
          ),
          Positioned(
            top: headerH * 0.42,
            left: 0,
            right: 0,
            bottom: 0,
            child: ClipPath(
              clipper: _WaveClipper(),
              child: ColoredBox(color: p.isDark ? p.sheet : Colors.white),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(26, headerH * 0.34, 26, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FadeSlideIn(
                        child: Column(
                          children: [
                            SizedBox(
                              width: 230,
                              height: 140,
                              child: CustomPaint(painter: _OfficePainter(p)),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('Office ', style: context.tt.displaySmall!.copyWith(fontSize: 28)),
                                ShaderMask(
                                  shaderCallback: (r) => LinearGradient(colors: [p.secondary, p.primary]).createShader(r),
                                  child: Text(
                                    'Management',
                                    style: context.tt.displaySmall!.copyWith(fontSize: 28, color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Manage Office \u2022 Team \u2022 Tasks \u2022 Leaves',
                              style: context.tt.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 26),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 150),
                        child: Form(
                          key: _form,
                          child: AutofillGroup(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AppTextField(
                                  controller: _username,
                                  label: 'Enter email or username',
                                  icon: Icons.mail_outline_rounded,
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: const [AutofillHints.username, AutofillHints.email],
                                  textInputAction: TextInputAction.next,
                                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your username or email' : null,
                                ),
                                const SizedBox(height: 14),
                                AppTextField(
                                  controller: _password,
                                  label: 'Enter password',
                                  icon: Icons.lock_outline_rounded,
                                  obscure: _obscure,
                                  autofillHints: const [AutofillHints.password],
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => _submit(),
                                  validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                                  suffix: IconButton(
                                    icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 20),
                                    onPressed: () => setState(() => _obscure = !_obscure),
                                  ),
                                ),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeOutCubic,
                                  child: _error == null
                                      ? const SizedBox(width: double.infinity)
                                      : Padding(
                                          padding: const EdgeInsets.only(top: 16),
                                          child: ApiBanner.result(_error!),
                                        ),
                                ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(onPressed: _loading ? null : _forgot, child: const Text('Forgot password?')),
                                ),
                                const SizedBox(height: 4),
                                GradientButton(
                                  label: 'Login',
                                  trailingIcon: Icons.arrow_forward_rounded,
                                  loading: _loading,
                                  onPressed: _submit,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft wave along the top edge of the white login sheet.
class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final w = size.width;
    return Path()
      ..moveTo(0, 46)
      ..cubicTo(w * 0.22, -6, w * 0.38, 4, w * 0.58, 34)
      ..cubicTo(w * 0.76, 62, w * 0.9, 40, w, 12)
      ..lineTo(w, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Small flat illustration: two office blocks and two trees.
class _OfficePainter extends CustomPainter {
  const _OfficePainter(this.p);
  final AppPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Paint fill(Color c) => Paint()..color = c;

    // soft backdrop blob + ground
    canvas.drawOval(Rect.fromLTWH(w * 0.04, h * 0.1, w * 0.92, h * 0.8), fill(p.primary.withValues(alpha: 0.10)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.1, h * 0.9, w * 0.8, 6), const Radius.circular(3)),
      fill(p.accent.withValues(alpha: 0.5)),
    );

    // side block (blue)
    final side = Rect.fromLTWH(w * 0.5, h * 0.3, w * 0.26, h * 0.6);
    canvas.drawRRect(RRect.fromRectAndRadius(side, const Radius.circular(4)), fill(p.secondary));
    // main block (purple)
    final main = Rect.fromLTWH(w * 0.3, h * 0.08, w * 0.24, h * 0.82);
    canvas.drawRRect(RRect.fromRectAndRadius(main, const Radius.circular(4)), fill(p.primary));
    // left low block
    final low = Rect.fromLTWH(w * 0.17, h * 0.45, w * 0.15, h * 0.45);
    canvas.drawRRect(RRect.fromRectAndRadius(low, const Radius.circular(4)), fill(p.primary.withValues(alpha: 0.7)));

    // windows
    final win = fill(Colors.white.withValues(alpha: 0.85));
    void windows(Rect r, int cols, int rows) {
      final cw = r.width / (cols * 2 + 1);
      final rh = r.height * 0.7 / (rows * 2);
      for (var i = 0; i < cols; i++) {
        for (var j = 0; j < rows; j++) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(r.left + cw * (1 + i * 2), r.top + 10 + rh * (j * 2), cw, rh),
              const Radius.circular(1.5),
            ),
            win,
          );
        }
      }
    }

    windows(main, 3, 5);
    windows(side, 2, 4);
    windows(low, 2, 2);

    // door
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(main.center.dx - 7, h * 0.9 - 16, 14, 16),
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      ),
      fill(Colors.white.withValues(alpha: 0.9)),
    );

    // trees
    void tree(double cx, double base, double r) {
      canvas.drawRect(Rect.fromLTWH(cx - 2, base - r * 0.9, 4, r * 0.9), fill(p.textSecondary.withValues(alpha: 0.6)));
      canvas.drawCircle(Offset(cx, base - r * 1.5), r, fill(p.accent));
      canvas.drawCircle(Offset(cx - r * 0.5, base - r * 1.1), r * 0.7, fill(p.accent.withValues(alpha: 0.8)));
      canvas.drawCircle(Offset(cx + r * 0.5, base - r * 1.1), r * 0.7, fill(p.accent.withValues(alpha: 0.8)));
    }

    tree(w * 0.1, h * 0.9, 15);
    tree(w * 0.86, h * 0.9, 17);
  }

  @override
  bool shouldRepaint(covariant _OfficePainter old) => old.p != p;
}

enum _Step { email, otp, reset }

/// Forgot-password flow: send-otp -> verify-otp (gate) -> forgot-password.
class _ForgotPasswordFlow extends StatefulWidget {
  const _ForgotPasswordFlow();

  @override
  State<_ForgotPasswordFlow> createState() => _ForgotPasswordFlowState();
}

class _ForgotPasswordFlowState extends State<_ForgotPasswordFlow> {
  static const _resendGrace = Duration(seconds: 30);

  final _auth = AuthService.instance;
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _newPass = TextEditingController();
  final _confirmPass = TextEditingController();

  _Step _step = _Step.email;
  bool _busy = false;
  bool _obscure = true;
  ApiResult<dynamic>? _result;
  String? _localError;
  int? _remainingAttempts;

  DateTime? _expiresAt;
  DateTime? _sentAt;
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void dispose() {
    _ticker?.cancel();
    _email.dispose();
    _otp.dispose();
    _newPass.dispose();
    _confirmPass.dispose();
    super.dispose();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      if (_step == _Step.reset && _expired) _restart('Verification expired');
    });
  }

  bool get _expired => _expiresAt != null && DateTime.now().isAfter(_expiresAt!);

  Duration get _untilExpiry {
    final e = _expiresAt;
    if (e == null) return Duration.zero;
    final d = e.difference(_now);
    return d.isNegative ? Duration.zero : d;
  }

  Duration get _untilResend {
    final s = _sentAt;
    if (s == null) return Duration.zero;
    final d = s.add(_resendGrace).difference(_now);
    return d.isNegative ? Duration.zero : d;
  }

  String _mmss(Duration d) => '${d.inMinutes}:${Fmt.two(d.inSeconds % 60)}';

  void _restart(String message) {
    _ticker?.cancel();
    setState(() {
      _step = _Step.email;
      _result = null;
      _localError = message;
      _remainingAttempts = null;
      _otp.clear();
      _newPass.clear();
      _confirmPass.clear();
    });
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _localError = 'Enter your email address');
      return;
    }
    setState(() {
      _busy = true;
      _localError = null;
      _result = null;
    });
    final res = await _auth.sendOtp(email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = res;
      if (res.ok) {
        _step = _Step.otp;
        _sentAt = DateTime.now();
        _now = DateTime.now();
        _expiresAt = res.data;
        _remainingAttempts = null;
        _otp.clear();
      }
    });
    if (res.ok) _startTicker();
  }

  Future<void> _verify() async {
    final code = _otp.text.trim();
    if (code.length != 6) {
      setState(() => _localError = 'Enter the 6-digit code');
      return;
    }
    setState(() {
      _busy = true;
      _localError = null;
      _result = null;
    });
    final res = await _auth.verifyOtp(_email.text, code);
    if (!mounted) return;
    if (res.ok) {
      setState(() {
        _busy = false;
        _result = res;
        _step = _Step.reset;
        _remainingAttempts = null;
      });
      return;
    }
    final lower = res.message.toLowerCase();
    final mustRestart = lower.contains('no otp found') ||
        lower.contains('has expired') ||
        lower.contains('maximum otp attempts');
    final remaining = Json.intOf(Json.map(res.rawData)['remaining_attempts']);
    setState(() {
      _busy = false;
      _result = res;
      _remainingAttempts = remaining;
      if (mustRestart) {
        _ticker?.cancel();
        _step = _Step.email;
        _otp.clear();
      }
    });
  }

  Future<void> _reset() async {
    if (_expired) {
      _restart('Verification expired');
      return;
    }
    if (_newPass.text.isEmpty || _confirmPass.text.isEmpty) {
      setState(() => _localError = 'Enter and confirm your new password');
      return;
    }
    setState(() {
      _busy = true;
      _localError = null;
      _result = null;
    });
    final res = await _auth.resetPassword(
      email: _email.text,
      newPassword: _newPass.text,
      confirmPassword: _confirmPass.text,
    );
    if (!mounted) return;
    if (res.ok) {
      _ticker?.cancel();
      Navigator.of(context).pop(res.message);
      return;
    }
    setState(() {
      _busy = false;
      _result = res;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _stepper(context),
        const SizedBox(height: 18),
        if (_result != null) ...[
          ApiBanner.result(_result!),
          if (_remainingAttempts != null) ...[
            const SizedBox(height: 10),
            Text(
              'Remaining attempts: $_remainingAttempts',
              style: context.tt.titleSmall!.copyWith(color: p.warning),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 16),
        ] else if (_localError != null) ...[
          ApiBanner(message: _localError!),
          const SizedBox(height: 16),
        ],
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: KeyedSubtree(key: ValueKey(_step), child: _body(context)),
        ),
      ],
    );
  }

  Widget _stepper(BuildContext context) {
    final p = context.pal;
    final idx = _step.index;
    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 5,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                color: i <= idx ? p.primary : p.textMuted.withValues(alpha: 0.25),
              ),
            ),
          ),
          if (i < 2) const SizedBox(width: 6),
        ],
      ],
    );
  }

  Widget _body(BuildContext context) {
    final p = context.pal;
    switch (_step) {
      case _Step.email:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Enter the email linked to your account. We will send a 6-digit code.', style: context.tt.bodyMedium),
            const SizedBox(height: 16),
            AppTextField(
              controller: _email,
              label: 'Email address',
              icon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _send(),
            ),
            const SizedBox(height: 18),
            GradientButton(label: 'Send code', loading: _busy, onPressed: _send),
          ],
        );
      case _Step.otp:
        final resendWait = _untilResend;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Enter the code sent to ${_email.text.trim()}.', style: context.tt.bodyMedium),
            const SizedBox(height: 16),
            AppTextField(
              controller: _otp,
              label: '6-digit code',
              icon: Icons.password_rounded,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _verify(),
            ),
            if (_expiresAt != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _untilExpiry == Duration.zero ? 'Code expired' : 'Code expires in ${_mmss(_untilExpiry)}',
                  style: context.tt.bodySmall!.copyWith(color: _untilExpiry == Duration.zero ? p.danger : p.textMuted),
                ),
              ),
            const SizedBox(height: 14),
            GradientButton(label: 'Verify code', loading: _busy, onPressed: _verify),
            const SizedBox(height: 10),
            TextButton(
              onPressed: (_busy || resendWait > Duration.zero) ? null : _send,
              child: Text(resendWait > Duration.zero ? 'Resend in ${_mmss(resendWait)}' : 'Resend code'),
            ),
          ],
        );
      case _Step.reset:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Choose a new password for ${_email.text.trim()}.', style: context.tt.bodyMedium),
            const SizedBox(height: 16),
            AppTextField(
              controller: _newPass,
              label: 'New password',
              icon: Icons.lock_outline_rounded,
              obscure: _obscure,
              textInputAction: TextInputAction.next,
              suffix: IconButton(
                icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 20),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _confirmPass,
              label: 'Confirm password',
              icon: Icons.lock_reset_rounded,
              obscure: _obscure,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _reset(),
            ),
            const SizedBox(height: 18),
            GradientButton(label: 'Reset password', loading: _busy, onPressed: _reset),
          ],
        );
    }
  }
}
