import 'dart:async';

import 'package:flutter/material.dart';

import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../services/auth_service.dart';
import '../../services/google_auth.dart';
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

  /// Batch 61: the recovery-code box instead of the 6-digit code.
  bool _recovery = false;

  /// The name the code step remembers this device under: the username, or
  /// the Google email after "Continue with Google".
  String _loginName = '';
  bool _googleBusy = false;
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
    _loginName = _username.text;
    final res = await _auth.login(_username.text, _password.text);
    if (!mounted) return;
    _afterSignIn(res);
  }

  /// On success the root switches to the app shell and disposes this page.
  void _afterSignIn(ApiResult<dynamic> res) {
    if (res.ok) return;
    final ch = TwoFactorChallenge.of(res);
    setState(() {
      _loading = false;
      _googleBusy = false;
      _error = ch == null ? res : null;
      _challenge = ch;
      _trust = true;
      _recovery = false;
      _code.clear();
    });
    if (ch != null && !ch.isApp) _startResendTimer();
  }

  /// "Continue with Google" (batch 61).
  Future<void> _google() async {
    if (_loading || _googleBusy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _googleBusy = true;
      _error = null;
    });
    final res = await _auth.loginWithGoogle();
    if (!mounted) return;
    if (res == null) {
      setState(() => _googleBusy = false); // closed the Google picker
      return;
    }
    _loginName = _auth.googleEmail ?? '';
    _afterSignIn(res);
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
      setState(() => _error = ApiResult<dynamic>.failure(_recovery
          ? tr('Enter one of your recovery codes.')
          : ch.isApp
              ? tr('Enter the code from your authenticator app.')
              : tr('Enter the code from the email.')));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await _auth.verifyTwoFactor(ch, code,
        username: _loginName, trust: _trust && ch.trustDays > 0, recovery: _recovery);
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

  /// On an authenticator sign-in: "Send code by email instead".
  Future<void> _sendByEmail() async {
    final ch = _challenge;
    if (ch == null || _loading) return;
    setState(() => _loading = true);
    final r = await _auth.resendTwoFactor(ch, byEmail: true);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.statusCode == 410) {
        _challenge = null;
        _error = r;
        return;
      }
      // 502: the email could not be sent; the step stays on email so
      // "Resend code" can try again.
      if (r.ok || r.statusCode == 502) {
        _challenge = ch.byEmail(r);
        _recovery = false;
        _code.clear();
        _error = null;
      }
    });
    if (r.ok) {
      _startResendTimer();
      showAppSnack(context, r.message);
    } else if (r.statusCode != 502 && r.statusCode != 410) {
      showAppSnack(context, r.message, error: true);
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
                icon: _recovery
                    ? Icons.key_rounded
                    : ch.isApp
                        ? Icons.phonelink_lock_rounded
                        : Icons.mark_email_read_outlined,
                color: p.primary,
                size: 40),
            const SizedBox(width: 12),
            Expanded(
                child: Text(_recovery ? tr('Use a recovery code') : tr('Enter the code'),
                    style: context.tt.titleLarge)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          key: const ValueKey('two-factor-hint'),
          _recovery
              ? tr('Each recovery code works once.')
              : ch.isApp
                  ? tr('Enter the code from your authenticator app')
                  : !ch.emailSent
                      ? tr('We could not send the code by email. Tap "Resend code" to try again.')
                      : ch.sentTo.isEmpty
                          ? ch.message
                          : '${tr('We sent a code to')} ${ch.sentTo}',
          style: context.tt.bodySmall!.copyWith(color: !_recovery && !ch.isApp && !ch.emailSent ? p.danger : null),
        ),
        const SizedBox(height: 18),
        AppTextField(
          key: ValueKey(_recovery ? 'two-factor-recovery' : 'two-factor-code'),
          controller: _code,
          label: _recovery ? tr('Recovery code') : tr('Code'),
          icon: _recovery ? Icons.key_rounded : Icons.pin_outlined,
          keyboardType: _recovery ? TextInputType.visiblePassword : TextInputType.number,
          maxLength: _recovery ? 24 : 8,
          autofillHints: _recovery ? null : const [AutofillHints.oneTimeCode],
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
            if (!ch.isApp && !_recovery)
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
        if (ch.canSwitchToEmail && !_recovery)
          TextButton.icon(
            key: const ValueKey('two-factor-by-email'),
            onPressed: _loading ? null : _sendByEmail,
            icon: const Icon(Icons.mail_outline_rounded, size: 18),
            label: Text(tr('Send code by email instead'), maxLines: 2, textAlign: TextAlign.center),
          ),
        if (ch.canUseRecovery)
          TextButton.icon(
            key: const ValueKey('two-factor-use-recovery'),
            onPressed: _loading
                ? null
                : () => setState(() {
                      _recovery = !_recovery;
                      _code.clear();
                      _error = null;
                    }),
            icon: Icon(_recovery ? Icons.pin_outlined : Icons.key_rounded, size: 18),
            label: Text(
              _recovery
                  ? (ch.isApp ? tr('Use the code from my app') : tr('Use the emailed code'))
                  : tr('Use a recovery code'),
              maxLines: 2,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  Future<void> _forgot() async {
    final message = await showAppSheet<String>(
      context,
      title: tr('Reset password'),
      subtitle: tr('Verify your email, then choose a new password'),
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
                            Text(tr('My Office HRMS'),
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
                                        if (GoogleAuth.instance.available) ...[
                                          const SizedBox(height: 14),
                                          const _OrDivider(),
                                          const SizedBox(height: 14),
                                          _GoogleButton(busy: _googleBusy, onPressed: _loading ? null : _google),
                                        ],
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
  final _appCode = TextEditingController();

  /// Batch 64: the account has an authenticator app, so the reset needs its
  /// code (or a recovery code) too.
  bool _secondStep = false;
  bool _useRecovery = false;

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
    _appCode.dispose();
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
      _appCode.clear();
      _secondStep = false;
      _useRecovery = false;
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
        _secondStep = Json.boolOf(Json.map(Json.map(res.data)['second_step'])['required'], false);
        _useRecovery = false;
        _appCode.clear();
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
    if (_secondStep && _appCode.text.trim().isEmpty) {
      setState(() => _localError = _useRecovery
          ? 'Enter one of your recovery codes.'
          : 'Enter the 6-digit code from your authenticator app.');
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
      appCode: _secondStep && !_useRecovery ? _appCode.text : null,
      recoveryCode: _secondStep && _useRecovery ? _appCode.text : null,
    );
    if (!mounted) return;
    if (res.ok) {
      _ticker?.cancel();
      Navigator.of(context).pop(res.message);
      return;
    }
    final data = Json.map(res.rawData);
    final left = Json.intOf(data['remaining_attempts']);
    if (left != null && left <= 0) {
      // 5 wrong codes: the email code is gone, start again.
      _restart(res.message);
      return;
    }
    setState(() {
      _busy = false;
      _result = res;
      // The server asked for the app code we did not know about.
      if (Json.boolOf(Json.map(data['second_step'])['required'], false)) _secondStep = true;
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
              tr('Remaining attempts: {0}', [_remainingAttempts]),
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
                tr('Enter the email linked to your account. We will send a 6-digit code.'),
                style: context.tt.bodyMedium),
            const SizedBox(height: 16),
            AppTextField(
              controller: _email,
              label: tr('Email address'),
              icon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _send(),
            ),
            const SizedBox(height: 18),
            GradientButton(
                label: tr('Send code'), loading: _busy, onPressed: _send),
          ],
        );
      case _Step.otp:
        final resendWait = _untilResend;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('Enter the code sent to {0}.', [_email.text.trim()]),
                style: context.tt.bodyMedium),
            const SizedBox(height: 16),
            AppTextField(
              controller: _otp,
              label: tr('6-digit code'),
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
                label: tr('Verify code'), loading: _busy, onPressed: _verify),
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
            Text(tr('Choose a new password for {0}.', [_email.text.trim()]),
                style: context.tt.bodyMedium),
            const SizedBox(height: 16),
            if (_secondStep) ...[
              AppTextField(
                key: ValueKey(_useRecovery ? 'reset-recovery' : 'reset-app-code'),
                controller: _appCode,
                label: _useRecovery ? tr('Recovery code') : tr('Code from your authenticator app'),
                icon: _useRecovery ? Icons.key_rounded : Icons.phonelink_lock_rounded,
                keyboardType: _useRecovery ? TextInputType.text : TextInputType.number,
                maxLength: _useRecovery ? 20 : 6,
                textInputAction: TextInputAction.next,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const ValueKey('reset-switch-code'),
                  onPressed: () => setState(() {
                    _useRecovery = !_useRecovery;
                    _appCode.clear();
                  }),
                  child: Text(_useRecovery ? tr('Use the code from my app') : tr('Use a recovery code instead')),
                ),
              ),
              const SizedBox(height: 6),
            ],
            AppTextField(
              controller: _newPass,
              label: tr('New password'),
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
              label: tr('Confirm password'),
              icon: Icons.lock_reset_rounded,
              obscure: _obscure,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _reset(),
            ),
            const SizedBox(height: 18),
            GradientButton(
                label: tr('Reset password'), loading: _busy, onPressed: _reset),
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


class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      children: [
        Expanded(child: Divider(color: p.hairline)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(tr('or'), style: context.tt.labelMedium!.copyWith(color: p.textMuted)),
        ),
        Expanded(child: Divider(color: p.hairline)),
      ],
    );
  }
}

