import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/attendance_model.dart';
import '../models/register_model.dart';

class AttendanceService {
  AttendanceService._();
  static final AttendanceService instance = AttendanceService._();

  final ApiService _api = ApiService.instance;

  /// Check-in or check-out (the server decides). The employee id is never sent.
  Future<ApiResult<PunchResult>> punch({
    double? latitude,
    double? longitude,
    double? accuracy,
    String? selfiePath,
  }) async {
    final fields = <String, dynamic>{
      if (latitude != null) 'latitude': latitude.toStringAsFixed(7),
      if (longitude != null) 'longitude': longitude.toStringAsFixed(7),
      if (accuracy != null) 'gps_accuracy_meters': accuracy.toStringAsFixed(1),
    };
    final res = await _api.post(
      ApiConfig.punch,
      fields: fields,
      files: [if (selfiePath != null) UploadFile('selfie', selfiePath)],
    );
    return res.map((d) {
      final m = Json.map(d);
      return PunchResult(
        punch: AttendancePunch(Json.map(m['punch'])),
        attendance: AttendanceRecord(Json.map(m['attendance'])),
      );
    });
  }

  Future<ApiResult<List<AttendanceRecord>>> myAttendance({
    String? workDate,
    String? fromDate,
    String? toDate,
  }) async {
    final res = await _api.post(ApiConfig.myAttendance, body: {
      if (workDate != null) 'work_date': workDate,
      if (fromDate != null) 'from_date': fromDate,
      if (toDate != null) 'to_date': toDate,
    });
    return res.map(
        (d) => Json.list(d).map((e) => AttendanceRecord(Json.map(e))).toList());
  }

  /// My days between [from] and [to] (at most 62 days) with status codes,
  /// times, leave types and holidays.
  Future<ApiResult<RegisterMonth>> register(DateTime from, DateTime to) async {
    String ymd(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final res = await _api.post(ApiConfig.attendanceRegister, body: {
      'scope': 'self',
      'from_date': ymd(from),
      'to_date': ymd(to),
    });
    return res.map(RegisterMonth.fromJson);
  }

  Future<ApiResult<AttendanceRecord>> detail(int attendanceId) async {
    final res = await _api.post(ApiConfig.attendanceDetail,
        body: {'attendance_id': attendanceId});
    return res.map((d) => AttendanceRecord(Json.map(d)));
  }

  Future<ApiResult<AttendanceCorrection>> createCorrection({
    required int attendanceId,
    int? punchId,
    required String fieldName,
    required String newValue,
    required String reason,
  }) async {
    final res = await _api.post(ApiConfig.correctionCreate, body: {
      'attendance': attendanceId,
      if (punchId != null) 'punch': punchId,
      'field_name': fieldName,
      'new_value': newValue,
      'reason': reason,
    });
    return res.map((d) => AttendanceCorrection(Json.map(d)));
  }

  /// My own correction requests. `scope: self` keeps a manager's team
  /// requests out of this list (they are under Inbox > Approvals).
  Future<ApiResult<List<AttendanceCorrection>>> corrections({
    String? status,
    String? fromDate,
    String? toDate,
    String scope = 'self',
  }) async {
    final res = await _api.post(ApiConfig.correctionList, body: {
      'scope': scope,
      if (status != null) 'status': status,
      if (fromDate != null) 'from_date': fromDate,
      if (toDate != null) 'to_date': toDate,
    });
    return res.map((d) => pairMissedDays(Json.list(d).map(Json.map).toList())
        .map(AttendanceCorrection.new)
        .toList());
  }

  /// POST attendance/corrections/missed-day/ - a day with no punches at all.
  /// Creates a PENDING check-in + check-out pair that an admin reviews together.
  /// Dates are sent already formatted: [workDate] as yyyy-MM-dd, the times as
  /// ISO 8601 with an offset.
  Future<ApiResult<dynamic>> missedDayRequest({
    required String workDate,
    required String checkIn,
    required String checkOut,
    required String reason,
  }) {
    return _api.post(ApiConfig.correctionMissedDay, body: {
      'work_date': workDate,
      'check_in': checkIn,
      'check_out': checkOut,
      'reason': reason,
    });
  }

  /// POST attendance/corrections/cancel/ - withdraw your own PENDING request
  /// (a missed-day pair is withdrawn together).
  Future<ApiResult<dynamic>> cancelCorrection(int correctionId) {
    return _api.post(ApiConfig.correctionCancel,
        body: {'correction_id': correctionId});
  }

  /// Optional pre-check before punching. Does not record anything.
  Future<ApiResult<FaceResult>> faceTest(String selfiePath) async {
    final res = await _api.post(
      ApiConfig.faceRecognition,
      fields: const {},
      files: [UploadFile('selfie', selfiePath)],
    );
    return res.map((d) => FaceResult(Json.map(d)));
  }
}
