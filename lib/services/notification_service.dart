import 'dart:async';

import 'package:flutter/widgets.dart';

import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/notification_model.dart';

/// Notification endpoints (all JSON, all self-only).
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final ApiService _api = ApiService.instance;

  Future<ApiResult<NotificationPageData>> list({
    bool unreadOnly = false,
    String? eventPrefix,
    int limit = 50,
    int? beforeId,
  }) async {
    final res = await _api.post(ApiConfig.notificationsList, body: {
      'unread_only': unreadOnly,
      if (eventPrefix != null) 'event_prefix': eventPrefix,
      'limit': limit,
      if (beforeId != null) 'before_id': beforeId,
    });
    return res.map((d) => NotificationPageData(Json.map(d)));
  }

  Future<ApiResult<dynamic>> markRead(List<int> ids) =>
      _api.post(ApiConfig.notificationsMarkRead, body: {'notification_ids': ids});

  Future<ApiResult<dynamic>> markAllRead() => _api.post(ApiConfig.notificationsMarkAllRead, body: const {});

  Future<ApiResult<int>> unreadCount() async {
    final res = await _api.post(ApiConfig.notificationsUnreadCount, body: const {});
    return res.map((d) => Json.intOf(Json.map(d)['unread_count']) ?? 0);
  }

  Future<ApiResult<dynamic>> delete(List<int> ids) =>
      _api.post(ApiConfig.notificationsDelete, body: {'notification_ids': ids});

  /// Registers (or updates) this device's FCM token. Idempotent.
  /// [deviceType] is ANDROID | IOS | WEB.
  Future<ApiResult<dynamic>> registerDeviceToken(String token, String deviceType) =>
      _api.post(ApiConfig.deviceTokenRegister, body: {'token': token, 'device_type': deviceType});
}

/// The bell badge. Refreshes on app resume and on every push message, with a
/// 30 second polling fallback while push is not active on this device.
class NotificationCenter extends ChangeNotifier {
  NotificationCenter._();
  static final NotificationCenter instance = NotificationCenter._();

  static const Duration _pollEvery = Duration(seconds: 30);

  int unread = 0;

  /// Set by the push service once this device's token is registered.
  bool pushActive = false;

  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  bool _running = false;
  bool _busy = false;

  void start() {
    if (_running) return;
    _running = true;
    _lifecycle = AppLifecycleListener(onResume: refresh);
    _timer = Timer.periodic(_pollEvery, (_) {
      if (!pushActive) refresh();
    });
    refresh();
  }

  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    pushActive = false;
    set(0);
  }

  void set(int value) {
    final v = value < 0 ? 0 : value;
    if (v == unread) return;
    unread = v;
    notifyListeners();
  }

  Future<void> refresh() async {
    if (!_running || _busy) return;
    _busy = true;
    try {
      final r = await NotificationService.instance.unreadCount();
      final n = r.data;
      if (r.ok && n != null) set(n);
    } finally {
      _busy = false;
    }
  }
}
