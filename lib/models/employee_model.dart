import '../config/api_config.dart';
import '../core/network/api_service.dart';

class EmployeeDocument extends JsonModel {
  const EmployeeDocument(super.raw);

  int get id => intOr('id');
  String get title => text('title', 'Document');
  String? get description => str('description');
  DateTime? get createdAt => date('created_at');

  /// Full URL when it can be built, otherwise null.
  String? get fileUrl => ApiConfig.mediaUrl(str('file'));
}

/// From /employees/my-profile/.
class EmployeeProfile extends JsonModel {
  const EmployeeProfile(super.raw);

  int get id => intOr('id');
  String get employeeCode => text('employee_code');
  String get fullName => text('full_name');
  String get firstName => text('first_name');
  String get lastName => text('last_name');
  String? get gender => str('gender');
  DateTime? get dateOfBirth => date('date_of_birth');
  String get mobile => text('mobile');
  String? get alternateMobile => str('alternate_mobile');
  String? get personalEmail => str('personal_email');

  String? get address => str('address');
  String? get state => str('state');
  String? get district => str('district');
  String? get taluka => str('taluka');
  String? get pincode => str('pincode');

  /// Structured address line composed from state / district / taluka / pincode.
  String? get structuredAddress {
    final parts = [taluka, district, state, pincode].whereType<String>().toList();
    return parts.isEmpty ? null : parts.join(', ');
  }

  String? get designation => str('designation');
  String? get department => str('department');
  DateTime? get joiningDate => date('joining_date');
  String get employmentStatus => text('employment_status');

  // ---- batch 45 / 46 ----
  String? get oldStaffNumber => str('old_staff_number');

  /// FULL_TIME | PART_TIME | CONTRACT | INTERN | CONSULTANT
  String? get employmentType => str('employment_type');
  DateTime? get employmentEndDate => date('employment_end_date');

  /// No face photo yet and the one-time upload is unused.
  bool get canSetOwnPhoto => flag('can_set_own_photo');
  DateTime? get resignationDate => date('resignation_date');

  /// NOT_APPLICABLE | ON_PROBATION | CONFIRMED
  String get confirmationStatus => text('confirmation_status', 'NOT_APPLICABLE').toUpperCase();
  DateTime? get probationEndDate => date('probation_end_date');
  bool get onProbation => confirmationStatus == 'ON_PROBATION';
  bool get isConfirmed => confirmationStatus == 'CONFIRMED';

  String? get emergencyName => str('emergency_contact_name');
  String? get emergencyNumber => str('emergency_contact_number');
  String? get emergencyRelation => str('emergency_contact_relation');

  String? get photoUrl => ApiConfig.mediaUrl(str('profile_photo'));

  String? get pfUan => str('pf_uan');
  String? get esiIpNumber => str('esi_ip_number');
  String? get panNumber => str('pan_number');
  String? get workStateName => str('work_state_name');
  String? get taxRegime => str('tax_regime');

  /// Voluntary PF percentage, set by HR (read only). Backend sends a string like "0.00".
  double get vpfPercentage => dbl('vpf_percentage');

  /// true = remote / WFH: punching is allowed from anywhere. Set by HR.
  bool get attendanceLocationExempt => flag('attendance_location_exempt');

  String? _refName(String key) => obj(key).isEmpty ? null : Json.str(obj(key)['name']);
  String? get branchName => _refName('branch');
  String? get departmentRefName => _refName('department_ref');
  String? get designationRefName => _refName('designation_ref');
  String? get accessRoleName => _refName('access_role');
  String? get reportsToCode => obj('reports_to').isEmpty ? null : Json.str(obj('reports_to')['employee_code']);
  String? get reportsToName => obj('reports_to').isEmpty ? null : Json.str(obj('reports_to')['full_name']);

  String? get bankAccountNumber => str('bank_account_number');
  String? get bankIfsc => str('bank_ifsc');
  String? get bankName => str('bank_name');
  String? get bankBranch => str('bank_branch');
  String? get upiId => str('upi_id');

  String get organizationName => text('organization_name');

  List<EmployeeDocument> get documents =>
      arr('documents').map((e) => EmployeeDocument(Json.map(e))).toList();
}
