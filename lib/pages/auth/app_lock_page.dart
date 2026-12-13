import 'package:flutter/material.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() => _busy = true);
    await _lock.unlock();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _usePassword() async {
    _lock.clearLock();
    await AuthService.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final user = AuthService.instance.user;
    final face = _lock.kind == BiometricKind.face;
    return Material(
      color: p.ground,
      child: Stack(
        children: [
          Positioned(
            top: -40,
            left: -60,
            right: -60,
            height: 320,
            child: CustomPaint(painter: RibbonPainter(color: p.primary.withValues(alpha: 0.07))),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  Image.asset('assets/icons/icon_foreground.png', width: 84, height: 84),
                  const SizedBox(height: 18),
                  if (user != null) ...[
                    AppAvatar(name: user.fullName, imageUrl: user.photoUrl, size: 64),
                    const SizedBox(height: 12),
                    Text('${tr('Welcome back')}, ${user.fullName.split(' ').first}', style: context.tt.titleLarge),
                  ] else
                    Text('My Office HRMS', style: context.tt.titleLarge),
                  const SizedBox(height: 6),
                  Text(tr('App is locked'), style: context.tt.bodyMedium!.copyWith(color: p.textMuted)),
                  const Spacer(),
                  PressScale(
                    onTap: _busy ? null : _unlock,
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: p.primarySoft,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.primary.withValues(alpha: 0.35), width: 1.5),
                      ),
                      child: Icon(face ? Icons.face_retouching_natural_rounded : Icons.fingerprint_rounded, size: 44, color: p.primary),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('${tr('Unlock with')} ${_lock.label}', style: context.tt.titleSmall),
                  const Spacer(flex: 2),
                  TextButton(onPressed: _usePassword, child: Text(tr('Use password instead'))),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
