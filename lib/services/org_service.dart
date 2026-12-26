import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/org_model.dart';

/// Team structure (batch 62): who reports to whom.
class OrgService {
  OrgService._();
  static final OrgService instance = OrgService._();
  final ApiService _api = ApiService.instance;

  /// The tree I may see. The server always includes my line up to the top
  /// and everyone below me; views of 300 people or fewer come fully opened,
  /// bigger ones 2 levels deep (open more with [children]).
  Future<ApiResult<OrgChart>> chart() async =>
      (await _api.post(ApiConfig.orgChart, body: {'depth': 2})).map((d) => OrgChart(Json.map(d)));

  Future<ApiResult<List<OrgNode>>> children(int employeeId) async =>
      (await _api.post(ApiConfig.orgChartChildren, body: {'employee_id': employeeId, 'depth': 1}))
          .map((d) => Json.list(Json.map(d)['children']).map((e) => OrgNode(Json.map(e))).toList());

  Future<ApiResult<OrgCard>> card(int employeeId) async =>
      (await _api.post(ApiConfig.orgChartCard, body: {'employee_id': employeeId}))
          .map((d) => OrgCard(Json.map(d)));

  /// The people above [employeeId] (default me), nearest first.
  Future<ApiResult<List<OrgNode>>> reportingChain([int? employeeId]) async =>
      (await _api.post(ApiConfig.reportingChain,
              body: {if (employeeId != null) 'employee_id': employeeId}))
          .map((d) => Json.list(Json.map(d)['chain'])
              .map((e) => OrgNode({...Json.map(e), 'children': const []}))
              .toList());

  /// org-chart/ {search}: everyone I may see whose name, code or job
  /// matches (their managers come along with in_filter false and are left out).
  Future<ApiResult<List<OrgNode>>> search(String q) async =>
      (await _api.post(ApiConfig.orgChart, body: {'search': q})).map((d) {
        final out = <OrgNode>[];
        void walk(dynamic raw) {
          final m = Json.map(raw);
          if (Json.boolOf(m['in_filter'], true)) out.add(OrgNode({...m, 'children': const []}));
          for (final c in Json.list(m['children'])) {
            walk(c);
          }
        }

        for (final r in Json.list(Json.map(d)['roots'])) {
          walk(r);
        }
        return out;
      });
}
