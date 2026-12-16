import '../core/network/api_service.dart';

class LeaveType extends JsonModel {
  const LeaveType(super.raw);

  int get id => intOr('id');
  String get name => text('name');
  String get code => text('code');
  String? get description => str('description');
  double get annualAllocation => dbl('annual_allocation');
  bool get isPaid => flag('is_paid', true);

  /// False when the type is limited to another gender / employment type.
  bool get appliesToMe => flag('applies_to_me', true);

  /// Unused days can move to next year (up to [maxCarryForwardDays]).
  bool get carryForward => flag('carry_forward_enabled');
  double? get maxCarryForwardDays => dblOrNull('max_carry_forward_days');
}

class LeaveBalance extends JsonModel {
  const LeaveBalance(super.raw);

  int get id => intOr('id');
  int get leaveTypeId => intOr('leave_type');
  String get leaveTypeName => text('leave_type_name');
  int get leaveYear => intOr('leave_year');
  double get opening => dbl('opening_balance');
  double get allocated => dbl('allocated_days');
  double get used => dbl('used_days');
  double get pending => dbl('pending_days');
  double get available => dbl('available_days');
}

class LeaveApplication extends JsonModel {
  const LeaveApplication(super.raw);

  int get id => intOr('id');
  int get leaveTypeId => intOr('leave_type');
  String get leaveTypeName => text('leave_type_name');
  DateTime? get startDate => date('start_date');
  DateTime? get endDate => date('end_date');
  double get totalDays => dbl('total_days');
  String get reason => text('reason');
  String get status => text('status');
  String? get reviewedByName => str('reviewed_by_name');
  DateTime? get reviewedAt => date('reviewed_at');
  String? get reviewRemarks => str('review_remarks');
  DateTime? get createdAt => date('created_at');

  bool get canCancel {
    final s = status.toUpperCase();
    return s == 'PENDING' || s == 'APPROVED';
  }
}
