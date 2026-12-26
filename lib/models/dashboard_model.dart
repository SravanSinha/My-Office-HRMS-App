import '../config/api_config.dart';
import '../core/network/api_service.dart';

/// `{type, labels, series:[{name, data}]}` as sent by the dashboard API.
class DashChart extends JsonModel {
  const DashChart(super.raw);

  String get type => text('type', 'bar');
  List<String> get labels => arr('labels').map((e) => Json.str(e) ?? '').toList();
  List<DashSeries> get series => arr('series').map((e) => DashSeries(Json.map(e))).toList();
  bool get isEmpty => labels.isEmpty || series.isEmpty;
}

class DashSeries extends JsonModel {
  const DashSeries(super.raw);
  String get name => text('name');
  List<double> get data => arr('data').map((e) => Json.dblOf(e) ?? 0).toList();
}

/// A person in the celebrations widget.
class DashPerson extends JsonModel {
  const DashPerson(super.raw);
  int get employeeId => intOr('employee_id');
  String get name => text('name');
  String get department => text('department');
  String get designation => text('designation');
  String? get photoUrl => ApiConfig.mediaUrl(str('photo'));

  /// Only anniversaries carry this.
  int get years => intOr('years');
}

class DashCelebrations extends JsonModel {
  const DashCelebrations(super.raw);
  List<DashPerson> get birthdays => arr('birthdays').map((e) => DashPerson(Json.map(e))).toList();
  List<DashPerson> get anniversaries => arr('anniversaries').map((e) => DashPerson(Json.map(e))).toList();
  int get count => birthdays.length + anniversaries.length;
}

class DashShift extends JsonModel {
  const DashShift(super.raw);
  String get name => text('name');

  /// "HH:MM"
  String get start => text('start');
  String get end => text('end');
}

class DashToday extends JsonModel {
  const DashToday(super.raw);

  /// WORKING | WEEKLY_OFF | HOLIDAY ... (null when unknown).
  String? get dayType => str('day_type');
  DashShift? get shift => raw['shift'] is Map ? DashShift(obj('shift')) : null;

  /// "HH:MM" in the organisation's time zone.
  String? get checkIn => str('check_in');
  String? get checkOut => str('check_out');
  String get status => text('status', 'NOT_PUNCHED');
  int get lateMinutes => intOr('late_minutes');
  int get overtimeMinutes => intOr('overtime_minutes'); // batch 64
  double get workedHours => dbl('worked_hours');
  bool get remote => flag('remote');
  bool get punchedIn => checkIn != null;
  bool get isOpen => checkIn != null && checkOut == null;
  bool get isDayOff {
    final t = (dayType ?? '').toUpperCase();
    return t.contains('HOLIDAY') || t.contains('OFF');
  }
}

class DashMonth extends JsonModel {
  const DashMonth(super.raw);
  int get present => intOr('present');
  int get halfDays => intOr('half_days');
  int get absent => intOr('absent');
  int get onLeave => intOr('on_leave');
  int get lateDays => intOr('late_days');
  int get lateMinutes => intOr('late_minutes');
  /// Batch 64 sends overtime_minutes / overtime_days; older servers overtime_hours.
  double get overtimeHours =>
      raw['overtime_minutes'] != null ? intOr('overtime_minutes') / 60 : dbl('overtime_hours');
  int get overtimeDays => intOr('overtime_days');
  DashChart get chart => DashChart(obj('chart'));
}

class DashLeaveBalance extends JsonModel {
  const DashLeaveBalance(super.raw);
  String get leaveType => text('leave_type');
  String get code => text('code');
  double get allocated => dbl('allocated');
  double get used => dbl('used');
  double get pending => dbl('pending');
  double get available => dbl('available');
}

class DashRecentLeave extends JsonModel {
  const DashRecentLeave(super.raw);
  int get id => intOr('id');
  String get leaveType => text('leave_type');
  DateTime? get from => date('from');
  DateTime? get to => date('to');
  double get days => dbl('days');
  String get status => text('status');
}

class DashTask extends JsonModel {
  const DashTask(super.raw);
  int get id => intOr('id');
  String get title => text('title');
  String get project => text('project');
  DateTime? get dueDate => date('due_date');
  String get status => text('status');
  bool get overdue => flag('overdue');
}

class DashWork extends JsonModel {
  const DashWork(super.raw);
  int get openTickets => intOr('open_tickets');
  int get assignedTickets => intOr('assigned_tickets');
  int get assetsHeld => intOr('assets_held');
  List<DashTask> get tasksDue => arr('tasks_due').map((e) => DashTask(Json.map(e))).toList();
}

class DashHoliday extends JsonModel {
  const DashHoliday(super.raw);
  DateTime? get day => date('date');
  String get name => text('name');
  String get holidayType => text('holiday_type');
  bool get isOptional => flag('is_optional');
}

class DashAnnouncement extends JsonModel {
  const DashAnnouncement(super.raw);
  int get id => intOr('id');
  String get title => text('title');
  String get priority => text('priority', 'NORMAL').toUpperCase();
  bool get isPinned => flag('is_pinned');
}

/// Counts for a day: team, or the whole organisation.
class DashCounts extends JsonModel {
  const DashCounts(super.raw);
  int get teamSize => intOr('team_size');
  int get total => intOr('total');
  int get present => intOr('present');
  int get late => intOr('late');
  int get onLeave => intOr('on_leave');
  int get absent => intOr('absent');
  int get dayOff => intOr('day_off');
  int get notPunched => intOr('not_punched');
}

