import 'package:flutter/widgets.dart' show IconData;
import '../core/network/api_service.dart';

/// `reporting_manager` block of `accounts/my-profile/`.
class ReportingManagerInfo extends JsonModel {
  const ReportingManagerInfo(super.raw);

  bool get enabled => flag('enabled');

  /// DIRECT | ALL_LEVELS
  String get reach => text('reach', 'DIRECT').toUpperCase();

  /// false = hide every manager page.
  bool get isManager => flag('is_reporting_manager');
  int get directReports => intOr('direct_reports');
  int get teamSize => intOr('team_size');
  int get pendingApprovals => intOr('pending_approvals');
  List<String> get permissions => arr('rm_permissions').map((e) => e.toString()).toList();
}

/// Flows a manager can approve. [module] is the backend's key.
class TeamFlow {
  const TeamFlow(this.module, this.label, this.icon);
  final String module;
  final String label;
  final IconData icon;
}

/// One first-step request waiting for the manager (`approvals/team/pending/`).
class TeamApprovalItem extends JsonModel {
  const TeamApprovalItem(super.raw);

  String get module => text('module').toUpperCase();
  String get label => text('label', Json.humanize(module));
  int get id => intOr('id');
  Map<String, dynamic> get employee => obj('employee');
  String get employeeName => Json.str(employee['name']) ?? '';
  String get employeeCode => Json.str(employee['employee_code']) ?? '';
  String get summary => text('summary');
  DateTime? get submittedAt => date('submitted_at');
  Map<String, dynamic> get details => obj('details');

  /// Endpoint to POST the decision to.
  String get reviewEndpoint => text('review_endpoint');
  Map<String, dynamic> get approveRequest => obj('approve_request');
  Map<String, dynamic> get rejectRequest => obj('reject_request');

  /// The body to send. The reject body has an empty field for the note
  /// (`review_remarks`, `review_note`, `note` or `comment`): fill it in.
  Map<String, dynamic> bodyFor({required bool approve, String note = ''}) {
    final body = Map<String, dynamic>.from(approve ? approveRequest : rejectRequest);
    if (!approve) {
      for (final k in body.keys.toList()) {
        if (body[k] is String && (body[k] as String).isEmpty) body[k] = note;
      }
    }
    return body;
  }
}

class TeamPending {
  const TeamPending(this.items, this.total, this.counts);
  final List<TeamApprovalItem> items;
  final int total;

  /// module -> number waiting. Holds only the flows the user may approve.
  final Map<String, int> counts;
}

/// `approvals/team/summary/`
class TeamSummary {
  const TeamSummary(this.total, this.counts);
  final int total;
  final Map<String, int> counts;
}

class TeamMember extends JsonModel {
  const TeamMember(super.raw);

  int get id => intOr('id');
  String get code => text('employee_code');
  String get name => text('name');
  String get designation => text('designation');
  String get department => text('department');
  String? get photo => str('profile_photo');
  bool get isDirect => flag('is_direct', true);

  Map<String, dynamic> get today => obj('today');
  String? get attendanceStatus => Json.str(today['attendance_status']);
  bool get onLeave => Json.boolOf(today['on_leave']);
}

class TeamData {
  const TeamData(this.members, this.enabled, this.reach);
  final List<TeamMember> members;
  final bool enabled;
  final String reach;
}
