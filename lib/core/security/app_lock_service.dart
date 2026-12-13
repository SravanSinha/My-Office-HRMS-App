import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kind of biometric the phone offers, used only for labels and icons.
enum BiometricKind { none, face, fingerprint, other }

/// App lock with the phone's own Face ID / Touch ID / fingerprint / face
/// unlock. Runs fully on the device (no API). Off by default: when off the
/// app opens straight to Home.
class AppLockService extends ChangeNotifier with WidgetsBindingObserver {
  AppLockService._();
  static final AppLockService instance = AppLockService._();

  static const _kEnabled = 'app_lock_enabled';

  /// How long the app may stay in the background before it locks again.
  static const Duration relockAfter = Duration(minutes: 1);

  final LocalAuthentication _auth = LocalAuthentication();

  bool _enabled = false;
  bool _locked = false;
  bool _supported = false;
  BiometricKind _kind = BiometricKind.none;
  DateTime? _pausedAt;
  bool _authenticating = false;

  bool get enabled => _enabled;
  bool get locked => _enabled && _locked;
  bool get supported => _supported;
  BiometricKind get kind => _kind;

  /// "Face ID", "Touch ID", "fingerprint" or "face unlock".
  String get label {
    final ios = !kIsWeb && Platform.isIOS;
    switch (_kind) {
      case BiometricKind.face:
        return ios ? 'Face ID' : 'Face unlock';
      case BiometricKind.fingerprint:
        return ios ? 'Touch ID' : 'Fingerprint';
      case BiometricKind.other:
      case BiometricKind.none:
        return ios ? 'Face ID / Touch ID' : 'Fingerprint or face';
    }
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_kEnabled) ?? false;
    await _probe();
    if (!_supported) _enabled = false;
    _locked = _enabled; // a cold start with the lock on starts locked
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> _probe() async {
    if (kIsWeb) return;
    try {
      final can = await _auth.canCheckBiometrics;
      final device = await _auth.isDeviceSupported();
      final types = await _auth.getAvailableBiometrics();
      _supported = can && device && types.isNotEmpty;
      if (types.contains(BiometricType.face)) {
        _kind = BiometricKind.face;
      } else if (types.contains(BiometricType.fingerprint)) {
        _kind = BiometricKind.fingerprint;
      } else if (types.isNotEmpty) {
        _kind = BiometricKind.other;
      }
    } catch (_) {
      _supported = false;
    }
  }

  /// Turns the lock on after a successful scan, or off.
  Future<bool> setEnabled(bool on) async {
    if (on) {
      await _probe();
      if (!_supported) return false;
      final ok = await authenticate(reason: 'Confirm to turn on app lock');
      if (!ok) return false;
    }
    _enabled = on;
    _locked = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kEnabled, on);
    notifyListeners();
    return true;
  }

  /// Shows the phone's prompt. Accepts whatever biometrics are enrolled.
  Future<bool> authenticate({String reason = 'Unlock My Office HRMS'}) async {
    if (_authenticating) return false;
    _authenticating = true;
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      return ok;
    } catch (_) {
      return false;
    } finally {
      _authenticating = false;
    }
  }

  Future<bool> unlock() async {
    final ok = await authenticate();
    if (ok) {
      _locked = false;
      notifyListeners();
    }
    return ok;
  }

  /// Used by "Use password instead" after signing in again, and on sign-out.
  void clearLock() {
    _locked = false;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_enabled || _authenticating) return;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _pausedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final at = _pausedAt;
      _pausedAt = null;
      if (at != null && DateTime.now().difference(at) >= relockAfter) {
        _locked = true;
        notifyListeners();
      }
    }
  }
}