class DashApprovals extends JsonModel {
  const DashApprovals(super.raw);
  bool get hasLeave => raw['leave'] is Map;
  bool get hasCorrections => raw['attendance_corrections'] is Map;
  int get leave => Json.intOf(obj('leave')['count']) ?? 0;
  int get corrections => Json.intOf(obj('attendance_corrections')['count']) ?? 0;
  int get total => leave + corrections;
}

class DashHeadcount extends JsonModel {
  const DashHeadcount(super.raw);
  int get total => intOr('total');
  int get joined => intOr('joined_this_month');
  int get exited => intOr('exited_this_month');
  int get remote => intOr('remote');
}

class DashHelpdesk extends JsonModel {
  const DashHelpdesk(super.raw);
  int get open => intOr('open');
  int get unassigned => intOr('unassigned');
}

class DashAssets extends JsonModel {
  const DashAssets(super.raw);
  int get total => intOr('total');
  int get warrantyEnding => intOr('warranty_ending_30_days');
  Map<String, dynamic> get byStatus => obj('by_status');
}

class DashVisitors extends JsonModel {
  const DashVisitors(super.raw);
  int get total => intOr('total');
  int get inside => intOr('inside');
}

class DashProjects extends JsonModel {
  const DashProjects(super.raw);
  int get openTasks => intOr('open_tasks');
  int get overdue => intOr('overdue_tasks');
  int get dueThisWeek => intOr('due_this_week');
  Map<String, dynamic> get byStatus => obj('by_status');
}

class DashRecentLeaveRequests extends JsonModel {
  const DashRecentLeaveRequests(super.raw);
  int get pending => intOr('pending');
}

class DashPayroll extends JsonModel {
  const DashPayroll(super.raw);
  bool get hasRun => raw['last_run'] is Map;
  Map<String, dynamic> get lastRun => obj('last_run');
  String get status => Json.str(lastRun['status']) ?? '';
  double get net => Json.dblOf(lastRun['net']) ?? 0;
  int get employees => Json.intOf(lastRun['employees']) ?? 0;
  DateTime? get periodEnd => Json.date(lastRun['period_end']);
}

class DashReceivables extends JsonModel {
  const DashReceivables(super.raw);
  double get outstanding => dbl('outstanding');
  double get overdue => dbl('overdue');
  double get received => dbl('received');
}

class DashExpenses extends JsonModel {
  const DashExpenses(super.raw);
  double get total => dbl('total');
  double get unpaid => dbl('unpaid');
}

class DashRecruitment extends JsonModel {
  const DashRecruitment(super.raw);
  int get openApplicants => intOr('open_applicants');
  int get joiningThisMonth => intOr('joining_this_month');
}

/// The whole `reports/dashboard/` payload. Which widgets exist depends on the
/// signed-in user; the server never sends the others.
class DashboardData extends JsonModel {
  const DashboardData(super.raw);

  List<String> get available => arr('available_widgets').map((e) => Json.str(e) ?? '').toList();
  List<String> get failed => arr('failed_widgets').map((e) => Json.str(e) ?? '').toList();
  Map<String, dynamic> get widgets => obj('widgets');

  bool has(String key) => available.contains(key);
  bool failedOf(String key) => failed.contains(key);
  bool loaded(String key) => widgets[key] != null;

  Map<String, dynamic> _m(String k) => Json.map(widgets[k]);
  List<dynamic> _l(String k) => Json.list(widgets[k]);

  DashToday? get today => loaded('my_today') ? DashToday(_m('my_today')) : null;
  DashMonth? get month => loaded('my_month') ? DashMonth(_m('my_month')) : null;
  List<DashLeaveBalance> get balances => _l('my_leave_balance').map((e) => DashLeaveBalance(Json.map(e))).toList();
  List<DashRecentLeave> get recentLeaves => _l('my_recent_leaves').map((e) => DashRecentLeave(Json.map(e))).toList();
  DashWork? get work => loaded('my_work') ? DashWork(_m('my_work')) : null;
  DashCelebrations get celebrations => DashCelebrations(_m('celebrations'));
  List<DashHoliday> get holidays => _l('upcoming_holidays').map((e) => DashHoliday(Json.map(e))).toList();
  List<DashAnnouncement> get announcements => _l('announcements').map((e) => DashAnnouncement(Json.map(e))).toList();

  DashCounts? get team => loaded('team_today') ? DashCounts(_m('team_today')) : null;
  DashApprovals? get approvals => loaded('pending_approvals') ? DashApprovals(_m('pending_approvals')) : null;
  DashCounts? get org => loaded('org_today') ? DashCounts(_m('org_today')) : null;
  DashChart? get trend => loaded('attendance_trend') ? DashChart(_m('attendance_trend')) : null;
  DashRecentLeaveRequests? get leaveRequests =>
      loaded('recent_leave_requests') ? DashRecentLeaveRequests(_m('recent_leave_requests')) : null;
  DashHeadcount? get headcount => loaded('headcount') ? DashHeadcount(_m('headcount')) : null;
  DashPayroll? get payroll => loaded('payroll_summary') ? DashPayroll(_m('payroll_summary')) : null;
  DashRecruitment? get recruitment => loaded('recruitment_pipeline') ? DashRecruitment(_m('recruitment_pipeline')) : null;
  DashHelpdesk? get helpdesk => loaded('helpdesk') ? DashHelpdesk(_m('helpdesk')) : null;
  DashAssets? get assets => loaded('assets') ? DashAssets(_m('assets')) : null;
  DashVisitors? get visitors => loaded('visitors_today') ? DashVisitors(_m('visitors_today')) : null;
  DashProjects? get projects => loaded('projects') ? DashProjects(_m('projects')) : null;
  DashReceivables? get receivables => loaded('receivables') ? DashReceivables(_m('receivables')) : null;
  DashExpenses? get expenses => loaded('expenses') ? DashExpenses(_m('expenses')) : null;
}
