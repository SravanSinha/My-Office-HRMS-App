import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/shift_swap_model.dart';

class ShiftSwapService {
  ShiftSwapService._();
  static final ShiftSwapService instance = ShiftSwapService._();

  final ApiService _api = ApiService.instance;

  /// Colleagues you can swap with on [swapDate] (`YYYY-MM-DD`). A 400 message
  /// explains why YOU cannot swap that day, so show it as it is.
  Future<ApiResult<SwapPeersResult>> peers({required String swapDate, String? search}) async {
    final res = await _api.post(ApiConfig.swapPeers, body: {
      'swap_date': swapDate,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    });
    return res.map((d) => SwapPeersResult(Json.map(d)));
  }

  Future<ApiResult<ShiftSwap>> create({
    required int peerId,
    required String swapDate,
    String reason = '',
  }) async {
    final res = await _api.post(ApiConfig.swapCreate, body: {
      'peer_id': peerId,
      'swap_date': swapDate,
      if (reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
    return res.map((d) => ShiftSwap(Json.map(d)));
  }

  /// [direction]: SENT | RECEIVED | ALL. Newest first, up to 100 rows.
  Future<ApiResult<List<ShiftSwap>>> mine({String direction = 'ALL', String? status}) async {
    final res = await _api.post(ApiConfig.swapMy, body: {
      'direction': direction,
      if (status != null) 'status': status,
      'page': 1,
      'page_size': 100,
    });
    return res.map((d) => Json.list(d).map((e) => ShiftSwap(Json.map(e))).toList());
  }

  Future<ApiResult<ShiftSwap>> respond({required int swapId, required bool accept, String note = ''}) async {
    final res = await _api.post(ApiConfig.swapRespond, body: {
      'swap_id': swapId,
      'accept': accept,
      if (note.trim().isNotEmpty) 'note': note.trim(),
    });
    return res.map((d) => ShiftSwap(Json.map(d)));
  }

  Future<ApiResult<ShiftSwap>> cancel({required int swapId, String reason = ''}) async {
    final res = await _api.post(ApiConfig.swapCancel, body: {
      'swap_id': swapId,
      if (reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
    return res.map((d) => ShiftSwap(Json.map(d)));
  }
}
