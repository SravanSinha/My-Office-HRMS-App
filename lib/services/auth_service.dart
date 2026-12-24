import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/organization_model.dart';
import '../models/user_model.dart';
import 'employee_service.dart';
import 'growth_service.dart';
import 'push_service.dart';

enum AuthStatus { unknown, signedOut, signedIn }

/// Session, accounts endpoints and the selected organization.
class AuthService extends ChangeNotifier {
  AuthService._() {
    _api.onTokensRefreshed = (access, refresh) async {
      await _storage.write(key: _kAccess, value: access);
      if (refresh != null) await _storage.write(key: _kRefresh, value: refresh);
    };
    _api.onSessionExpired = (message) => logout(message: message);
    _api.onModuleRefused = () {
      final now = DateTime.now();
      if (_planCheckedAt != null &&
          now.difference(_planCheckedAt!) < const Duration(seconds: 30)) return;
      _planCheckedAt = now;
      fetchProfile();
    };
  }

  DateTime? _planCheckedAt;

  static final AuthService instance = AuthService._();

  static const _kAccess = 'access_token';
  static const _kRefresh = 'refresh_token';
  static const _kUser = 'user_json';
  static const _kOrg = 'selected_org_id';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final ApiService _api = ApiService.instance;

  AuthStatus status = AuthStatus.unknown;
  UserModel? user;
  List<OrganizationModel> organizations = const [];
  OrganizationModel? selectedOrganization;

  /// Message to show once on the login screen (e.g. expired session).
  String? sessionMessage;

  /// Bumps when the selected organization changes so pages reload.
  int orgEpoch = 0;

  // ----------------------------------------------------------------- session

  Future<void> restore() async {
    try {
      final access = await _storage.read(key: _kAccess);
      final refresh = await _storage.read(key: _kRefresh);
      if (access == null || refresh == null) {
        status = AuthStatus.signedOut;
        return;
      }
      _api.accessToken = access;
      _api.refreshToken = refresh;
      final raw = await _storage.read(key: _kUser);
      if (raw != null) user = UserModel(Json.map(jsonDecode(raw)));
      await loadOrganizations();
      status = AuthStatus.signedIn;
    } catch (_) {
      status = AuthStatus.signedOut;
    }
  }

  /// Batch 57: true when the server wants a new password (expired, or set by
  /// the company). The shell opens Change password once per session.
  bool passwordChangeRequired = false;

  static String _trustKey(String username) =>
      'trusted_device_${username.trim().toLowerCase()}';

  /// Signs in. When the company asks for 2-step sign-in the result is not ok
  /// and carries a [TwoFactorChallenge] (see [TwoFactorChallenge.of]); finish
  /// with [verifyTwoFactor].
  Future<ApiResult<UserModel>> login(String username, String password) async {
    _api.resetSessionFlag();
    String? trusted;
    try {
      trusted = await _storage.read(key: _trustKey(username));
    } catch (_) {}
    final res = await _api.post(
      ApiConfig.login,
      body: {
        'username': username.trim(),
        'password': password,
        if (trusted != null && trusted.isNotEmpty)
          'trusted_device_token': trusted,
      },
    );
    if (res.ok && TwoFactorChallenge.of(res) != null) {
      return ApiResult<UserModel>(
          ok: false,
          statusCode: res.statusCode,
          message: res.message,
          rawData: res.rawData,
          envelope: res.envelope);
    }
    return _finishLogin(res, username);
  }

  /// POST accounts/login/verify-2fa/ with the emailed code.
  Future<ApiResult<UserModel>> verifyTwoFactor(
      TwoFactorChallenge ch, String code,
      {required String username, bool trust = false}) async {
    _api.resetSessionFlag();
    final res = await _api.post(ApiConfig.verifyTwoFactor, body: {
      'challenge_token': ch.token,
      'code': code.trim(),
      'trust_device': trust,
    });
    return _finishLogin(res, username);
  }

