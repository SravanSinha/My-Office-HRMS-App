import '../core/network/api_service.dart';

/// One day of the attendance register (attendance/register/list/).
///
/// Status codes come from the backend: PRESENT, HALF_DAY, ABSENT, ON_LEAVE,
/// WEEKLY_OFF, HOLIDAY, INCOMPLETE, PENDING_REVIEW.
class RegisterDay extends JsonModel {
  const RegisterDay(this.day, super.raw);
  final DateTime day;

  String get status => text('status').toUpperCase();
  int? get recordId => intOrNull('record_id');
  String? get checkIn => str('in');
  String? get checkOut => str('out');
  bool get manual => flag('manual');
  String? get leaveType => str('leave_type');
  String? get holidayName => str('holiday_name');
  String? get payType => str('pay_type');

  /// HOLIDAY or WEEKLY_OFF when a record exists on a day off (worked on it).
  String? get dayOff => str('day_off');

  /// Worked on a holiday or weekly off: the day can earn a comp off.
  bool get workedOnDayOff => dayOff != null && recordId != null && (checkIn != null || checkOut != null);

  /// Short code shown in a calendar cell.
  String get code => registerCode(status);
}

String registerCode(String status) => const {
      'PRESENT': 'P',
      'HALF_DAY': 'HD',
      'ABSENT': 'A',
      'ON_LEAVE': 'L',
      'WEEKLY_OFF': 'WO',
      'HOLIDAY': 'H',
      'INCOMPLETE': 'I',
      'PENDING_REVIEW': 'PR',
    }[status] ??
    '';

class RegisterHoliday extends JsonModel {
  const RegisterHoliday(super.raw);
  DateTime? get day => date('date');
  String get name => text('name', 'Holiday');
  String? get payType => str('pay_type');
  bool get isOptional => flag('is_optional');
}

/// My row of the register for a date range.
class RegisterMonth {
  RegisterMonth({required this.days, required this.totals, required this.holidays});

  /// yyyy-mm-dd -> day. Days with nothing recorded are missing.
  final Map<String, RegisterDay> days;
  final Map<String, int> totals;
  final List<RegisterHoliday> holidays;

  static RegisterMonth fromJson(dynamic data) {
    final m = Json.map(data);
    final rows = Json.list(m['employees']);
    final row = rows.isEmpty ? const <String, dynamic>{} : Json.map(rows.first);
    final days = <String, RegisterDay>{};
    Json.map(row['days']).forEach((k, v) {
      final d = DateTime.tryParse(k);
      if (d != null) days[k] = RegisterDay(d, Json.map(v));
    });
    final totals = <String, int>{};
    Json.map(row['totals']).forEach((k, v) => totals[k] = Json.intOf(v) ?? 0);
    return RegisterMonth(
      days: days,
      totals: totals,
      holidays: Json.list(m['holidays']).map((e) => RegisterHoliday(Json.map(e))).toList(),
    );
  }

  int total(String status) => totals[status] ?? 0;
}
