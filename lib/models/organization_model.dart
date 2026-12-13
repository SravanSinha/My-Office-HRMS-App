import '../config/api_config.dart';
import '../core/network/api_service.dart';

/// An organization from /accounts/organization/my-organizations/.
class OrganizationModel extends JsonModel {
  const OrganizationModel(super.raw);

  int get id => intOr('id');
  String get name => text('organization_name');
  String get legalName => text('legal_name');
  String get code => text('organization_code');
  String get businessType => text('business_type');
  String get industry => text('industry');
  String get email => text('email');
  String get phone => text('phone_number');
  String get website => text('website');
  String? get logoUrl => ApiConfig.mediaUrl(str('logo'));

  String get location {
    final parts = [str('city'), str('state'), str('country')].whereType<String>();
    return parts.join(', ');
  }
}
