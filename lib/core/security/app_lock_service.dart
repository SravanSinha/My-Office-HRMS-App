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

  /// When the phone's prompt last closed. Closing it (even Cancel) sends the
  /// app through inactive -> resumed, which must not count as "came back".
  DateTime? _authEndedAt;

  /// Locked while in the background so the app's content never shows in the
  /// recent-apps screen or for a moment on return. Cleared on return when
  /// the app was away for less than [relockAfter].
  bool _cover = false;

  /// Bumped each time the lock screen should show the phone's prompt
  /// (cold start and every return while locked).
  final ValueNotifier<int> promptRequests = ValueNotifier<int>(0);

  /// True while signing out from the lock screen: keeps the lock screen up
  /// until the sign-in screen has replaced the app.
  bool _signingOut = false;

  bool get enabled => _enabled;
  bool get locked => _enabled && (_locked || _cover || _signingOut);

  /// The lock screen is only a cover right now (the app is in the background).
  bool get coverOnly => _cover && !_locked;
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
      _authEndedAt = DateTime.now();
    }
  }

  bool get _justAuthenticated =>
      _authEndedAt != null && DateTime.now().difference(_authEndedAt!) < const Duration(milliseconds: 1500);

  bool get signingOut => _signingOut;

  Future<bool> unlock() async {
    final ok = await authenticate();
    if (ok) {
      _locked = false;
      notifyListeners();
    }
    return ok;
  }

  /// Used on sign-out: the next sign-in starts unlocked.
  void clearLock() {
    _locked = false;
    _cover = false;
    notifyListeners();
  }

  /// "Use password instead": keep the lock screen up while signing out, so
  /// Home never shows in between.
  Future<void> signOutFromLock(Future<void> Function() signOut) async {
    _signingOut = true;
    notifyListeners();
    try {
      await signOut();
      // Stay up while the sign-in screen fades in over the app.
      await Future<void>.delayed(const Duration(milliseconds: 500));
    } finally {
      _signingOut = false;
      _locked = false;
      _cover = false;
      notifyListeners();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_enabled || _authenticating || _justAuthenticated) return;
    if (state == AppLifecycleState.inactive) {
      // Cover as early as possible, so the recent-apps picture and the
      // return animation never show the app's content.
      if (!_cover && !_locked) {
        _cover = true;
        notifyListeners();
      }
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _pausedAt ??= DateTime.now();
      if (!_cover) {
        _cover = true;
        notifyListeners();
      }
    } else if (state == AppLifecycleState.resumed) {
      final at = _pausedAt;
      _pausedAt = null;
      final away = at == null ? Duration.zero : DateTime.now().difference(at);
      if (away >= relockAfter) _locked = true;
      _cover = false;
      notifyListeners();
      // Ask again only when the app really came back from the background;
      // a dialog or the closed prompt itself (Cancel) does not count.
      if (_locked && at != null) promptRequests.value++;
    }
  }
}
