import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../config/api_config.dart';

/// Null-safe JSON accessors.
class Json {
  Json._();

  static Map<String, dynamic> map(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  static List<dynamic> list(dynamic v) => v is List ? v : const <dynamic>[];

  static String? str(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty || s == 'null' ? null : s;
  }

  static int? intOf(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt();
    return null;
  }

  static double? dblOf(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  static bool boolOf(dynamic v, [bool fallback = false]) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) {
      final s = v.toLowerCase();
      if (s == 'true') return true;
      if (s == 'false') return false;
    }
    return fallback;
  }

  static DateTime? date(dynamic v) {
    final s = str(v);
    if (s == null) return null;
    return DateTime.tryParse(s)?.toLocal();
  }

  /// "first_name" -> "First Name"
  static String humanize(String key) {
    final words = key.replaceAll('_', ' ').trim().split(RegExp(r'\s+'));
    return words
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join(' ');
  }
}

/// Base class for models that wrap the raw JSON map.
abstract class JsonModel {
  const JsonModel(this.raw);
  final Map<String, dynamic> raw;

  String? str(String key) => Json.str(raw[key]);
  String text(String key, [String fallback = '']) =>
      Json.str(raw[key]) ?? fallback;
  int? intOrNull(String key) => Json.intOf(raw[key]);
  int intOr(String key, [int fallback = 0]) => Json.intOf(raw[key]) ?? fallback;
  double? dblOrNull(String key) => Json.dblOf(raw[key]);
  double dbl(String key, [double fallback = 0]) =>
      Json.dblOf(raw[key]) ?? fallback;
  bool flag(String key, [bool fallback = false]) =>
      Json.boolOf(raw[key], fallback);
  DateTime? date(String key) => Json.date(raw[key]);
  Map<String, dynamic> obj(String key) => Json.map(raw[key]);
  List<dynamic> arr(String key) => Json.list(raw[key]);
}

/// A file to upload as part of a multipart request.
class UploadFile {
  const UploadFile(this.field, this.path);
  final String field;
  final String path;
}

/// A binary file returned by the server (e.g. a payslip PDF).
class DownloadedFile {
  const DownloadedFile(
      {required this.bytes, required this.fileName, required this.contentType});
  final List<int> bytes;
  final String fileName;
  final String contentType;
}

/// Result of every API call. Never throws.
///
/// [message] is the backend message exactly as received (falls back to a
/// generic text only when the server sent nothing usable, e.g. no network).
class ApiResult<T> {
  const ApiResult({
    required this.ok,
    required this.statusCode,
    required this.message,
    this.data,
    this.rawData,
    this.errors = const {},
    this.envelope = const {},
  });

  factory ApiResult.failure(String message, {int statusCode = 0}) =>
      ApiResult<T>(ok: false, statusCode: statusCode, message: message);

  final bool ok;
  final int statusCode;
  final String message;
  final T? data;

  /// The envelope's `data` as received (kept even on failures, e.g.
  /// `remaining_attempts` on an invalid OTP).
  final dynamic rawData;

  /// The envelope's `errors` object (field -> messages).
  final Map<String, dynamic> errors;

  /// The whole response envelope. Some endpoints put extra blocks next to
  /// `data` (`pagination`, `rules`, `quota`, `summary`, `counts`, `total`...).
  final Map<String, dynamic> envelope;

  /// Converts the payload of a successful result. Failures pass through.
  ApiResult<R> map<R>(R Function(dynamic raw) convert) {
    if (!ok) {
      return ApiResult<R>(
        ok: false,
        statusCode: statusCode,
        message: message,
        rawData: rawData,
        errors: errors,
        envelope: envelope,
      );
    }
    try {
      return ApiResult<R>(
        ok: true,
        statusCode: statusCode,
        message: message,
        data: convert(rawData),
        rawData: rawData,
        errors: errors,
        envelope: envelope,
      );
    } catch (_) {
      return ApiResult<R>(
        ok: false,
        statusCode: statusCode,
        message: 'Unexpected response from the server.',
        rawData: rawData,
      );
    }
  }

  /// Field-level validation messages, one readable line per field.
  List<String> get errorLines {
    final out = <String>[];
    errors.forEach((key, value) {
      final text = value is List
          ? value.map((e) => e.toString()).join(' ')
          : value is Map
              ? value.values.map((e) => e.toString()).join(' ')
              : value.toString();
      if (key == 'non_field_errors' || key == 'detail') {
        out.add(text);
      } else {
        out.add('${Json.humanize(key)}: $text');
      }
    });
    return out;
  }
}

