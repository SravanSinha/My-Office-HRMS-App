import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/calendar_model.dart';

class CalendarService {
  CalendarService._();
  static final CalendarService instance = CalendarService._();

  final ApiService _api = ApiService.instance;

  /// Merged calendar for the logged-in employee. Maximum range: 367 days.
  Future<ApiResult<List<CalendarDay>>> range(DateTime from, DateTime to) async {
    String ymd(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final res = await _api.post(ApiConfig.employeeCalendar, body: {
      'date_from': ymd(from),
      'date_to': ymd(to),
    });
    return res.map((d) => Json.list(Json.map(d)['calendar']).map((e) => CalendarDay(Json.map(e))).toList());
  }
}