  /// POST accounts/login/resend-2fa/ (once a minute; 429 = wait).
  Future<ApiResult<dynamic>> resendTwoFactor(TwoFactorChallenge ch) =>
      _api.post(ApiConfig.resendTwoFactor, body: {'challenge_token': ch.token});

  Future<ApiResult<UserModel>> _finishLogin(
      ApiResult<dynamic> res, String username) async {
    final mapped = res.map((d) => UserModel(Json.map(Json.map(d)['user'])));
    if (!mapped.ok) return mapped;

    final data = Json.map(res.rawData);
    final access = Json.str(data['access']);
    final refresh = Json.str(data['refresh']);
    if (access == null || refresh == null) {
      return ApiResult<UserModel>.failure(
          'Unexpected response from the server.',
          statusCode: res.statusCode);
    }
    _api.accessToken = access;
    _api.refreshToken = refresh;
    await _storage.write(key: _kAccess, value: access);
    await _storage.write(key: _kRefresh, value: refresh);
    final trustedToken = Json.str(data['trusted_device_token']);
    if (trustedToken != null && trustedToken.isNotEmpty) {
      try {
        await _storage.write(key: _trustKey(username), value: trustedToken);
      } catch (_) {}
    }
    passwordChangeRequired =
        Json.boolOf(data['password_change_required'], false);
    user = mapped.data;
    await _persistUser();
    await loadOrganizations();
    sessionMessage = null;
    status = AuthStatus.signedIn;
    notifyListeners();
    return mapped;
  }

  // ---------------------------------------------------------------- security

  /// accounts/security/my/: my 2-step rule, my choice and trusted devices.
  Future<ApiResult<MySecurity>> mySecurity() async =>
      (await _api.post(ApiConfig.mySecurity))
          .map((d) => MySecurity(Json.map(d)));

  /// accounts/security/my/two-factor/ {enable, password} (only when can_choose).
  Future<ApiResult<dynamic>> setTwoFactor(
          {required bool enable, required String password}) =>
      _api.post(ApiConfig.myTwoFactor,
          body: {'enable': enable, 'password': password});

  /// accounts/security/my/devices/revoke/ {device_id | all}.
  Future<ApiResult<dynamic>> forgetDevice({int? deviceId}) =>
      _api.post(ApiConfig.myDevicesRevoke,
          body: deviceId == null ? {'all': true} : {'device_id': deviceId});

  /// User-initiated sign out. Tells the server first (blacklists this
  /// device's refresh token and turns its push token off), then clears the
  /// session. The server call is best effort: the user is signed out on the
  /// phone even when offline.
  Future<void> signOut() async {
    final refresh = _api.refreshToken;
    if (refresh != null && refresh.isNotEmpty) {
      final device = await PushService.instance.deviceToken();
      await _api.post(ApiConfig.logout, body: {
        'refresh': refresh,
        if (device != null) 'device_token': device,
      });
    }
    await logout();
  }

