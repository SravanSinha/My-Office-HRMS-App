import '../core/network/api_service.dart';

/// A visit where I am the host (visitors/visit/my-visitors/).
/// ID proof, photo and front-desk notes are never sent to employees.
class MyVisit extends JsonModel {
  const MyVisit(super.raw);

  int get id => intOr('id');
  String get code => text('visit_code');
  String get visitorName => text('visitor_name', 'Visitor');
  String? get mobile => str('visitor_mobile');
  String? get company => str('visitor_company');
  int get count => intOr('visitor_count', 1);
  String get purpose => text('purpose');
  String? get purposeNote => str('purpose_note');
  DateTime? get checkInAt => date('check_in_at');
  DateTime? get checkOutAt => date('check_out_at');

  /// Still inside the office.
  bool get isInside => checkInAt != null && checkOutAt == null;
}
