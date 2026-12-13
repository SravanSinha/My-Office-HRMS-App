import '../core/network/api_service.dart';

/// One sign-in related event of the signed-in user.
class SignInEvent extends JsonModel {
  const SignInEvent(super.raw);

  int get id => intOr('id');
  DateTime? get at => date('created_at');

  /// LOGIN | LOGIN_FAILED | LOGOUT | PASSWORD_CHANGE
  String get action => text('action').toUpperCase();
  String get label => text('action_label', Json.humanize(action));
  String get ip => text('ip_address');
  String get device => text('device');
  bool get failed => action == 'LOGIN_FAILED';
}
