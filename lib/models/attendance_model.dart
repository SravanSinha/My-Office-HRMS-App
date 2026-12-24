import '../config/api_config.dart';
import '../core/network/api_service.dart';

class AttendancePunch extends JsonModel {
  const AttendancePunch(super.raw);

  int get id => intOr('id');
  String get punchType => text('punch_type');
  bool get isCheckIn => punchType.toUpperCase() == 'CHECK_IN';
  DateTime? get punchedAt => date('punched_at');
  String? get latitude => str('latitude');
  String? get longitude => str('longitude');
  double? get gpsAccuracy => dblOrNull('gps_accuracy_meters');
  double? get officeDistance => dblOrNull('office_distance_meters');
  bool get locationVerified => flag('location_verified');
  bool get faceVerified => flag('face_verified');
  double? get faceSimilarity => dblOrNull('face_similarity');
  String get verificationStatus => text('verification_status');
  bool get isManual => flag('is_manual');
  String? get selfieUrl => ApiConfig.mediaUrl(str('selfie'));
  String? get locationMessage =>
      Json.str(obj('verification_details')['location_message']);
  String? get faceMessage =>
      Json.str(obj('verification_details')['face_verification']);
}

class AttendanceRecord extends JsonModel {
  const AttendanceRecord(super.raw);

  int get id => intOr('id');
  String get employeeCode => text('employee_code');
  String get employeeName => text('employee_name');
  String get shiftName => text('shift_name');
  String get workDateText => text('work_date');
  DateTime? get workDate => date('work_date');
  DateTime? get scheduledStart => date('scheduled_start');
  DateTime? get scheduledEnd => date('scheduled_end');
  DateTime? get checkIn => date('check_in');
  DateTime? get checkOut => date('check_out');
  int get netWorkMinutes => intOr('net_work_minutes');
  int get overtimeMinutes => intOr('overtime_minutes');

  /// Unpaid break time taken off the work time (only when the company deducts it).
  int get breakMinutesDeducted => intOr('break_minutes_deducted');
  int get lateMinutes => intOr('late_minutes');
  int get earlyDepartureMinutes => intOr('early_departure_minutes');
  String get status => text('status');

  /// Batch 59: PUNCH | MANUAL | BULK. MANUAL / BULK = entered by HR.
  String get entrySource => text('entry_source', 'PUNCH').toUpperCase();
  bool get markedByHr => entrySource == 'MANUAL' || entrySource == 'BULK';
  String get manualNote => text('manual_note');

  List<AttendancePunch> get punches {
    final list =
        arr('punches').map((e) => AttendancePunch(Json.map(e))).toList();
    list.sort((a, b) {
      final x = a.punchedAt, y = b.punchedAt;
      if (x == null || y == null) return 0;
      return x.compareTo(y);
    });
    return list;
  }
}

class PunchResult {
  const PunchResult({required this.punch, required this.attendance});
  final AttendancePunch punch;
  final AttendanceRecord attendance;
}

class FaceResult extends JsonModel {
  const FaceResult(super.raw);
  bool get verified => flag('verified');
  String get employeeCode => text('employee_code');
  double? get similarity => dblOrNull('similarity');
}

class AttendanceCorrection extends JsonModel {
  const AttendanceCorrection(super.raw);

  int get id => intOr('id');
  int get attendanceId => intOr('attendance');
  int? get punchId => intOrNull('punch');
  String get workDateText => text('work_date');
  DateTime? get workDate => date('work_date');
  String get fieldName => text('field_name');
  String? get oldValue => str('old_value');
  String? get newValue => str('new_value');
  String get reason => text('reason');
  String get status => text('status');
  String? get reviewNote => str('review_note');
  DateTime? get reviewedAt => date('reviewed_at');
  DateTime? get createdAt => date('created_at');

  /// Batch 53: the other half of a missed-day request (check-in + check-out).
  int? get pairedId => intOrNull('paired_correction_id');

  /// The check-out half, joined in by [pairMissedDays].
  AttendanceCorrection? get pair {
    final m = raw['_pair'];
    return m is Map<String, dynamic> ? AttendanceCorrection(m) : null;
  }

  bool get isMissedDay => pair != null;
}

/// A missed-day request is two rows on the server (check-in and check-out).
/// Keeps one row per pair, the check-in first, with the other under `_pair`.
/// Rows without a pair, or whose pair is not in the list, stay as they are.
List<Map<String, dynamic>> pairMissedDays(List<Map<String, dynamic>> rows) {
  final byId = {for (final r in rows) Json.intOf(r['id']): r};
  final used = <int?>{};
  final out = <Map<String, dynamic>>[];
  for (final r in rows) {
    final id = Json.intOf(r['id']);
    if (used.contains(id)) continue;
    final other = byId[Json.intOf(r['paired_correction_id'])];
    if (other == null || other == r) {
      out.add(r);
      continue;
    }
    used
      ..add(id)
      ..add(Json.intOf(other['id']));
    final inFirst =
        (Json.str(r['field_name']) ?? '').toUpperCase() != 'CHECK_OUT';
    final a = inFirst ? r : other, b = inFirst ? other : r;
    out.add({...a, '_pair': b});
  }
  return out;
}
