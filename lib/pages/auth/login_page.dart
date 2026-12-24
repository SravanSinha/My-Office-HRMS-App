import 'dart:async';

import 'package:flutter/material.dart';

import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/rating_widgets.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with WidgetsBindingObserver {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _auth = AuthService.instance;

  bool _obscure = true;
  bool _loading = false;

  /// The form card: scrolled fully into view when the keyboard opens.
  final _cardKey = GlobalKey();
  double _lastInset = 0;
  ApiResult<dynamic>? _error;

  // Batch 57: 2-step sign-in.
  TwoFactorChallenge? _challenge;
  final _code = TextEditingController();
  bool _trust = true;
  int _resendIn = 0;
  Timer? _resendTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final msg = _auth.sessionMessage;
    if (msg != null) {
      _auth.sessionMessage = null;
      // Shown on the card (signed out for being idle, by the company ...).
      _error = ApiResult<dynamic>.failure(msg);
    }
  }

  @override
  void didChangeMetrics() {
    // Runs while the keyboard animates. Once it has grown, bring the whole
    // card (both fields and the Sign in button) above it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final inset = MediaQuery.viewInsetsOf(context).bottom;
      final grew = inset > _lastInset;
      _lastInset = inset;
      final card = _cardKey.currentContext;
      if (grew && inset > 0 && card != null) {
        Scrollable.ensureVisible(
          card,
          alignment: 1.0,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _username.dispose();
    _password.dispose();
    _code.dispose();
    _resendTimer?.cancel();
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
      final ch = TwoFactorChallenge.of(res);
      setState(() {
        _loading = false;
        _error = ch == null ? res : null;
        _challenge = ch;
        _trust = true;
        _code.clear();
      });
      if (ch != null) _startResendTimer();
    }
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendIn = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resendIn = _resendIn > 0 ? _resendIn - 1 : 0);
      if (_resendIn == 0) t.cancel();
    });
  }

  Future<void> _verify() async {
    final ch = _challenge;
    if (ch == null || _loading) return;
    final code = _code.text.trim();
    if (code.length < 4) {
      setState(() => _error =
          ApiResult<dynamic>.failure(tr('Enter the code from the email.')));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await _auth.verifyTwoFactor(ch, code,
        username: _username.text, trust: _trust && ch.trustDays > 0);
    if (!mounted || res.ok) return;
    setState(() {
      _loading = false;
      _error = res;
      // 410: this sign-in expired. Back to the password step.
      if (res.statusCode == 410) _challenge = null;
    });
  }

  Future<void> _resend() async {
    final ch = _challenge;
    if (ch == null || _resendIn > 0) return;
    final r = await _auth.resendTwoFactor(ch);
    if (!mounted) return;
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      _startResendTimer();
    } else if (r.statusCode == 410) {
      setState(() => _challenge = null);
    }
  }

  void _backToPassword() {
    _resendTimer?.cancel();
    setState(() {
      _challenge = null;
      _error = null;
      _password.clear();
    });
  }

  /// The code step, in place of the password form.
  Widget _codeStep(BuildContext context) {
    final p = context.pal;
    final ch = _challenge!;
    return Column(
      key: const ValueKey('two-factor'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            TintIcon(
                icon: Icons.mark_email_read_outlined,
                color: p.primary,
                size: 40),
            const SizedBox(width: 12),
            Expanded(
                child:
                    Text(tr('Enter the code'), style: context.tt.titleLarge)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          ch.sentTo.isEmpty
              ? ch.message
              : '${tr('We sent a code to')} ${ch.sentTo}',
          style: context.tt.bodySmall,
        ),
        const SizedBox(height: 18),
        AppTextField(
          key: const ValueKey('two-factor-code'),
          controller: _code,
          label: tr('Code'),
          icon: Icons.pin_outlined,
          keyboardType: TextInputType.number,
          maxLength: 8,
          autofillHints: const [AutofillHints.oneTimeCode],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _verify(),
        ),
        if (ch.trustDays > 0)
          CheckboxListTile(
            key: const ValueKey('two-factor-trust'),
            value: _trust,
            onChanged: (v) => setState(() => _trust = v ?? false),
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
                '${tr('Trust this phone for')} ${ch.trustDays} ${tr('days')}',
                style: context.tt.bodyMedium),
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          child: _error == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 8),
                  child: ApiBanner.result(_error!)),
        ),
        const SizedBox(height: 8),
        GradientButton(
          key: const ValueKey('two-factor-verify'),
          label: tr('Verify'),
          trailingIcon: Icons.arrow_forward_rounded,
          loading: _loading,
          onPressed: _verify,
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Flexible(
              child: TextButton(
                onPressed: _loading ? null : _backToPassword,
                child: Text(tr('Back'),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            const Spacer(),
            Flexible(
              flex: 3,
              child: TextButton(
                key: const ValueKey('two-factor-resend'),
                onPressed: _resendIn > 0 || _loading ? null : _resend,
                child: Text(
                  _resendIn > 0
                      ? '${tr('Resend code')} (${_resendIn}s)'
                      : tr('Resend code'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _forgot() async {
    final message = await showAppSheet<String>(
      context,
      title: tr('Reset password'),
      subtitle: 'Verify your email, then choose a new password',
      builder: (_) => const _ForgotPasswordFlow(),
    );
    if (message != null && mounted) showAppSnack(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final h = MediaQuery.sizeOf(context).height;
    final headerH = (h * 0.36).clamp(250.0, 330.0);
    return Scaffold(
      backgroundColor: p.ground,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // Brand gradient with the logo ribbon behind the form.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: headerH + 40,
            child: Container(
              decoration: BoxDecoration(gradient: p.header),
              child: Stack(
                children: [
                  Positioned(
                    right: -80,
                    top: 10,
                    width: 360,
                    height: 220,
                    child: CustomPaint(
                        painter: RibbonPainter(
                            color: Colors.white.withValues(alpha: 0.12))),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FadeSlideIn(
                        child: Column(
                          children: [
                            Container(
                              width: 84,
                              height: 84,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.16),
                                      blurRadius: 24,
                                      offset: const Offset(0, 10))
                                ],
                              ),
                              child: Image.asset(
                                  'assets/icons/icon_foreground.png',
                                  fit: BoxFit.contain),
                            ),
                            const SizedBox(height: 16),
                            Text('My Office HRMS',
                                style: context.tt.headlineSmall!.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800)),
                            const SizedBox(height: 4),
                            Text(tr('Sign in to your workspace'),
                                style: context.tt.bodyMedium!.copyWith(
                                    color:
                                        Colors.white.withValues(alpha: 0.85))),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 150),
                        child: GlassCard(
                          key: _cardKey,
                          padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                          child: _challenge != null
                              ? _codeStep(context)
                              : Form(
                                  key: _form,
                                  child: AutofillGroup(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(tr('Welcome back'),
                                            style: context.tt.titleLarge),
                                        const SizedBox(height: 4),
                                        Text(
                                            tr('Use the username and password from your HR team.'),
                                            style: context.tt.bodySmall),
                                        const SizedBox(height: 18),
                                        AppTextField(
                                          controller: _username,
                                          label: tr('Username or email'),
                                          icon: Icons.person_outline_rounded,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          autofillHints: const [
                                            AutofillHints.username,
                                            AutofillHints.email
                                          ],
                                          textInputAction: TextInputAction.next,
                                          validator: (v) => (v == null ||
                                                  v.trim().isEmpty)
                                              ? tr(
                                                  'Enter your username or email')
                                              : null,
                                        ),
                                        const SizedBox(height: 14),
                                        AppTextField(
                                          controller: _password,
                                          label: tr('Password'),
                                          icon: Icons.lock_outline_rounded,
                                          obscure: _obscure,
                                          autofillHints: const [
                                            AutofillHints.password
                                          ],
                                          textInputAction: TextInputAction.done,
                                          onSubmitted: (_) => _submit(),
                                          validator: (v) =>
                                              (v == null || v.isEmpty)
                                                  ? tr('Enter your password')
                                                  : null,
                                          suffix: IconButton(
                                            icon: Icon(
                                                _obscure
                                                    ? Icons.visibility_outlined
                                                    : Icons
                                                        .visibility_off_outlined,
                                                size: 20,
                                                color: p.textMuted),
                                            onPressed: () => setState(
                                                () => _obscure = !_obscure),
                                          ),
                                        ),
                                        AnimatedSize(
                                          duration:
                                              const Duration(milliseconds: 250),
                                          curve: Curves.easeOutCubic,
                                          child: _error == null
                                              ? const SizedBox(
                                                  width: double.infinity)
                                              : Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          top: 16),
                                                  child: ApiService
                                                          .isOrganizationBlocked(
                                                              _error!.rawData)
                                                      ? _CompanyStatusCard(
                                                          result: _error!)
                                                      : ApiBanner.result(
                                                          _error!),
                                                ),
                                        ),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton(
                                              onPressed:
                                                  _loading ? null : _forgot,
                                              child:
                                                  Text(tr('Forgot password?'))),
                                        ),
                                        GradientButton(
                                          label: tr('Sign in'),
                                          trailingIcon:
                                              Icons.arrow_forward_rounded,
                                          loading: _loading,
                                          onPressed: _submit,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.verified_user_outlined,
                              size: 14, color: p.textMuted),
                          const SizedBox(width: 6),
                          Text(tr('Secure sign-in'),
                              style: context.tt.labelSmall!
                                  .copyWith(color: p.textMuted)),
                        ],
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

  bool get _expired =>
      _expiresAt != null && DateTime.now().isAfter(_expiresAt!);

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
                color:
                    i <= idx ? p.primary : p.textMuted.withValues(alpha: 0.25),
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
            Text(
                'Enter the email linked to your account. We will send a 6-digit code.',
                style: context.tt.bodyMedium),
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
            GradientButton(
                label: 'Send code', loading: _busy, onPressed: _send),
          ],
        );
      case _Step.otp:
        final resendWait = _untilResend;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Enter the code sent to ${_email.text.trim()}.',
                style: context.tt.bodyMedium),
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
                  _untilExpiry == Duration.zero
                      ? 'Code expired'
                      : 'Code expires in ${_mmss(_untilExpiry)}',
                  style: context.tt.bodySmall!.copyWith(
                      color: _untilExpiry == Duration.zero
                          ? p.danger
                          : p.textMuted),
                ),
              ),
            const SizedBox(height: 14),
            GradientButton(
                label: 'Verify code', loading: _busy, onPressed: _verify),
            const SizedBox(height: 10),
            TextButton(
              onPressed: (_busy || resendWait > Duration.zero) ? null : _send,
              child: Text(resendWait > Duration.zero
                  ? 'Resend in ${_mmss(resendWait)}'
                  : 'Resend code'),
            ),
          ],
        );
      case _Step.reset:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Choose a new password for ${_email.text.trim()}.',
                style: context.tt.bodyMedium),
            const SizedBox(height: 16),
            AppTextField(
              controller: _newPass,
              label: 'New password',
              icon: Icons.lock_outline_rounded,
              obscure: _obscure,
              textInputAction: TextInputAction.next,
              suffix: IconButton(
                icon: Icon(
                    _obscure
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    size: 20),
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
            GradientButton(
                label: 'Reset password', loading: _busy, onPressed: _reset),
          ],
        );
    }
  }
}