  /// Ends every session of this user (lost phone). Unlike [signOut] this only
  /// signs out here when the server accepted it, so the message is shown.
  /// Changes the password of the signed-in user.
  Future<ApiResult<dynamic>> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) {
    return _api.post(ApiConfig.changePassword, body: {
      'old_password': oldPassword,
      'new_password': newPassword,
      'confirm_password': confirmPassword,
    });
  }

  Future<ApiResult<dynamic>> signOutAllDevices() async {
    final res = await _api.post(ApiConfig.logoutAll);
    if (res.ok) await logout();
    return res;
  }

  /// Clears the session on this phone only (also used when the session expires).
  Future<void> logout({String? message}) async {
    _api.accessToken = null;
    _api.refreshToken = null;
    _api.organizationId = null;
    try {
      await _storage.delete(key: _kAccess);
      await _storage.delete(key: _kRefresh);
      await _storage.delete(key: _kUser);
    } catch (_) {}
    user = null;
    passwordChangeRequired = false;
    organizations = const [];
    selectedOrganization = null;
    EmployeeService.instance.clear();
    GrowthState.instance.clear();
    sessionMessage = message;
    status = AuthStatus.signedOut;
    notifyListeners();
  }

  Future<void> _persistUser() async {
    final u = user;
    if (u == null) return;
    try {
      await _storage.write(key: _kUser, value: jsonEncode(u.raw));
    } catch (_) {}
  }

  // ----------------------------------------------------------- organizations

  Future<ApiResult<List<OrganizationModel>>> loadOrganizations() async {
    final res = (await _api.post(ApiConfig.myOrganizations)).map((d) =>
        Json.list(d).map((e) => OrganizationModel(Json.map(e))).toList());
    if (res.ok) {
      organizations = res.data!;
      int? saved;
      try {
        saved = (await SharedPreferences.getInstance()).getInt(_kOrg);
      } catch (_) {}
      selectedOrganization =
          organizations.where((o) => o.id == saved).firstOrNull ??
              organizations.firstOrNull;
      _applyOrganization();
      notifyListeners();
    }
    return res;
  }

  /// Full details of one organization (address, registration numbers).
  Future<ApiResult<OrganizationModel>> organizationDetail(int id) async {
    final res = await _api.post(ApiConfig.organizationDetail, body: {'id': id});
    return res.map((d) => OrganizationModel(Json.map(d)));
  }

  Future<void> selectOrganization(OrganizationModel org) async {
    selectedOrganization = org;
    _applyOrganization();
    orgEpoch++;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setInt(_kOrg, org.id);
    } catch (_) {}
  }

  /// organization_id is only sent for users that belong to more than one org.
  void _applyOrganization() {
    _api.organizationId =
        organizations.length > 1 ? selectedOrganization?.id : null;
  }

  // ---------------------------------------------------------------- profile

  Future<ApiResult<UserModel>> fetchProfile() async {
    // `accounts/` calls normally skip organization_id, but my-profile builds its
    // organization / employee block from it, so multi-org users must send it.
    final orgId = organizations.length > 1 ? selectedOrganization?.id : null;
    final res = (await _api.post(
      ApiConfig.myProfile,
      body: orgId == null ? null : {'organization_id': orgId},
    ))
        .map((d) => UserModel(Json.map(d)));
    if (res.ok) {
      user = res.data;
      if (Json.boolOf(user!.raw['password_change_required'], false))
        passwordChangeRequired = true;
      await _persistUser();
      notifyListeners();
    }
    return res;
  }

  /// Partial update (multipart). Role, is_active and username are never sent.
  Future<ApiResult<UserModel>> updateProfile({
    String? firstName,
    String? lastName,
    String? email,
    String? mobile,
    String? photoPath,
  }) async {
    final fields = <String, dynamic>{
      if (firstName != null) 'first_name': firstName,
      if (lastName != null) 'last_name': lastName,
      if (email != null) 'email': email,
      if (mobile != null) 'mobile': mobile,
    };
    final res = (await _api.post(
      ApiConfig.updateMyProfile,
      fields: fields,
      files: [if (photoPath != null) UploadFile('profile_photo', photoPath)],
    ))
        .map((d) => UserModel(Json.map(d)));
    if (res.ok) {
      // The update response only has the base user fields; keep the employee /
      // organization block we already fetched from my-profile.
      user = UserModel({...?user?.raw, ...res.data!.raw});
      await _persistUser();
      notifyListeners();
    }
    return res;
  }

  // -------------------------------------------------------- forgot password

  /// Step 1. Returns the server's `expires_at`.
  Future<ApiResult<DateTime?>> sendOtp(String email,
      {String purpose = 'FORGOT_PASSWORD'}) async {
    final res = await _api.post(ApiConfig.sendOtp,
        body: {'email': email.trim(), 'purpose': purpose});
    return res.map((d) => Json.date(Json.map(d)['expires_at']));
  }

  /// Step 2. Must return ok before [resetPassword] is allowed.
  Future<ApiResult<dynamic>> verifyOtp(String email, String otp,
      {String purpose = 'FORGOT_PASSWORD'}) {
    return _api.post(
      ApiConfig.verifyOtp,
      body: {'email': email.trim(), 'otp': otp.trim(), 'purpose': purpose},
    );
  }

  /// Step 3. No token is issued; the user must log in again.
  Future<ApiResult<dynamic>> resetPassword({
    required String email,
    required String newPassword,
    required String confirmPassword,
  }) {
    return _api.post(
      ApiConfig.forgotPassword,
      body: {
        'email': email.trim(),
        'new_password': newPassword,
        'confirm_password': confirmPassword,
      },
    );
  }
}

