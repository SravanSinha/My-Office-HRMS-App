import '../core/network/api_service.dart';

/// One row of the notification inbox (the bell).
class AppNotification extends JsonModel {
  const AppNotification(super.raw);

  int get id => intOr('id');
  String get eventCode => text('event_code');
  String get title => text('title');
  String get body => text('body');

  /// e.g. leave_application, task, reimbursement, announcement. Null for
  /// informational notifications.
  String? get referenceType => str('reference_type');
  int? get referenceId => intOrNull('reference_id');

  /// NORMAL | HIGH
  String get priority => text('priority', 'NORMAL').toUpperCase();
  bool get isHigh => priority == 'HIGH';
  bool get isRead => flag('is_read');
  DateTime? get readAt => date('read_at');
  DateTime? get createdAt => date('created_at');

  /// Tapping navigates only when the notification points somewhere.
  bool get hasTarget => referenceType != null && !_noPage.contains(referenceType);

  /// Reference types with no employee screen: tapping shows the message.
  static const _noPage = {'organization', 'organization_status_request', 'user', 'import_job', 'platform_ticket', 'approval_request'};

  AppNotification asRead() => AppNotification({...raw, 'is_read': true, 'read_at': DateTime.now().toUtc().toIso8601String()});
}

/// Response of the list endpoint.
class NotificationPageData extends JsonModel {
  const NotificationPageData(super.raw);

  int get unreadCount => intOr('unread_count');
  bool get hasMore => flag('has_more');
  List<AppNotification> get notifications =>
      arr('notifications').map((e) => AppNotification(Json.map(e))).toList();
}
