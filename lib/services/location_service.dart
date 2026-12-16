import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/location_model.dart';

/// Location master: states (all), districts of a state, talukas of a
/// district, and the pincode directory. Lists are kept for the session.
class LocationService {
  LocationService._();
  static final LocationService instance = LocationService._();
  final ApiService _api = ApiService.instance;

  List<Place>? _states;
  final Map<int, List<Place>> _districts = {};
  final Map<int, List<Place>> _talukas = {};

  Future<ApiResult<List<Place>>> states() async {
    if (_states != null) return ApiResult(ok: true, statusCode: 200, message: '', data: _states);
    final r = (await _api.post(ApiConfig.locStates)).map((d) => _places(d, 'state_name'));
    if (r.ok) _states = r.data;
    return r;
  }

  Future<ApiResult<List<Place>>> districts(int stateId) async {
    final hit = _districts[stateId];
    if (hit != null) return ApiResult(ok: true, statusCode: 200, message: '', data: hit);
    final r = (await _api.post(ApiConfig.locDistricts, body: {'state_id': stateId}))
        .map((d) => _places(d, 'district_name', 'state_id'));
    if (r.ok) _districts[stateId] = r.data!;
    return r;
  }

  Future<ApiResult<List<Place>>> talukas(int districtId) async {
    final hit = _talukas[districtId];
    if (hit != null) return ApiResult(ok: true, statusCode: 200, message: '', data: hit);
    final r = (await _api.post(ApiConfig.locTalukas, body: {'district_id': districtId}))
        .map((d) => _places(d, 'taluka_name', 'district_id'));
    if (r.ok) _talukas[districtId] = r.data!;
    return r;
  }

  /// 6 digits. Unknown pincodes come back with found = false.
  Future<ApiResult<PincodeInfo>> lookup(String pincode) async =>
      (await _api.post(ApiConfig.pincodeLookup, body: {'pincode': pincode})).map((d) => PincodeInfo(Json.map(d)));

  /// 3+ characters: digits (pincode start) or an area name.
  Future<ApiResult<List<PincodeHit>>> search(String term, {int? stateId}) async =>
      (await _api.post(ApiConfig.pincodeSearch, body: {
        'search': term.trim(),
        if (stateId != null) 'state_id': stateId,
        'limit': 50,
      }))
          .map((d) => Json.list(d).map((e) => PincodeHit(Json.map(e))).toList());

  void clear() {
    _states = null;
    _districts.clear();
    _talukas.clear();
  }

  static List<Place> _places(dynamic d, String nameKey, [String? parentKey]) {
    final out = <Place>[];
    for (final e in Json.list(d)) {
      final m = Json.map(e);
      final name = Json.str(m[nameKey]);
      if (name == null) continue;
      out.add(Place(name, id: Json.intOf(m['id']), parentId: parentKey == null ? null : Json.intOf(m[parentKey])));
    }
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }
}