/// Batch 57: the code step of a 2-step sign-in.
class TwoFactorChallenge {
  const TwoFactorChallenge(
      {required this.token,
      required this.sentTo,
      required this.trustDays,
      required this.message});

  final String token;
  final String sentTo;

  /// Days a trusted device skips the code; 0 = the company asks every time.
  final int trustDays;
  final String message;

  static TwoFactorChallenge? of(ApiResult<dynamic> r) {
    final d = Json.map(r.rawData);
    final token = Json.str(d['challenge_token']);
    if (!Json.boolOf(d['two_factor_required'], false) || token == null)
      return null;
    return TwoFactorChallenge(
      token: token,
      sentTo: Json.str(d['sent_to']) ?? '',
      trustDays: Json.intOf(d['trust_device_days']) ?? 0,
      message: r.message,
    );
  }
}

/// accounts/security/my/
class MySecurity extends JsonModel {
  const MySecurity(super.raw);

  /// OFF | OPTIONAL | REQUIRED
  String get rule => text('two_factor_rule').toUpperCase();
  bool get twoFactorOn => flag('two_factor_on');
  bool get canChoose => flag('can_choose');
  bool get myChoice => flag('my_choice');
  int get trustDays => intOr('trust_device_days');
  bool get passwordChangeRequired => flag('password_change_required');
  DateTime? get passwordChangedAt => date('password_changed_at');
  List<TrustedDevice> get devices => Json.list(raw['trusted_devices'])
      .map((e) => TrustedDevice(Json.map(e)))
      .toList();
}

class TrustedDevice extends JsonModel {
  const TrustedDevice(super.raw);

  int get id => intOr('id');
  String get userAgent => text('user_agent');
  DateTime? get lastUsedAt => date('last_used_at');
  DateTime? get expiresAt => date('expires_at');

  /// A short name from the user agent: "Android phone", "Chrome on Windows" ...
  String get name {
    final ua = userAgent.toLowerCase();
    if (ua.isEmpty) return 'Unknown device';
    final os = ua.contains('android')
        ? 'Android'
        : (ua.contains('iphone') || ua.contains('ipad') || ua.contains('ios'))
            ? 'iPhone'
            : ua.contains('windows')
                ? 'Windows'
                : ua.contains('mac os')
                    ? 'Mac'
                    : ua.contains('linux')
                        ? 'Linux'
                        : '';
    final app =
        ua.contains('dart') || ua.contains('okhttp') || ua.contains('myoffice')
            ? 'App'
            : ua.contains('edg/')
                ? 'Edge'
                : ua.contains('chrome')
                    ? 'Chrome'
                    : ua.contains('firefox')
                        ? 'Firefox'
                        : ua.contains('safari')
                            ? 'Safari'
                            : '';
    if (os.isEmpty && app.isEmpty) return 'Unknown device';
    if (app.isEmpty || app == 'App') return os.isEmpty ? 'App' : '$os app';
    return os.isEmpty ? app : '$app on $os';
  }
}
