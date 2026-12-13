import '../core/network/api_service.dart';

/// One comp-off request (`leave/comp-off/*`).
class CompOffRequest extends JsonModel {
  const CompOffRequest(super.raw);

  int get id => intOr('id');
  DateTime? get workDate => date('work_date');

  /// What the worked day was (weekly off, holiday, ...).
  String get dayType => text('day_type');
  double get days => dbl('days');
  String get reason => text('reason');

  /// PENDING | APPROVED | REJECTED | CANCELLED | EXPIRED
  String get status => text('status').toUpperCase();
  String? get reviewedByName => str('reviewed_by_name');
  DateTime? get reviewedAt => date('reviewed_at');
  String get reviewNote => text('review_note');
  DateTime? get creditedOn => date('credited_on');
  DateTime? get expiresOn => date('expires_on');
  double get expiredDays => dbl('expired_days');
  DateTime? get createdAt => date('created_at');

  bool get canCancel => status == 'PENDING';

  Map<String, dynamic> get employee => obj('employee');
  String get employeeName => Json.str(employee['name']) ?? '';
}

class CompOffExpiring extends JsonModel {
  const CompOffExpiring(super.raw);

  int get requestId => intOr('request_id');
  double get days => dbl('days');
  DateTime? get expiresOn => date('expires_on');
}

/// `summary` next to the list.
class CompOffSummary extends JsonModel {
  const CompOffSummary(super.raw);

  /// false = the organization does not use comp-off: hide the tab.
  bool get enabled => flag('enabled');
  double get availableDays => dbl('available_days');
  List<CompOffExpiring> get expiringSoon => arr('expiring_soon').map((e) => CompOffExpiring(Json.map(e))).toList();
}

class CompOffData {
  const CompOffData(this.requests, this.summary);
  final List<CompOffRequest> requests;
  final CompOffSummary summary;
}