/// Login refused because the company is suspended or closed.
class _CompanyStatusCard extends StatelessWidget {
  const _CompanyStatusCard({required this.result});
  final ApiResult<dynamic> result;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final st = Json.map(Json.map(result.rawData)['organization_status']);
    final status = (Json.str(st['status']) ?? '').toUpperCase();
    final closed = status == 'CLOSED';
    final name = Json.str(st['name']);
    final reason = Json.str(st['reason']);
    final message = Json.str(st['message']) ?? result.message;
    return Container(
      key: const ValueKey('company-status'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
                color: p.danger.withValues(alpha: 0.14),
                shape: BoxShape.circle),
            child: Icon(
                closed
                    ? Icons.domain_disabled_rounded
                    : Icons.pause_circle_outline_rounded,
                color: p.danger,
                size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  closed
                      ? tr('Company account closed')
                      : tr('Company account suspended'),
                  style: context.tt.titleSmall!.copyWith(color: p.danger),
                ),
                if (name != null) Text(name, style: context.tt.bodySmall),
                const SizedBox(height: 6),
                Text(message, style: context.tt.bodyMedium),
                if (reason != null && reason != message) ...[
                  const SizedBox(height: 4),
                  Text('${tr('Reason')}: $reason', style: context.tt.bodySmall),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
