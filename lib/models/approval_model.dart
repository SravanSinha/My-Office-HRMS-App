import '../core/network/api_service.dart';

/// One step of an approval ("Usual approver", "HR", ...).
///
/// Two shapes exist in the backend:
///  * most modules: `action` = APPROVED | REJECTED | PENDING | null
///  * gate pass:    `status` = PENDING | WAITING | APPROVED | REJECTED | NOT_REACHED
class ApprovalStage extends JsonModel {
  const ApprovalStage(super.raw);

  int get stage => intOr('stage', 1);
  String get label => text('label', stage == 1 ? 'Approver' : 'Final approver');

  /// APPROVED | REJECTED | PENDING | WAITING | NOT_REACHED | '' (not reached yet).
  String get state {
    final s = text('status').isNotEmpty ? text('status') : text('action');
    return s.toUpperCase();
  }

  String? get byName => str('by_name');
  DateTime? get at => date('at');
  String? get note => str('note');

  bool get isApproved => state == 'APPROVED';
  bool get isRejected => state == 'REJECTED';
  bool get isPending => state == 'PENDING';
}

/// The `approval` block that approval-driven records carry (leave, comp-off,
/// optional holiday, corrections, shift swaps, work diary, expenses, gate pass,
/// exit). With two levels a request stays PENDING after the first approval.
class ApprovalInfo extends JsonModel {
  const ApprovalInfo(super.raw);

  /// The block of a record, or null when it has none.
  static ApprovalInfo? of(Map<String, dynamic> record) {
    final v = record['approval'];
    if (v is! Map) return null;
    final info = ApprovalInfo(Json.map(v));
    return info.stages.isEmpty && info.levels <= 1 ? null : info;
  }

  int get levels => intOr('levels', 1);
  int? get currentStage => intOrNull('current_stage');
  String get status => text('status').toUpperCase();
  String? get finalApprover => str('final_approver');

  /// Gate pass only: HR gave the pass directly.
  bool get issued => flag('issued');

  /// Gate pass only: the signed-in user is the next approver.
  bool get awaitingYou => flag('awaiting_you');

  List<ApprovalStage> get stages => arr('stages').map((e) => ApprovalStage(Json.map(e))).toList();

  /// "Waiting for final approval" style line, or null when nothing to say.
  String? get headline {
    if (issued) return 'Issued by HR';
    final cur = currentStage;
    if (cur == null) return null;
    if (levels > 1 && cur > 1) return 'Waiting for final approval${finalApprover == null ? '' : ' ($finalApprover)'}';
    return 'Waiting for approval';
  }
}
