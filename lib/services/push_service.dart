import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'notification_service.dart';

/// Where a push (or a tapped local notification) wants to go.
class PushTarget {
  const PushTarget({this.notificationId, this.type, this.id, this.event});

  final int? notificationId;
  final String? type; // reference_type
  final int? id; // reference_id
  final String? event; // event_code

  /// FCM data values are all strings; "" / missing means no reference.
  factory PushTarget.fromData(Map<String, dynamic> data) {
    String? s(String k) {
      final v = data[k]?.toString().trim();
      return (v == null || v.isEmpty || v == 'null') ? null : v;
    }

    return PushTarget(
      notificationId: int.tryParse(s('notification_id') ?? ''),
      type: s('reference_type'),
      id: int.tryParse(s('reference_id') ?? ''),
      event: s('event_code'),
    );
  }

  Map<String, String> toPayload() => {
        if (notificationId != null) 'notification_id': '$notificationId',
        if (type != null) 'reference_type': type!,
        if (id != null) 'reference_id': '$id',
      };
}

/// Android background / terminated handler. Must be top-level.
/// The OS draws the notification itself (the payload carries `notification`),
/// so there is nothing to do here.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

/// Firebase Cloud Messaging glue. Safe to call without Firebase configured:
/// every step is guarded, and the app falls back to polling the unread count.
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  static const String channelId = 'office_updates';
  static const String channelName = 'Updates';
  static const String _androidIcon = 'ic_notification';

  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();

  /// Set by the app root. Called when the user opens a notification.
  void Function(PushTarget target)? onOpen;
  PushTarget? _pending;

  bool _ready = false; // Firebase + listeners up
  bool _signedIn = false;
  bool _listening = false;
  StreamSubscription<String>? _tokenSub;

  bool get _supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  String get _deviceType => defaultTargetPlatform == TargetPlatform.iOS ? 'IOS' : 'ANDROID';

  /// Call once from main().
  Future<void> initialize() async {
    if (!_supported || _ready) return;
    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('Push disabled: Firebase is not configured ($e)');
      return;
    }
    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      await _local.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings(_androidIcon),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) {
          final p = r.payload;
          if (p == null || p.isEmpty) return;
          _open(PushTarget.fromData(Uri.splitQueryString(p)));
        },
      );

      await _local
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(const AndroidNotificationChannel(
            channelId,
            channelName,
            description: 'Leave, tasks, payroll, announcements and other updates',
            importance: Importance.high,
          ));

      // iOS: show the system banner even while the app is open.
      await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);

      _ready = true;
    } catch (e) {
      debugPrint('Push setup failed: $e');
    }
  }

  /// Call after login and on every launch once the session is restored.
  Future<void> onSignedIn() async {
    if (!_ready) return;
    _signedIn = true;
    try {
      final fm = FirebaseMessaging.instance;
      final settings = await fm.requestPermission(alert: true, badge: true, sound: true);
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        NotificationCenter.instance.pushActive = false;
        return;
      }

      _listen();

      // iOS only issues an FCM token once the APNs token exists.
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        for (var i = 0; i < 10 && await fm.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }

      final token = await fm.getToken();
      if (token != null) await _register(token);

      _tokenSub ??= fm.onTokenRefresh.listen((t) {
        if (_signedIn) _register(t);
      });

      // Cold start from a tapped notification.
      final initial = await fm.getInitialMessage();
      if (initial != null) _open(PushTarget.fromData(initial.data));
    } catch (e) {
      debugPrint('Push registration failed: $e');
    }
  }

  /// This device's FCM token (null when push is unavailable). Sent to
  /// `accounts/logout/` so the server stops pushing to this phone.
  Future<String?> deviceToken() async {
    if (!_ready) return null;
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  /// Signing out stops the client side; `accounts/logout/` turns the token off
  /// on the server.
  void onSignedOut() {
    _signedIn = false;
    NotificationCenter.instance.pushActive = false;
  }

  /// The user tapped a notification before the UI was ready to navigate.
  void flushPending() {
    final p = _pending;
    if (p != null && onOpen != null) {
      _pending = null;
      onOpen!(p);
    }
  }

  // ---------------------------------------------------------------------------

  Future<void> _register(String token) async {
    // Never log the token itself.
    final res = await NotificationService.instance.registerDeviceToken(token, _deviceType);
    NotificationCenter.instance.pushActive = res.ok;
    if (!res.ok) debugPrint('Device token registration failed: ${res.message}');
  }

  void _listen() {
    if (_listening) return;
    _listening = true;

    // Foreground: Android shows nothing by itself, so draw it ourselves.
    FirebaseMessaging.onMessage.listen((m) {
      NotificationCenter.instance.refresh();
      if (defaultTargetPlatform == TargetPlatform.android) _showLocal(m);
    });

    // Background -> tapped.
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(PushTarget.fromData(m.data)));
  }

  Future<void> _showLocal(RemoteMessage m) async {
    final n = m.notification;
    final title = n?.title ?? m.data['title']?.toString();
    final body = n?.body ?? m.data['body']?.toString();
    if (title == null && body == null) return;
    final high = m.data['priority'] == 'HIGH';
    await _local.show(
      m.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          icon: _androidIcon,
          importance: high ? Importance.max : Importance.high,
          priority: high ? Priority.max : Priority.high,
        ),
      ),
      payload: Uri(queryParameters: PushTarget.fromData(m.data).toPayload()).query,
    );
  }

  void _open(PushTarget t) {
    final cb = onOpen;
    if (cb == null) {
      _pending = t;
    } else {
      cb(t);
    }
  }
}
