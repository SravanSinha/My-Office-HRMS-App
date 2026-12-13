import '../core/network/api_service.dart';
import 'shift_model.dart';

/// A shift as it appears inside a swap (`start_time` / `end_time` are HH:MM).
class SwapShift extends JsonModel {
  const SwapShift(super.raw);

  int get id => intOr('id');
  String get name => text('name', 'Shift');
  String get startTime => text('start_time');
  String get endTime => text('end_time');
  bool get crossesMidnight => flag('crosses_midnight');

  String get timeRange => '${ShiftAssignment.clock(startTime)} – ${ShiftAssignment.clock(endTime)}';
}

/// Requester, colleague or "with" person.
class SwapPerson extends JsonModel {
  const SwapPerson(super.raw);

  int get id => intOr('id');
  String get code => text('employee_code');
  String get name => text('name');
  String get department => text('department');
  String get designation => text('designation');
  String get branch => text('branch');

  /// "Ops · Pune"
  String get place => [department, branch].where((e) => e.isNotEmpty).join(' · ');
}

/// A colleague you can swap with on a date (from `shift-swaps/peers/`).
class SwapPeer extends SwapPerson {
  const SwapPeer(super.raw);

  SwapShift? get shift => raw['shift'] is Map ? SwapShift(obj('shift')) : null;
}

class SwapPeersResult extends JsonModel {
  const SwapPeersResult(super.raw);

  SwapShift? get myShift => raw['my_shift'] is Map ? SwapShift(obj('my_shift')) : null;
  List<SwapPeer> get peers => arr('peers').map((e) => SwapPeer(Json.map(e))).toList();
}

/// The swap object returned by every swap endpoint.
class ShiftSwap extends JsonModel {
  const ShiftSwap(super.raw);

  int get id => intOr('id');
  DateTime? get swapDate => date('swap_date');

  /// PENDING_PEER | PENDING_APPROVAL | APPROVED | REJECTED | CANCELLED | EXPIRED
  String get status => text('status').toUpperCase();
  String get statusDisplay => text('status_display', Json.humanize(status));

  SwapPerson get requester => SwapPerson(obj('requester'));
  SwapPerson get peer => SwapPerson(obj('peer'));
  SwapShift get requesterShift => SwapShift(obj('requester_shift'));
  SwapShift get peerShift => SwapShift(obj('peer_shift'));

  String get reason => text('reason');
  String get peerNote => text('peer_note');
  String get reviewNote => text('review_note');
  String? get reviewedByName => str('reviewed_by_name');
  DateTime? get reviewedAt => date('reviewed_at');

  /// PEER or APPROVER when the request was rejected.
  String get rejectedByRole => text('rejected_by_role').toUpperCase();
  String get cancelReason => text('cancel_reason');
  String? get cancelledByName => str('cancelled_by_name');
  DateTime? get createdAt => date('created_at');

  /// SENT | RECEIVED (filled on the employee screens).
  String get direction => text('direction').toUpperCase();
  bool get isSent => direction == 'SENT';
  bool get isReceived => direction == 'RECEIVED';
  bool get canRespond => flag('can_respond');
  bool get canCancel => flag('can_cancel');

  /// The other employee, seen from the signed-in user.
  SwapPerson get other => isReceived ? requester : peer;

  /// The shift the signed-in user gives away and the one they will work.
  SwapShift get myShift => isReceived ? peerShift : requesterShift;
  SwapShift get theirShift => isReceived ? requesterShift : peerShift;
}

/// `data.upcoming_swaps` of `attendance/my-shifts/`.
class UpcomingSwap extends JsonModel {
  const UpcomingSwap(super.raw);

  int get swapId => intOr('swap_id');
  DateTime? get swapDate => date('swap_date');
  SwapShift get shift => SwapShift(obj('shift'));
  SwapPerson get withEmployee => SwapPerson(obj('with_employee'));
}
