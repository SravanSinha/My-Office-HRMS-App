import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/asset_model.dart';

class AssetService {
  AssetService._();
  static final AssetService instance = AssetService._();

  final ApiService _api = ApiService.instance;

  /// POST assets/asset/my-assets/ - assets currently issued to me.
  Future<ApiResult<List<MyAsset>>> myAssets() async {
    final res = await _api.post(ApiConfig.myAssets, body: const {});
    final mapped = res.map((d) => Json.list(d).map((e) => MyAsset(Json.map(e))).toList());
    if (mapped.ok) {
      mapped.data!.sort((a, b) {
        final x = a.assignedOn, y = b.assignedOn;
        if (x == null || y == null) return 0;
        return y.compareTo(x);
      });
    }
    return mapped;
  }
}
