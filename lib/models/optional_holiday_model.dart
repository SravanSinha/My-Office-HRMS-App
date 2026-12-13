import '../core/network/api_service.dart';

/// One optional holiday of the year (`calendar/optional-holidays/available/`).
class OptionalHoliday extends JsonModel {
  const OptionalHoliday(super.raw);

  int get holidayId => intOr('holiday_id');
  DateTime? get day => date('date');
  String get name => text('name');
  String get holidayType => text('holiday_type');

  /// Your request for it, if any.
  int? get requestId => intOrNull('request_id');

  /// PENDING | APPROVED | REJECTED | null
  String? get requestStatus => str('request_status')?.toUpperCase();
  bool get requested => requestStatus != null;
}

class OptionalQuota extends JsonModel {
  const OptionalQuota(super.raw);

  int get year => intOr('year', DateTime.now().year);
  int get allowed => intOr('allowed');
  int get used => intOr('used');
  int get left => intOr('left');
}

class OptionalAvailable {
  const OptionalAvailable(this.holidays, this.quota);
  final List<OptionalHoliday> holidays;
  final OptionalQuota quota;
}

/// One of my optional-holiday requests (`.../my/`, `.../request/`).
class OptionalRequest extends JsonModel {
  const OptionalRequest(super.raw);

  int get id => intOr('id');

  /// PENDING | APPROVED | REJECTED | CANCELLED
  String get status => text('status').toUpperCase();
  String get reason => text('reason');
  Map<String, dynamic> get holiday => obj('holiday');
  String get holidayName => Json.str(holiday['name']) ?? 'Optional holiday';
  DateTime? get holidayDate => Json.date(holiday['date']);
  String? get reviewedByName => str('reviewed_by_name');
  String get reviewNote => text('review_note');
  DateTime? get createdAt => date('created_at');

  Map<String, dynamic> get employee => obj('employee');
  String get employeeName => Json.str(employee['name']) ?? '';

  bool get canCancel {
    if (status == 'PENDING') return true;
    final d = holidayDate;
    if (status != 'APPROVED' || d == null) return false;
    final now = DateTime.now();
    return d.isAfter(DateTime(now.year, now.month, now.day));
  }
}
