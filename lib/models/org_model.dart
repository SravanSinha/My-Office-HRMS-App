import '../config/api_config.dart';
import '../core/network/api_service.dart';

/// One person in Team structure (employees/org-chart/ node). [children] is
/// mutable: branches load when they are opened.
class OrgNode {
  OrgNode(this.raw, {this.fromChain = false})
      : children = Json.list(raw['children']).map((e) => OrgNode(Json.map(e))).toList();

  final Map<String, dynamic> raw;

  /// Came from reporting-chain/ (a manager above me): the full card is not
  /// mine to open, and their other people are not shown.
  final bool fromChain;

  List<OrgNode> children;

  int get id => Json.intOf(raw['id']) ?? 0;
  String get code => Json.str(raw['employee_code']) ?? '';
  String get name => Json.str(raw['name']) ?? code;
  String? get designation => Json.str(raw['designation']);
  String? get department => Json.str(raw['department']);
  String? get branch => Json.str(raw['branch']);
  String? get photoUrl => ApiConfig.mediaUrl(Json.str(raw['profile_photo']));

  /// PRESENT | ABSENT | HALF_DAY | ON_LEAVE | NOT_IN | ...
  String? get today => Json.str(raw['today'])?.toUpperCase();
  int? get reportsToId => Json.intOf(raw['reports_to_id']);
  bool get managerInactive => Json.boolOf(raw['manager_inactive'], false);
  int get directCount => Json.intOf(raw['direct_count']) ?? 0;
  int get teamCount => Json.intOf(raw['team_count']) ?? 0;
  int get pendingRequests => Json.intOf(raw['pending_requests']) ?? 0;

  /// More people below that were not sent yet.
  bool get hasMore => Json.boolOf(raw['has_more'], false);

  bool get hasTeam => directCount > 0;
  bool get needsLoad => hasTeam && (hasMore || children.isEmpty) && !fromChain;
}

/// employees/org-chart/ answer.
class OrgChart {
  OrgChart(Map<String, dynamic> m)
      : scope = (Json.str(m['scope']) ?? 'self').toLowerCase(),
        me = Json.intOf(m['me']),
        roots = Json.list(m['roots']).map((e) => OrgNode(Json.map(e))).toList(),
        unassigned = Json.list(m['unassigned']).map((e) => OrgNode(Json.map(e))).toList(),
        loops = Json.list(m['loops'])
            .map((l) => Json.list(l).map((e) => OrgNode(Json.map(e))).toList())
            .toList(),
        total = Json.intOf(m['total']) ?? 0;

  /// all (view-all access) | company | branch | department | line_and_peers |
  /// my_line (what the company lets employees see).
  final String scope;
  final int? me;
  List<OrgNode> roots;
  final List<OrgNode> unassigned;
  final List<List<OrgNode>> loops;
  final int total;

  bool get isAll => scope == 'all';

  /// A short line saying what this view covers.
  String get caption => switch (scope) {
        'all' || 'company' => 'Whole company',
        'branch' => 'Your branch',
        'department' => 'Your department',
        'line_and_peers' => 'Your line and peers',
        'my_line' => 'Your reporting line',
        _ => '',
      };
}

/// employees/org-chart/card/ answer: the node plus contact and manager.
class OrgCard {
  OrgCard(this.raw) : node = OrgNode(raw);

  final Map<String, dynamic> raw;
  final OrgNode node;

  String? get workEmail => Json.str(raw['work_email']);
  String? get mobile => Json.str(raw['mobile']);
  String? get personalEmail => Json.str(raw['personal_email']);
  DateTime? get joiningDate => Json.date(raw['joining_date']);
  String? get employmentType => Json.str(raw['employment_type']);
  String? get managerName => Json.str(Json.map(raw['manager'])['name']);
  int? get managerId => Json.intOf(Json.map(raw['manager'])['id']);
  List<({int id, String name})> get chain => [
        for (final e in Json.list(raw['reporting_chain']))
          (id: Json.intOf(Json.map(e)['id']) ?? 0, name: Json.str(Json.map(e)['name']) ?? ''),
      ];
  bool get isMe => Json.boolOf(raw['is_me'], false);
  int get pendingTotal => Json.intOf(raw['pending_total']) ?? 0;
}