/// The one HTTP client of the app. Every request goes through [post].
class ApiService {
  ApiService._() {
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        sendTimeout: ApiConfig.receiveTimeout,
        validateStatus: (_) => true,
        headers: const {'Accept': 'application/json'},
      ),
    );
  }

  static final ApiService instance = ApiService._();

  /// Tests only: answer requests from a fake adapter instead of the network.
  @visibleForTesting
  set testAdapter(HttpClientAdapter adapter) =>
      _dio.httpClientAdapter = adapter;

  late final Dio _dio;

  String? accessToken;
  String? refreshToken;

  /// Set only for multi-organization users (see accounts document, section 5).
  int? organizationId;

  /// Called after a silent token refresh so the new tokens can be stored.
  Future<void> Function(String access, String? refresh)? onTokensRefreshed;

  /// Called once when the session can no longer be recovered.
  void Function(String message)? onSessionExpired;

  bool _expiredNotified = false;

  void resetSessionFlag() => _expiredNotified = false;

  bool _isPublic(String path) => ApiConfig.publicEndpoints.contains(path);

  /// POST [path]. Use [body] for JSON, or [fields] + [files] for multipart.
  Future<ApiResult<dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? fields,
    List<UploadFile> files = const [],
  }) {
    return _withRefresh<dynamic>(path, () => _send(path, body, fields, files));
  }

  /// POST [path] with a JSON [body] and expect a binary file back (a PDF).
  /// A JSON error body is turned into a normal failure with the backend message.
  Future<ApiResult<DownloadedFile>> postFile(String path,
      {Map<String, dynamic>? body}) {
    return _withRefresh<DownloadedFile>(path, () => _sendFile(path, body));
  }

  /// Runs [send]; on a 401 refreshes the tokens once and retries once.
  Future<ApiResult<T>> _withRefresh<T>(
      String path, Future<ApiResult<T>> Function() send) async {
    final usedToken = accessToken;
    var result = await send();
    // Batch 57: signed out by the server (idle too long, or "sign out
    // everywhere"). Refreshing cannot help: back to sign-in with its message.
    if (result.statusCode == 401 &&
        !_isPublic(path) &&
        accessToken != null &&
        isSignedOutByServer(result.rawData)) {
      _expire(result.message);
      return result;
    }
    if (result.statusCode == 401 && !_isPublic(path) && accessToken != null) {
      // Another request may already have refreshed while this one was in
      // flight: then just retry with the new token instead of refreshing again
      // (the old refresh token is dead after a rotation).
      var recovered = accessToken != usedToken;
      if (!recovered) {
        final outcome = await _refreshTokens();
        if (outcome.kind == _RefreshKind.unreachable) {
          // No connection or server error: keep the session, do not log out.
          return result;
        }
        if (outcome.kind == _RefreshKind.rejected) {
          _expire(outcome.message ?? result.message);
          return result;
        }
        recovered = true;
      }
      if (recovered) {
        result = await send(); // retry ONCE
        if (result.statusCode == 401) _expire(result.message); // never loop
      }
    }
    // Company suspended or closed: every company call answers 403 with
    // data.organization_status. Sign out with the server's message.
    if (result.statusCode == 403 &&
        !_isPublic(path) &&
        accessToken != null &&
        isOrganizationBlocked(result.rawData)) {
      _expire(result.message);
    }
    // Batch 54: a module left the plan while the app was open: reload the
    // profile so its screens disappear. The page shows the message as usual.
    if (result.statusCode == 403 &&
        !_isPublic(path) &&
        isModuleRefused(result.rawData)) {
      onModuleRefused?.call();
    }
    if (result.statusCode == 426) {
      onUpdateRequired?.call(result.rawData, result.message);
    }
    if (result.statusCode == 428 &&
        reasonOf(result.rawData) == 'LEGAL_ACCEPTANCE_REQUIRED') {
      onLegalRequired?.call();
    }
    return result;
  }

  /// Called when the server answers 403 MODULE_NOT_IN_PLAN / MODULE_NOT_AVAILABLE.
  void Function()? onModuleRefused;

  /// Batch 62: X-App-Platform / X-App-Version, sent with every request.
  Map<String, String> appHeaders = const {};

  /// Batch 62: any call answered 426 (this app version is no longer supported).
  void Function(dynamic raw, String message)? onUpdateRequired;

  /// Batch 62: any call answered 428 LEGAL_ACCEPTANCE_REQUIRED.
  void Function()? onLegalRequired;

  /// The data.reason of an error envelope, upper case ('' when none).
  static String reasonOf(dynamic raw) =>
      raw is Map ? (Json.str(raw['reason']) ?? '').toUpperCase() : '';

  static bool isSignedOutByServer(dynamic raw) =>
      const {'IDLE_TIMEOUT', 'SIGNED_OUT'}.contains(reasonOf(raw));

  static bool isModuleRefused(dynamic raw) => const {
        'MODULE_NOT_IN_PLAN',
        'MODULE_NOT_AVAILABLE'
      }.contains(reasonOf(raw));

  Future<ApiResult<DownloadedFile>> _sendFile(
      String path, Map<String, dynamic>? body) async {
    try {
      final headers = <String, dynamic>{
        'Accept': 'application/pdf, application/json',
        ...appHeaders,
      };
      if (!_isPublic(path) && accessToken != null) {
        headers['Authorization'] = 'Bearer $accessToken';
      }
      final map = <String, dynamic>{...?body};
      if (organizationId != null &&
          !path.startsWith('accounts/') &&
          !map.containsKey('organization_id')) {
        map['organization_id'] = organizationId;
      }
      final res = await _dio.post<List<int>>(
        path,
        data: map,
        options: Options(
          headers: headers,
          contentType: Headers.jsonContentType,
          responseType: ResponseType.bytes,
        ),
      );
      final code = res.statusCode ?? 0;
      final bytes = res.data ?? const <int>[];
      final type =
          (res.headers.value(Headers.contentTypeHeader) ?? '').toLowerCase();
      final looksPdf = bytes.length > 4 &&
          bytes[0] == 0x25 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x44 &&
          bytes[3] == 0x46;
      if (code >= 200 && code < 300 && (type.contains('pdf') || looksPdf)) {
        final name = _fileNameFrom(res.headers.value('content-disposition')) ??
            'Payslip.pdf';
        return ApiResult<DownloadedFile>(
          ok: true,
          statusCode: code,
          message: 'Done.',
          data: DownloadedFile(
              bytes: bytes,
              fileName: name,
              contentType: type.isEmpty ? 'application/pdf' : type),
        );
      }
      // Not a file: the server sent the normal JSON envelope (usually an error).
      try {
        final decoded = jsonDecode(utf8.decode(bytes, allowMalformed: true));
        if (decoded is Map) {
          final m = Map<String, dynamic>.from(decoded);
          final ok = code >= 200 &&
              code < 300 &&
              (m['status'] is bool ? m['status'] as bool : true);
          return ApiResult<DownloadedFile>(
            ok: false,
            statusCode: code,
            message: ok
                ? 'The server did not send a PDF.'
                : _messageOf(m, code, false),
            rawData: m['data'],
            errors: Json.map(m['errors']),
          );
        }
      } catch (_) {}
      return ApiResult<DownloadedFile>(
        ok: false,
        statusCode: code,
        message: code >= 500
            ? 'The server ran into a problem. Please try again.'
            : 'Unexpected response from the server.',
      );
    } on DioException catch (e) {
      final r = _fromDioError(e);
      return ApiResult<DownloadedFile>(
          ok: false, statusCode: r.statusCode, message: r.message);
    } catch (_) {
      return ApiResult.failure('Something went wrong. Please try again.');
    }
  }

  /// File name from a Content-Disposition header (`filename="x.pdf"`).
  String? _fileNameFrom(String? header) {
    if (header == null) return null;
    final star =
        RegExp(r"filename\*\s*=\s*[^']*'[^']*'([^;]+)", caseSensitive: false)
            .firstMatch(header);
    if (star != null) return Uri.decodeComponent(star.group(1)!.trim());
    final plain = RegExp(r'filename\s*=\s*"?([^";]+)"?', caseSensitive: false)
        .firstMatch(header);
    final name = plain?.group(1)?.trim();
    return name == null || name.isEmpty ? null : name;
  }

  Future<ApiResult<dynamic>> _send(
    String path,
    Map<String, dynamic>? body,
    Map<String, dynamic>? fields,
    List<UploadFile> files,
  ) async {
    try {
      final headers = <String, dynamic>{...appHeaders};
      if (!_isPublic(path) && accessToken != null) {
        headers['Authorization'] = 'Bearer $accessToken';
      }
      final withOrg = organizationId != null && !path.startsWith('accounts/');

      Object payload;
      String contentType;
      if (files.isNotEmpty || fields != null) {
        final map = <String, dynamic>{...?fields};
        if (withOrg && !map.containsKey('organization_id')) {
          map['organization_id'] = organizationId.toString();
        }
        final form = FormData.fromMap(map);
        for (final f in files) {
          final name = f.path.split(RegExp(r'[\\/]')).last;
          form.files.add(
            MapEntry(
                f.field, await MultipartFile.fromFile(f.path, filename: name)),
          );
        }
        payload = form;
        contentType = Headers.multipartFormDataContentType;
      } else {
        final map = <String, dynamic>{...?body};
        if (withOrg && !map.containsKey('organization_id')) {
          map['organization_id'] = organizationId;
        }
        payload = map;
        contentType = Headers.jsonContentType;
      }

      final res = await _dio.post<dynamic>(
        path,
        data: payload,
        options: Options(headers: headers, contentType: contentType),
      );
      return _parse(res);
    } on DioException catch (e) {
      return _fromDioError(e);
    } catch (_) {
      return ApiResult.failure('Something went wrong. Please try again.');
    }
  }

  ApiResult<dynamic> _parse(Response<dynamic> res) {
    final code = res.statusCode ?? 0;
    final is2xx = code >= 200 && code < 300;
    final d = res.data;
    if (d is Map) {
      final m = Map<String, dynamic>.from(d);
      final flag = m['status'];
      final ok = is2xx && (flag is bool ? flag : true);
      return ApiResult<dynamic>(
        ok: ok,
        statusCode: code,
        message: _messageOf(m, code, ok),
        data: m['data'],
        rawData: m['data'],
        errors: Json.map(m['errors']),
        envelope: m,
      );
    }
    return ApiResult<dynamic>(
      ok: false,
      statusCode: code,
      message: code >= 500
          ? 'The server ran into a problem. Please try again.'
          : 'Unexpected response from the server.',
    );
  }

  String _messageOf(Map<String, dynamic> m, int code, bool ok) {
    final msg = Json.str(m['message']);
    if (msg != null) return msg;
    final detail = Json.str(m['detail']);
    if (detail != null) return detail;
    if (ok) return 'Done.';
    final errors = Json.map(m['errors']);
    if (errors.isNotEmpty) {
      final first = errors.values.first;
      return first is List && first.isNotEmpty
          ? first.first.toString()
          : first.toString();
    }
    return 'Request failed (HTTP $code).';
  }

  ApiResult<dynamic> _fromDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiResult.failure(
            'The server took too long to respond. Please try again.');
      default:
        return ApiResult.failure(
            'Unable to reach the server. Please check your internet connection.');
    }
  }

  // ----------------------------------------------------------------- refresh

  Future<_RefreshOutcome>? _refreshInFlight;

  /// One shared refresh for all parallel 401s.
  Future<_RefreshOutcome> _refreshTokens() {
    final token = refreshToken;
    if (token == null || token.isEmpty) {
      return Future.value(const _RefreshOutcome(_RefreshKind.rejected, null));
    }
    return _refreshInFlight ??=
        _doRefresh(token).whenComplete(() => _refreshInFlight = null);
  }

  /// POST accounts/refresh-token/ with {"refresh": ...}. Both tokens in the
  /// response are new: BOTH are stored, the old refresh token is dead.
  Future<_RefreshOutcome> _doRefresh(String token) async {
    try {
      final res = await _dio.post<dynamic>(
        ApiConfig.tokenRefresh,
        data: {'refresh': token},
        options: Options(contentType: Headers.jsonContentType),
      );
      final code = res.statusCode ?? 0;
      final root = Json.map(res.data);
      if (code >= 200 && code < 300) {
        final inner = Json.map(root['data']);
        final access = Json.str(inner['access']) ?? Json.str(root['access']);
        final newRefresh =
            Json.str(inner['refresh']) ?? Json.str(root['refresh']);
        if (access != null) {
          accessToken = access;
          if (newRefresh != null) refreshToken = newRefresh;
          await onTokensRefreshed?.call(access, newRefresh);
          return const _RefreshOutcome(_RefreshKind.ok, null);
        }
        return const _RefreshOutcome(_RefreshKind.unreachable, null);
      }
      if (code == 400 || code == 401 || code == 403) {
        // Invalid, expired or already-rotated refresh token, or inactive user.
        return _RefreshOutcome(
            _RefreshKind.rejected, Json.str(root['message']));
      }
      return const _RefreshOutcome(_RefreshKind.unreachable, null); // 5xx etc.
    } catch (_) {
      return const _RefreshOutcome(
          _RefreshKind.unreachable, null); // offline / timeout
    }
  }

  /// True when [raw] (an envelope's data) carries a suspended / closed company.
  static bool isOrganizationBlocked(dynamic raw) {
    if (raw is! Map) return false;
    final st = raw['organization_status'];
    if (st is! Map) return false;
    final s = (Json.str(st['status']) ?? '').toUpperCase();
    return s.isNotEmpty && s != 'ACTIVE';
  }

  void _expire(String message) {
    if (_expiredNotified) return;
    _expiredNotified = true;
    onSessionExpired?.call(message);
  }
}

enum _RefreshKind { ok, rejected, unreachable }

class _RefreshOutcome {
  const _RefreshOutcome(this.kind, this.message);
  final _RefreshKind kind;
  final String? message;
}
