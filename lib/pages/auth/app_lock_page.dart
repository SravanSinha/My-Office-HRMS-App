import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/security/app_lock_service.dart';
import '../../core/theme/app_theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/common_widgets.dart';

/// Shown over the app when app lock is on and the app comes back after
/// a minute away (or on a cold start).
class AppLockPage extends StatefulWidget {
  const AppLockPage({super.key});

  @override
  State<AppLockPage> createState() => _AppLockPageState();
}

class _AppLockPageState extends State<AppLockPage> {
  final _lock = AppLockService.instance;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _lock.promptRequests.addListener(_autoPrompt);
    _lock.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoPrompt());
  }

  @override
  void dispose() {
    _lock.promptRequests.removeListener(_autoPrompt);
    _lock.removeListener(_changed);
    super.dispose();
  }

  /// Shows the phone's prompt on its own, but only once the app is really in
  /// front (a prompt asked for during the return animation is dropped by the
  /// phone, which left only the button).
  Future<void> _autoPrompt() async {
    if (!mounted || _lock.coverOnly) return;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted || _lock.coverOnly || !_lock.locked) return;
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    await _unlock();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() => _busy = true);
    await _lock.unlock();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _usePassword() async {
    if (_busy) return;
    setState(() => _busy = true);
    await _lock.signOutFromLock(AuthService.instance.signOut);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final user = AuthService.instance.user;
    final face = _lock.kind == BiometricKind.face;
    // Own status bar style: the lock screen is light (or dark) whatever header
    // style the page underneath uses.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Material(
        color: p.ground,
        // Expand: a loose Stack let the content shrink to its own width and
        // sit at the left edge.
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: -40,
              left: -60,
              right: -60,
              height: 320,
              child: CustomPaint(
                  painter:
                      RibbonPainter(color: p.primary.withValues(alpha: 0.07))),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: IntrinsicHeight(
                      // Full width, so the logo and name stay centred even if
                      // the page is ever given a loose width.
                      child: SizedBox(
                        width: double.infinity,
                        child: Column(
                          children: [
                            const Spacer(flex: 2),
                            Image.asset('assets/icons/icon_foreground.png',
                                width: 84, height: 84),
                            const SizedBox(height: 18),
                            if (user != null) ...[
                              AppAvatar(
                                  name: user.fullName,
                                  imageUrl: user.photoUrl,
                                  size: 64),
                              const SizedBox(height: 12),
                              Text(
                                  '${tr('Welcome back')}, ${user.fullName.split(' ').first}',
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  style: context.tt.titleLarge),
                            ] else
                              Text(tr('My Office HRMS'),
                                  style: context.tt.titleLarge),
                            const SizedBox(height: 6),
                            Text(tr('App is locked'),
                                style: context.tt.bodyMedium!
                                    .copyWith(color: p.textMuted)),
                            const Spacer(),
                            if (!_lock.coverOnly) ...[
                              PressScale(
                                onTap: _busy ? null : _unlock,
                                child: Container(
                                  width: 84,
                                  height: 84,
                                  decoration: BoxDecoration(
                                    color: p.primarySoft,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color:
                                            p.primary.withValues(alpha: 0.35),
                                        width: 1.5),
                                  ),
                                  child: Icon(
                                      face
                                          ? Icons
                                              .face_retouching_natural_rounded
                                          : Icons.fingerprint_rounded,
                                      size: 44,
                                      color: p.primary),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text('${tr('Unlock with')} ${_lock.label}',
                                  style: context.tt.titleSmall),
                              const Spacer(flex: 2),
                              TextButton(
                                  onPressed: _busy ? null : _usePassword,
                                  child: Text(tr('Use password instead'))),
                            ] else
                              const Spacer(flex: 2),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
