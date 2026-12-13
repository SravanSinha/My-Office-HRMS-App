import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../models/tax_model.dart';

class TaxService {
  TaxService._();
  static final TaxService instance = TaxService._();

  final ApiService _api = ApiService.instance;

  Map<String, dynamic> _year(int? taxYear) => {if (taxYear != null) 'tax_year': taxYear};

  Future<ApiResult<TaxOverview>> overview({int? taxYear}) async {
    final res = await _api.post(ApiConfig.taxOverview, body: _year(taxYear));
    return res.map((d) => TaxOverview(Json.map(d)));
  }

  /// [regime]: OLD | NEW. Returns the refreshed overview.
  Future<ApiResult<TaxOverview>> chooseRegime(String regime, {int? taxYear}) async {
    final res = await _api.post(ApiConfig.taxRegime, body: {'regime': regime, ..._year(taxYear)});
    return res.map((d) => TaxOverview(Json.map(d)));
  }

  /// Saves the declaration. [items] rows carry `id` (existing), `section`,
  /// `declared_amount`, `description`, `is_senior_citizen`. Returns the refreshed overview.
  Future<ApiResult<TaxOverview>> saveDeclaration({
    int? taxYear,
    required List<Map<String, dynamic>> items,
    List<int> deleteItemIds = const [],
    required bool metroCity,
    required String landlordName,
    required String landlordPan,
    required String prevEmployerName,
    required String prevTaxableSalary,
    required String prevTds,
    required String prevProfessionalTax,
    required String prevPf,
    required bool submit,
  }) async {
    final res = await _api.post(ApiConfig.taxDeclarationSave, body: {
      ..._year(taxYear),
      'items': items,
      'delete_item_ids': deleteItemIds,
      'metro_city': metroCity,
      'landlord_name': landlordName.trim(),
      'landlord_pan': landlordPan.trim().toUpperCase(),
      'prev_employer_name': prevEmployerName.trim(),
      'prev_taxable_salary': prevTaxableSalary.trim().isEmpty ? '0' : prevTaxableSalary.trim(),
      'prev_tds': prevTds.trim().isEmpty ? '0' : prevTds.trim(),
      'prev_professional_tax': prevProfessionalTax.trim().isEmpty ? '0' : prevProfessionalTax.trim(),
      'prev_pf': prevPf.trim().isEmpty ? '0' : prevPf.trim(),
      'submit': submit,
    });
    return res.map((d) => TaxOverview(Json.map(d)));
  }

  /// Multipart upload of one proof. [proofAmount] defaults to the declared amount.
  Future<ApiResult<TaxItem>> uploadProof({required int itemId, required String filePath, String? proofAmount}) async {
    final res = await _api.post(
      ApiConfig.taxProofUpload,
      fields: {
        'item_id': itemId,
        if (proofAmount != null && proofAmount.trim().isNotEmpty) 'proof_amount': proofAmount.trim(),
      },
      files: [UploadFile('file', filePath)],
    );
    return res.map((d) => TaxItem(Json.map(d)));
  }

  Future<ApiResult<TaxComparison>> worksheet({int? taxYear}) async {
    final res = await _api.post(ApiConfig.taxWorksheet, body: _year(taxYear));
    return res.map((d) => TaxComparison(Json.map(d)));
  }

  /// Annual tax computation statement (PDF).
  Future<ApiResult<DownloadedFile>> statement({int? taxYear}) =>
      _api.postFile(ApiConfig.taxStatement, body: _year(taxYear));
}
