import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/attendance_model.dart';
import '../models/team_model.dart';
import 'auth_service.dart';

/// Reporting-manager features: team approvals, my team, history of team
/// requests, and the badge count shown on the menu.
class TeamService extends ChangeNotifier {
  TeamService._();
  static final TeamService instance = TeamService._();

  final ApiService _api = ApiService.instance;

  /// First-step requests waiting for me, per flow.
  Map<String, int> counts = const {};
  int pending = 0;
  Timer? _timer;

  /// Manager pages are shown only for reporting managers.
  bool get isManager => AuthService.instance.user?.isReportingManager ?? false;

  /// Flows whose tabs may be shown (the backend only lists the ones I may approve).
  List<String> get modules => counts.keys.toList();

  // ------------------------------------------------------------------ badge

  /// Loads my-profile (for the manager block) and the pending count. Call once
  /// after sign-in; it keeps itself fresh every few minutes.
  void start() {
    _timer?.cancel();
    refresh(withProfile: true);
    _timer = Timer.periodic(const Duration(minutes: 3), (_) => refresh());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    counts = const {};
    pending = 0;
    notifyListeners();
  }

  Future<void> refresh({bool withProfile = false}) async {
    if (AuthService.instance.status != AuthStatus.signedIn) return;
    if (withProfile ||
        AuthService.instance.user?.raw.containsKey('reporting_manager') !=
            true) {
      await AuthService.instance.fetchProfile();
    }
    if (!isManager) {
      if (pending != 0 || counts.isNotEmpty) {
        pending = 0;
        counts = const {};
        notifyListeners();
      }
      return;
    }
    final r = await summary();
    if (r.ok && r.data != null) {
      pending = r.data!.total;
      counts = r.data!.counts;
      notifyListeners();
    }
  }

  // ----------------------------------------------------------------- calls

  Future<ApiResult<TeamPending>> pendingItems({List<String>? modules}) async {
    final res = await _api.post(ApiConfig.teamPending, body: {
      if (modules != null && modules.isNotEmpty) 'modules': modules,
    });
    return res.map((d) {
      final counts = <String, int>{};
      Json.map(res.envelope['counts'])
          .forEach((k, v) => counts[k] = Json.intOf(v) ?? 0);
      return TeamPending(
        Json.list(d).map((e) => TeamApprovalItem(Json.map(e))).toList(),
        Json.intOf(res.envelope['total']) ?? 0,
        counts,
      );
    });
  }

  Future<ApiResult<TeamSummary>> summary() async {
    final res = await _api.post(ApiConfig.teamSummary);
    return res.map((d) {
      final m = Json.map(d);
      final counts = <String, int>{};
      for (final e in Json.list(m['counts'])) {
        final row = Json.map(e);
        final module = Json.str(row['module']);
        if (module != null) counts[module] = Json.intOf(row['pending']) ?? 0;
      }
      return TeamSummary(Json.intOf(m['total']) ?? 0, counts);
    });
  }

  /// Approve or reject one item: POST its own review endpoint with its own
  /// request body (the reject note goes into the empty field).
  Future<ApiResult<dynamic>> review(TeamApprovalItem item,
      {required bool approve, String note = ''}) async {
    final res = await _api.post(item.reviewEndpoint,
        body: item.bodyFor(approve: approve, note: note));
    if (res.ok) refresh();
    return res;
  }

  Future<ApiResult<TeamData>> myTeam() async {
    final res = await _api.post(ApiConfig.myTeam);
    return res.map((d) => TeamData(
          Json.list(d).map((e) => TeamMember(Json.map(e))).toList(),
          Json.boolOf(res.envelope['enabled'], true),
          Json.str(res.envelope['reach']) ?? 'DIRECT',
        ));
  }

  /// Requests of my team in one flow (existing list endpoints with scope team).
  Future<ApiResult<List<Map<String, dynamic>>>> history(String module,
      {String? status}) async {
    final path = _historyEndpoint[module];
    if (path == null) return ApiResult.failure('Unknown request type.');
    final awaitingMe = status == 'AWAITING_ME';
    final res = await _api.post(path, body: {
      'scope': 'team',
      // Batch 53: gate passes waiting for my step (reporting managers too).
      if (awaitingMe)
        'awaiting_me': true
      else if (status != null)
        'status': status,
      'page': 1,
      'page_size': 50,
    });
    return res.map((d) {
      final rows = Json.list(d).map(Json.map).toList();
      // A missed-day request is one item (batch 53 paired_correction_id).
      return module == 'ATTENDANCE_REQUEST' ? pairMissedDays(rows) : rows;
    });
  }

  /// Batch 53: approve / reject a gate pass, or verify / return a work diary
  /// entry, straight from the team list (when its actions.can_review is true).
  Future<ApiResult<dynamic>> reviewFromList(String module, int id,
      {required bool approve, String note = ''}) async {
    final ApiResult<dynamic> res = switch (module) {
      'GATEPASS' => await _api.post(ApiConfig.gatePassReview,
          body: {'gate_pass_id': id, 'approve': approve, 'note': note}),
      'WORKLOG' => await _api.post(ApiConfig.worklogReview, body: {
          'entry_id': id,
          'action': approve ? 'APPROVE' : 'RETURN',
          'comment': note
        }),
      _ => ApiResult<dynamic>.failure('Not supported.'),
    };
    if (res.ok) refresh();
    return res;
  }

  static const Map<String, String> _historyEndpoint = {
    'LEAVE': ApiConfig.leaveListTeam,
    'ATTENDANCE_REQUEST': ApiConfig.correctionListTeam,
    'SHIFT_SWAP': ApiConfig.swapListTeam,
    'COMP_OFF': ApiConfig.compOffList,
    'OPTIONAL_HOLIDAY': ApiConfig.optionalList,
    'GATEPASS': ApiConfig.gatePassList,
    'WORKLOG': ApiConfig.worklogListTeam,
    'EXIT': ApiConfig.exitList,
  };
}
