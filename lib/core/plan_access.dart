import '../core/network/api_service.dart';
import '../services/auth_service.dart';

/// Batch 54: modules switched on for the company (`my-profile` plan_access).
///
/// Screens of a module that is not in the list are left out entirely, so
/// menus, grids and the bottom bar close up with no gaps. Without the block
/// (older server, profile not loaded yet) everything is shown, as before.
class PlanAccess {
  PlanAccess._();

  static Map<String, dynamic> get _raw =>
      Json.map(AuthService.instance.user?.raw['plan_access']);

  static bool get known => _raw.isNotEmpty && _raw['modules'] is List;

  static Set<String> get modules =>
      Json.list(_raw['modules']).map((e) => '$e').toSet();

  /// Read-only company (renewal passed): views keep working, changes are refused.
  static bool get readOnly => Json.boolOf(_raw['read_only'], false);

  /// True when [module] is in the plan. Core screens pass null.
  static bool on(String? module) =>
      module == null || !known || modules.contains(module);

  /// Module of each sidebar / search destination (null = core, always shown).
  static const Map<String, String> menuModule = {
    'attendance': 'attendance',
    'shifts': 'attendance',
    'shift_swaps': 'attendance',
    'gate_pass': 'gatepass',
    'leave': 'leave',
    'payslips': 'payroll',
    'salary': 'payroll',
    'reimbursements': 'expenses',
    'loans': 'payroll_extras',
    'bonus': 'payroll_extras',
    'tax': 'payroll_extras',
    'projects': 'projects',
    'worklog': 'worklog',
    'performance': 'performance',
    'kudos': 'engagement',
    'surveys': 'engagement',
    'referrals': 'recruitment',
    'interviews': 'recruitment',
    'helpdesk': 'helpdesk',
    'assets': 'assets',
    'visitors': 'visitors',
    'exit': 'exits',
  };

  static bool menu(String id) => on(menuModule[id]);

  /// Bottom tabs: attendance, leave and payroll can be off; Home and Inbox never.
  static bool tab(int index) =>
      on(const {1: 'attendance', 2: 'leave', 3: 'payroll'}[index]);
}

/// Batch 59: how the company takes attendance (`my-profile` data.attendance).
/// Without the block (older server) everything works as before: punch with
/// a selfie and location.
class AttendanceMode {
  AttendanceMode._();

  static Map<String, dynamic> get _raw =>
      Json.map(AuthService.instance.user?.raw['attendance']);

  /// PUNCH | MANUAL | BOTH
  static String get mode => (Json.str(_raw['mode']) ?? 'PUNCH').toUpperCase();

  /// False in MANUAL mode: HR enters attendance, the punch screen is hidden.
  static bool get canPunch => Json.boolOf(_raw['can_punch'], true);

  /// False: no selfie needed (one sent anyway is only kept).
  static bool get photoRequired => Json.boolOf(_raw['photo_required'], true);

  /// False: GPS is optional (kept for the record, never refused).
  static bool get locationRequired =>
      Json.boolOf(_raw['location_required'], true);
}
