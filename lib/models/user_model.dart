import '../config/api_config.dart';
import '../core/network/api_service.dart';
import 'team_model.dart';

/// The `user` object returned by /accounts/login/ and /accounts/my-profile/.
class UserModel extends JsonModel {
  const UserModel(super.raw);

  int get id => intOr('id');
  String get username => text('username');
  String get firstName => text('first_name');
  String get lastName => text('last_name');
  String get email => text('email');
  String get mobile => text('mobile');
  bool get isActive => flag('is_active', true);
  DateTime? get joinedAt => date('date_joined');

  String get fullName {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? username : n;
  }

  /// Label for badges, taken from `role_details.name`.
  String get roleName => Json.str(obj('role_details')['name']) ?? 'Employee';

  String? get photoUrl => ApiConfig.mediaUrl(str('profile_photo'));

  // ---- added to /accounts/my-profile/ (not present in the login response) ----

  /// Name of the account role (accounts.Role), or null.
  String? get accountRole => str('account_role');
  bool get isOrgOwner => flag('is_org_owner');

  /// Organization the profile was resolved for, `{id, name}`, or null.
  String? get organizationName => Json.str(obj('organization')['name']);

  /// `employee` block: null when no employee row is linked to the account.
  Map<String, dynamic> get _employee => obj('employee');
  bool get hasEmployee => _employee.isNotEmpty;
  String? get employeeCode => Json.str(_employee['employee_code']);
  String? get employeeName => Json.str(_employee['full_name']);
  String? get branchName => Json.str(_employee['branch'] is Map ? Json.map(_employee['branch'])['name'] : null);
  String? get departmentName => Json.str(_employee['department'] is Map ? Json.map(_employee['department'])['name'] : null);
  String? get designationName => Json.str(_employee['designation'] is Map ? Json.map(_employee['designation'])['name'] : null);
  String? get reportsToName => Json.str(_employee['reports_to'] is Map ? Json.map(_employee['reports_to'])['full_name'] : null);
  String? get accessRoleName => Json.str(obj('access_role')['name']);

  // ---- reporting manager (batch 32), from /accounts/my-profile/ ----

  /// Manager block; empty (not a manager) until my-profile has been loaded.
  ReportingManagerInfo get reportingManager => ReportingManagerInfo(obj('reporting_manager'));
  bool get isReportingManager => reportingManager.isManager;

  // ---- batch 51 ----

  /// The password was set by HR (or a reset) and should be changed.
  bool get passwordIsTemporary => flag('password_is_temporary');
}
