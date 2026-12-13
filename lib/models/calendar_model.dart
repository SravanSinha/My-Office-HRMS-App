import '../core/network/api_service.dart';

/// One entry of /calendar/employee/ `calendar`.
class CalendarDay extends JsonModel {
  const CalendarDay(super.raw);

  DateTime? get day => date('date');
  String get dayType => text('day_type').toUpperCase();
  bool get isWorkingDay => flag('is_working_day');
  String? get shiftName => str('shift_name');
  String? get shiftStart => str('shift_start_time');
  String? get shiftEnd => str('shift_end_time');
  String? get holidayName => str('holiday_name');
  String? get holidayType => str('holiday_type');
  String? get payType => str('pay_type');
  bool get isOptional => flag('is_optional');

  bool get isHoliday => dayType == 'HOLIDAY';

  /// Breaks of the day's shift (lunch, tea, ...).
  List<ShiftBreakInfo> get breaks => arr('breaks').map((e) => ShiftBreakInfo(Json.map(e))).toList();
}

class ShiftBreakInfo extends JsonModel {
  const ShiftBreakInfo(super.raw);

  String get name => text('name', 'Break');
  String get breakType => text('break_type');
  String get startTime => text('start_time');
  String get endTime => text('end_time');
  bool get isPaid => flag('is_paid', true);
}
