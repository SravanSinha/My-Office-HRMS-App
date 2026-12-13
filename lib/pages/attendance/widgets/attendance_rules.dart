import '../../../core/network/api_service.dart';
import '../../../models/attendance_model.dart';
import '../../../models/comp_off_model.dart';
import '../../../models/register_model.dart';
import '../../../models/shift_model.dart';
import '../../../services/attendance_service.dart';
import '../../../services/comp_off_service.dart';
import '../../../services/shift_service.dart';
import '../../../widgets/common_widgets.dart' show Fmt;

/// Date locks for the attendance forms. The backend does not check these
/// (correction and missed day accept any date), so the app does.
class AttendanceRules {
  AttendanceRules._();

  /// How far back a correction or a missed day may go, in days. One place to change it.
  static const int correctionWindowDays = 30;

  /// How far back the comp-off picker looks for worked days off (the backend's
  /// own window, set by the admin, still applies on top of this).
  static const int compOffLookbackDays = 60;

  static DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime get today => dayOnly(DateTime.now());
  static DateTime get windowStart => today.subtract(const Duration(days: correctionWindowDays));

  static bool inWindow(DateTime day) {
    final d = dayOnly(day);
    return !d.isBefore(windowStart) && !d.isAfter(today);
  }

  /// The first day from [preferred] (going back, then forward) that [ok]
  /// accepts, within [first]..[last]. Null when no day qualifies.
  static DateTime? firstSelectable(DateTime preferred, DateTime first, DateTime last, bool Function(DateTime) ok) {
    var d = dayOnly(preferred);
    if (d.isAfter(last)) d = dayOnly(last);
    if (d.isBefore(first)) d = dayOnly(first);
    for (var x = d; !x.isBefore(first); x = DateTime(x.year, x.month, x.day - 1)) {
      if (ok(x)) return x;
    }
    for (var x = DateTime(d.year, d.month, d.day + 1); !x.isAfter(last); x = DateTime(x.year, x.month, x.day + 1)) {
      if (ok(x)) return x;
    }
    return null;
  }
}

/// What the correction form needs to lock its dates: the register for the
/// window, my pending requests and my shifts. Any call that fails leaves its
/// part empty, and the backend's answer is shown as usual.
class CorrectionContext {
  CorrectionContext({
    required this.days,
    required this.holidays,
    required this.pendingFields,
    required this.pendingDays,
    required this.shifts,
    required this.registerLoaded,
  });

  /// yyyy-mm-dd -> register cell, for the window.
  final Map<String, RegisterDay> days;
  final Set<String> holidays;

  /// "attendanceId|FIELD" with a pending correction.
  final Set<String> pendingFields;

  /// yyyy-mm-dd with any pending correction (a missed day makes two).
  final Set<String> pendingDays;
  final List<ShiftAssignment> shifts;
  final bool registerLoaded;

  static Future<CorrectionContext> load() async {
    final from = AttendanceRules.windowStart;
    final to = AttendanceRules.today;
    final results = await Future.wait<ApiResult<dynamic>>([
      AttendanceService.instance.register(from, to),
      AttendanceService.instance.corrections(status: 'PENDING'),
      ShiftService.instance.myShifts(includeInactive: true),
    ]);
    final reg = results[0] as ApiResult<RegisterMonth>;
    final pend = results[1] as ApiResult<List<AttendanceCorrection>>;
    final sh = results[2] as ApiResult<MyShifts>;
    final pendingFields = <String>{};
    final pendingDays = <String>{};
    for (final c in pend.data ?? const <AttendanceCorrection>[]) {
      if (c.status.toUpperCase() != 'PENDING') continue;
      pendingFields.add('${c.attendanceId}|${c.fieldName.toUpperCase()}');
      final wd = c.workDate;
      pendingDays.add(wd == null ? c.workDateText : Fmt.ymd(wd));
    }
    final shifts = <ShiftAssignment>[];
    if (sh.ok && sh.data != null) {
      final c = sh.data!.current;
      if (c != null) shifts.add(c);
      shifts.addAll(sh.data!.assignments);
    }
    return CorrectionContext(
      days: reg.data?.days ?? const {},
      holidays: {for (final h in reg.data?.holidays ?? const <RegisterHoliday>[]) if (h.day != null) Fmt.ymd(h.day!)},
      pendingFields: pendingFields,
      pendingDays: pendingDays,
      shifts: shifts,
      registerLoaded: reg.ok,
    );
  }

