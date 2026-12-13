import '../core/network/api_service.dart';

/// One gate pass (every gate pass endpoint returns this object).
class GatePass extends JsonModel {
  const GatePass(super.raw);

  int get id => intOr('id');
  String get number => text('pass_number');
  DateTime? get passDate => date('pass_date');

  /// PERSONAL | OFFICIAL
  String get passType => text('pass_type').toUpperCase();
  String get passTypeDisplay => text('pass_type_display', Json.humanize(passType));

  /// PENDING | APPROVED | OUT | CLOSED | REJECTED | CANCELLED | EXPIRED
  String get status => text('status').toUpperCase();
  String get statusDisplay => text('status_display', Json.humanize(status));

  /// HH:MM
  String get outTime => text('out_time');
  bool get returning => flag('returning');
  String? get expectedReturnTime => str('expected_return_time');
  int get plannedMinutes => intOr('planned_minutes');
  String get reason => text('reason');
  String get destination => text('destination');
  String? get issuedByName => str('issued_by_name');
  bool get overdue => flag('overdue');
  String get cancelReason => text('cancel_reason');
  DateTime? get createdAt => date('created_at');

  Map<String, dynamic> get movement => obj('movement');
  DateTime? get actualOutAt => Json.date(movement['actual_out_at']);
  DateTime? get actualInAt => Json.date(movement['actual_in_at']);
  int get lateReturnMinutes => Json.intOf(movement['late_return_minutes']) ?? 0;
  bool get returnNotRecorded => Json.boolOf(movement['return_not_recorded']);

  Map<String, dynamic> get actions => obj('actions');
  bool get canCancel => Json.boolOf(actions['can_cancel']);
  bool get canMarkOut => Json.boolOf(actions['can_mark_out']);
  bool get canMarkIn => Json.boolOf(actions['can_mark_in']);

  /// "14:00 – 15:00" or "14:00 · not returning".
  String get timeText {
    final back = expectedReturnTime;
    if (!returning || back == null) return '${_hm(outTime)} · not returning';
    return '${_hm(outTime)} – ${_hm(back)}';
  }

  static String _hm(String v) => v.length >= 5 ? v.substring(0, 5) : v;

  /// Status history, only on the detail response.
  List<GatePassHistory> get history => arr('history').map((e) => GatePassHistory(Json.map(e))).toList();
}

class GatePassHistory extends JsonModel {
  const GatePassHistory(super.raw);

  String get action => text('action');
  String? get note => str('note');
  String? get byName => str('by_name');
  DateTime? get at => date('at');
  String get fromStatus => text('from_status');
  String get toStatus => text('to_status');
}

/// `rules` next to the list: what the request form needs.
class GatePassRules extends JsonModel {
  const GatePassRules(super.raw);

  int get approvalLevels => intOr('approval_levels', 1);

  /// NONE | SELF | DESK
  String get exitTracking => text('exit_tracking', 'NONE').toUpperCase();
  bool get sameDayOnly => flag('same_day_only', true);
  int get maxMinutesPerPass => intOr('max_minutes_per_pass');
  int get maxPassesPerMonth => intOr('max_passes_per_month');
  int get personalPassesThisMonth => intOr('personal_passes_this_month');
  bool get requireLocation => flag('require_location_on_self_mark');
}

class GatePassList {
  const GatePassList(this.passes, this.rules);
  final List<GatePass> passes;
  final GatePassRules rules;
}
