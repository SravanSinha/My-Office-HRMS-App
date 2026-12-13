import '../core/network/api_service.dart';

/// An asset currently issued to me (assets/asset/my-assets/).
/// Cost and internal notes are never sent by the backend.
class MyAsset extends JsonModel {
  const MyAsset(super.raw);

  int get id => intOr('id');
  String get code => text('asset_code');
  String get name => text('name');
  String get category => Json.str(obj('category')['name']) ?? '';
  String? get brand => str('brand');
  String? get modelNumber => str('model_number');
  String? get serialNumber => str('serial_number');
  DateTime? get warrantyUntil => date('warranty_until');
  DateTime? get assignedOn => date('assigned_on');

  /// Warranty is over when the date is before today.
  bool get warrantyExpired {
    final w = warrantyUntil;
    if (w == null) return false;
    final now = DateTime.now();
    return DateTime(w.year, w.month, w.day).isBefore(DateTime(now.year, now.month, now.day));
  }
}
