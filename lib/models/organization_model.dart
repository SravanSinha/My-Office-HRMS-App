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

  String get description => text('description');
  String get gstNumber => text('gst_number');
  String get panNumber => text('pan_number');
  String get registrationNumber => text('registration_number');

  /// Full postal address when the detail API returned it.
  String get address {
    final parts = [str('address_line_1'), str('address_line_2'), str('city'), str('state'), str('pincode')]
        .whereType<String>()
        .where((e) => e.trim().isNotEmpty);
    return parts.join(', ');
  }

  String get location {
    final parts = [str('city'), str('state'), str('country')].whereType<String>();
    return parts.join(', ');
  }
}