  bool isPending(int attendanceId, String field) => pendingFields.contains('$attendanceId|${field.toUpperCase()}');

  /// Null when no shift is known for that day.
  bool? crossesMidnight(DateTime day) {
    final d = AttendanceRules.dayOnly(day);
    for (final a in shifts) {
      final f = a.effectiveFrom, t = a.effectiveTo;
      if (f != null && d.isBefore(AttendanceRules.dayOnly(f))) continue;
      if (t != null && d.isAfter(AttendanceRules.dayOnly(t))) continue;
      return a.crossesMidnight;
    }
    return null;
  }

  /// Why [day] cannot be a missed day, or null when it can.
  String? missedDayProblem(DateTime day) {
    final d = AttendanceRules.dayOnly(day);
    final key = Fmt.ymd(d);
    if (!d.isBefore(AttendanceRules.today)) return 'A missed day must be before today.';
    if (d.isBefore(AttendanceRules.windowStart)) {
      return 'Only the last ${AttendanceRules.correctionWindowDays} days can be corrected.';
    }
    if (pendingDays.contains(key)) return 'You already have a pending request for this day.';
    if (holidays.contains(key)) return 'This day is a holiday.';
    final r = days[key];
    if (r == null) return null;
    if (r.checkIn != null || r.checkOut != null) return 'This day already has punches. Use "Fix a punch".';
    if (r.dayOff == 'HOLIDAY' || r.code == 'H') return 'This day is a holiday.';
    if (r.dayOff == 'WEEKLY_OFF' || r.code == 'WO') return 'This day is your weekly off.';
    if (r.code == 'L' || r.leaveType != null) return 'You were on leave this day.';
    return null;
  }

  bool isMissable(DateTime day) => missedDayProblem(day) == null;
}

/// Worked weekly offs and holidays that can still be claimed as comp off.
class CompOffDays {
  CompOffDays(this.days, this.claimed);

  final Map<String, RegisterDay> days;
  final Set<String> claimed;

  static DateTime get first => AttendanceRules.today.subtract(const Duration(days: AttendanceRules.compOffLookbackDays));
  static DateTime get last => AttendanceRules.today.subtract(const Duration(days: 1));

  static Future<CompOffDays> load() async {
    final results = await Future.wait<ApiResult<dynamic>>([
      AttendanceService.instance.register(first, AttendanceRules.today),
      CompOffService.instance.mine(),
    ]);
    final reg = results[0] as ApiResult<RegisterMonth>;
    final mine = results[1] as ApiResult<CompOffData>;
    final claimed = <String>{
      for (final r in mine.data?.requests ?? const <CompOffRequest>[])
        if (r.workDate != null && (r.status == 'PENDING' || r.status == 'APPROVED')) Fmt.ymd(r.workDate!),
    };
    return CompOffDays(reg.data?.days ?? const {}, claimed);
  }

  bool eligible(DateTime day) {
    final d = AttendanceRules.dayOnly(day);
    if (d.isBefore(first) || d.isAfter(last)) return false;
    final key = Fmt.ymd(d);
    if (claimed.contains(key)) return false;
    final r = days[key];
    return r != null && r.workedOnDayOff && (r.code == 'P' || r.code == 'HD');
  }

  bool get any {
    for (var d = first; !d.isAfter(last); d = DateTime(d.year, d.month, d.day + 1)) {
      if (eligible(d)) return true;
    }
    return false;
  }
}
