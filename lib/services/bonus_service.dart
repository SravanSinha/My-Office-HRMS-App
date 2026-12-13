import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/bonus_model.dart';

class BonusService {
  BonusService._();
  static final BonusService instance = BonusService._();

  final ApiService _api = ApiService.instance;

  /// Accrued balances (with recent entries) and bonus payouts.
  Future<ApiResult<BonusData>> mine() async {
    final res = await _api.post(ApiConfig.bonusMy, body: const {});
    return res.map((d) {
      final m = Json.map(d);
      return BonusData(
        Json.list(m['accrued']).map((e) => BonusAccrual(Json.map(e))).toList(),
        Json.list(m['payouts']).map((e) => BonusPayout(Json.map(e))).toList(),
      );
    });
  }
}
