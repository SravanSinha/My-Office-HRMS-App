import '../core/network/api_service.dart';
import 'shift_swap_model.dart';

/// One shift assignment. `is_current`, `is_future` and `is_past` are computed
/// by the server and are used as received.
class ShiftAssignment extends JsonModel {
  const ShiftAssignment(super.raw);

  int get assignmentId => intOr('assignment_id');
  int get shiftId => intOr('shift_id');
  String get shiftName => text('shift_name');
  String get startTime => text('start_time'); // HH:mm:ss
  String get endTime => text('end_time');
  bool get crossesMidnight => flag('crosses_midnight');

  /// Effective values (shift override, else organization default).
  int get lateGraceMinutes => intOr('late_grace_minutes');
  int get earlyDepartureGraceMinutes => intOr('early_departure_grace_minutes');

  DateTime? get effectiveFrom => date('effective_from');
  DateTime? get effectiveTo => date('effective_to'); // null = no scheduled end
  bool get isCurrent => flag('is_current');
  bool get isFuture => flag('is_future');
  bool get isPast => flag('is_past');

  /// "09:30:00" -> "9:30 AM".
  static String clock(String hhmmss) {
    final parts = hhmmss.split(':');
    final h = int.tryParse(parts.isNotEmpty ? parts[0] : '');
    final m = int.tryParse(parts.length > 1 ? parts[1] : '');
    if (h == null || m == null) return hhmmss.isEmpty ? '—' : hhmmss;
    final hour12 = h % 12 == 0 ? 12 : h % 12;
    final suffix = h >= 12 ? 'PM' : 'AM';
    return '$hour12:${m.toString().padLeft(2, '0')} $suffix';
  }

  String get startLabel => clock(startTime);
  String get endLabel => clock(endTime);
  String get timeRange => '$startLabel – $endLabel';

  /// Length of the shift, accounting for shifts that end the next day.
  Duration? get length {
    int? mins(String t) {
      final p = t.split(':');
      final h = int.tryParse(p.isNotEmpty ? p[0] : '');
      final m = int.tryParse(p.length > 1 ? p[1] : '');
      return (h == null || m == null) ? null : h * 60 + m;
    }

    final s = mins(startTime);
    final e = mins(endTime);
    if (s == null || e == null) return null;
    var diff = e - s;
    if (diff <= 0) diff += 24 * 60; // ends the next day
    return Duration(minutes: diff);
  }
}

class MyShifts extends JsonModel {
  const MyShifts(super.raw);

  int? get employeeId => intOrNull('employee_id');
  String get employeeCode => text('employee_code');
  String get employeeName => text('employee_name');

  ShiftAssignment? get current {
    final c = obj('current_shift');
    return c.isEmpty ? null : ShiftAssignment(c);
  }

  /// Newest first, as the server sorts them.
  List<ShiftAssignment> get assignments =>
      arr('assignments').map((e) => ShiftAssignment(Json.map(e))).toList();

  /// Approved one-day swaps from today on.
  List<UpcomingSwap> get upcomingSwaps => arr('upcoming_swaps').map((e) => UpcomingSwap(Json.map(e))).toList();

  List<ShiftAssignment> get upcoming => assignments.where((a) => a.isFuture).toList();
  List<ShiftAssignment> get history => assignments.where((a) => a.isPast).toList();
}