/// White "Continue with Google" button with a four-colour G.
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.busy, required this.onPressed});
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SizedBox(
      height: 50,
      child: OutlinedButton(
        key: const ValueKey('google-sign-in'),
        onPressed: busy ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: p.surface,
          foregroundColor: p.textPrimary,
          side: BorderSide(color: p.hairline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: p.primary))
            else
              const _GoogleG(),
            const SizedBox(width: 10),
            Flexible(
              child: Text(tr('Continue with Google'),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.labelLarge!.copyWith(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleG extends StatelessWidget {
  const _GoogleG();

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: 20, height: 20, child: CustomPaint(painter: _GPainter()));
  }
}

class _GPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final stroke = w * 0.2;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, w - stroke, w - stroke);
    Paint arc(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    const deg = 3.14159265 / 180;
    canvas.drawArc(rect, -40 * deg, -80 * deg, false, arc(const Color(0xFFEA4335))); // red, top
    canvas.drawArc(rect, -120 * deg, -100 * deg, false, arc(const Color(0xFFFBBC05))); // yellow, left
    canvas.drawArc(rect, 140 * deg, -95 * deg, false, arc(const Color(0xFF34A853))); // green, bottom
    canvas.drawArc(rect, 45 * deg, -45 * deg, false, arc(const Color(0xFF4285F4))); // blue, right
    canvas.drawRect(Rect.fromLTWH(w / 2, w / 2 - stroke / 2, w / 2, stroke), Paint()..color = const Color(0xFF4285F4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
