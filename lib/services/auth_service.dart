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
  }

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

  Future<ApiResult<UserModel>> login(String username, String password) async {
    _api.resetSessionFlag();
    final res = await _api.post(
      ApiConfig.login,
      body: {'username': username.trim(), 'password': password},
    );
    final mapped = res.map((d) => UserModel(Json.map(Json.map(d)['user'])));
    if (!mapped.ok) return mapped;

    final data = Json.map(res.rawData);
    final access = Json.str(data['access']);
    final refresh = Json.str(data['refresh']);
    if (access == null || refresh == null) {
      return ApiResult<UserModel>.failure('Unexpected response from the server.', statusCode: res.statusCode);
    }
    _api.accessToken = access;
    _api.refreshToken = refresh;
    await _storage.write(key: _kAccess, value: access);
    await _storage.write(key: _kRefresh, value: refresh);
    user = mapped.data;
    await _persistUser();
    await loadOrganizations();
    sessionMessage = null;
    status = AuthStatus.signedIn;
    notifyListeners();
    return mapped;
  }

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
    final res = (await _api.post(ApiConfig.myOrganizations))
        .map((d) => Json.list(d).map((e) => OrganizationModel(Json.map(e))).toList());
    if (res.ok) {
      organizations = res.data!;
      int? saved;
      try {
        saved = (await SharedPreferences.getInstance()).getInt(_kOrg);
      } catch (_) {}
      selectedOrganization =
          organizations.where((o) => o.id == saved).firstOrNull ?? organizations.firstOrNull;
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
    _api.organizationId = organizations.length > 1 ? selectedOrganization?.id : null;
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
  Future<ApiResult<DateTime?>> sendOtp(String email, {String purpose = 'FORGOT_PASSWORD'}) async {
    final res = await _api.post(ApiConfig.sendOtp, body: {'email': email.trim(), 'purpose': purpose});
    return res.map((d) => Json.date(Json.map(d)['expires_at']));
  }

  /// Step 2. Must return ok before [resetPassword] is allowed.
  Future<ApiResult<dynamic>> verifyOtp(String email, String otp, {String purpose = 'FORGOT_PASSWORD'}) {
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
