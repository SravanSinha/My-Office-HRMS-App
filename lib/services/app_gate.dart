import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../core/network/api_service.dart';

/// What the server said about this app version (batch 62).
class AppUpdate {
  const AppUpdate({required this.kind, required this.message, this.storeUrl, this.latest});

  factory AppUpdate.of(dynamic raw, [String fallback = '']) {
    final m = Json.map(raw);
    return AppUpdate(
      kind: (Json.str(m['update']) ?? 'NONE').toUpperCase(),
      message: Json.str(m['message']) ?? fallback,
      storeUrl: Json.str(m['store_url']),
      latest: Json.str(m['latest_version']),
    );
  }

  /// NONE | OPTIONAL | REQUIRED
  final String kind;
  final String message;
  final String? storeUrl;
  final String? latest;

  bool get required => kind == 'REQUIRED';
  bool get optional => kind == 'OPTIONAL';
}

/// One legal document waiting for my acceptance.
class LegalDoc extends JsonModel {
  const LegalDoc(super.raw);

  String get kind => text('kind');
  String get kindLabel => text('kind_label', Json.humanize(kind));
  String get title => text('title', kindLabel);
  String? get version => str('version');
  String? get changeSummary => str('change_summary');
  String? get url => str('url');
  String get content => text('content');
  bool get blocking => flag('blocking');
  DateTime? get requiredFrom => date('required_from');
}

/// App version check and legal documents: decides whether the app must show
/// the update screen or the accept-terms screen before anything else.
class AppGate extends ChangeNotifier {
  AppGate._() {
    _api.onUpdateRequired = (raw, message) {
      final u = AppUpdate.of(raw, message);
      updateRequired = AppUpdate(
          kind: 'REQUIRED', message: u.message.isEmpty ? message : u.message, storeUrl: u.storeUrl);
      notifyListeners();
    };
    _api.onLegalRequired = () {
      if (legalBlocking) return;
      legalBlocking = true;
      notifyListeners();
    };
  }

  static final AppGate instance = AppGate._();
  final ApiService _api = ApiService.instance;

  /// Set when the app is too old: a blocking screen with only "Update".
  AppUpdate? updateRequired;

  /// Set once when a newer version is available; the dialog clears it.
  AppUpdate? optionalUpdate;

  /// Documents waiting (from my-profile `legal`).
  List<LegalDoc> legalPending = const [];

  /// True when the accept page must cover the app.
  bool legalBlocking = false;

  /// The banner was closed for this session.
  bool bannerHidden = false;

  /// EMPLOYEE_ANDROID / EMPLOYEE_IOS, or null on web and desktop (no headers,
  /// no check: the server never blocks a caller without them).
  static String? get platform {
    if (kIsWeb) return null;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'EMPLOYEE_ANDROID',
      TargetPlatform.iOS => 'EMPLOYEE_IOS',
      _ => null,
    };
  }

  /// Sets the headers sent with every request. Called once at start-up.
  void applyHeaders() {
    final p = platform;
    _api.appHeaders = p == null
        ? const {}
        : {'X-App-Platform': p, 'X-App-Version': ApiConfig.appVersion};
  }

  /// accounts/app-version/check/ on start-up (no sign-in needed). Never blocks
  /// on its own failure.
  Future<void> checkVersion() async {
    final p = platform;
    if (p == null) return;
    final res = await _api.post(ApiConfig.appVersionCheck,
        body: {'platform': p, 'version': ApiConfig.appVersion});
    if (!res.ok) return;
    final u = AppUpdate.of(res.data);
    if (u.required) {
      updateRequired = u;
    } else if (u.optional) {
      optionalUpdate = u;
    }
    notifyListeners();
  }

  /// Takes the `legal` rows of my-profile.
  void readProfile(Map<String, dynamic> profile) {
    final rows = Json.list(profile['legal']).map((e) => LegalDoc(Json.map(e))).toList();
    legalPending = rows;
    legalBlocking = rows.any((d) => d.blocking);
    notifyListeners();
  }

  /// subscriptions/legal/my/: the documents with their text.
  Future<ApiResult<List<LegalDoc>>> loadDocuments() async =>
      (await _api.post(ApiConfig.legalMy)).map((d) =>
          Json.list(Json.map(d)['to_accept']).map((e) => LegalDoc(Json.map(e))).toList());

  /// subscriptions/legal/accept/ {kinds}.
  Future<ApiResult<dynamic>> accept(List<String> kinds) async {
    final res = await _api.post(ApiConfig.legalAccept, body: {'kinds': kinds});
    if (res.ok) {
      final left = Json.list(Json.map(res.data)['legal']).map((e) => LegalDoc(Json.map(e))).toList();
      legalPending = left;
      legalBlocking = left.any((d) => d.blocking);
      notifyListeners();
    }
    return res;
  }

  void hideBanner() {
    bannerHidden = true;
    notifyListeners();
  }

  void clearOptional() {
    optionalUpdate = null;
  }

  /// Sign-out: forget this user's documents.
  void reset() {
    legalPending = const [];
    legalBlocking = false;
    bannerHidden = false;
    notifyListeners();
  }

  @visibleForTesting
  void debugReset() {
    updateRequired = null;
    optionalUpdate = null;
    reset();
  }
}
