import 'dart:io' show File;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../common/common_widgets.dart';
import '../common/navigation.dart';
import '../common/theme_manager.dart';
import '../config/api_config.dart';
import '../config/api_service.dart';
import '../models/attendance_model.dart';
import '../services/attendance_service.dart';

/// Shows the "Manual (map + photo)" option on the punch sheet.
/// Set to false to allow only live GPS + selfie punches.
const bool _allowManualPunch = true;

/// true  = the employee must enter [_manualPunchPasskey] before manual punch
///         unlocks (asked every time the punch sheet is opened).
/// false = manual punch is available without a passkey.
const bool _manualPunchRequiresPasskey = true;

/// The passkey. Set it here, in code.
/// NOTE: anything stored in the app can be extracted by someone who inspects
/// the app, so treat this as a convenience gate. Real enforcement (which users
/// may punch manually) must be done by the backend.
const String _manualPunchPasskey = 'CHANGE-ME';

/// Correction requests (check in / check out time).
/// true  = any date can be picked (testing / "cheat" mode, the old behaviour).
/// false = the date is locked to the attendance record being corrected
///         (the work day, plus the next day for overnight shifts), exactly
///         like the main app.
const bool _allowCustomCorrectionDate = true;

/// DIRECT CORRECTION ("cheat" API, testing only)
/// -----------------------------------------------------------------------------
/// Everything about the `attendance/my-attendance/correct/` API lives in this
/// file and nowhere else: its path, its request, its screen and its passkey.
/// The backend can remove this API at any time. When it does, delete this
/// block, `_PasskeySheet.expected` usage, the "Apply directly" switch and
/// `_DirectFields` below, or simply set [_allowDirectCorrection] to false.
///
/// The API applies the corrected check in / check out immediately, with no
/// admin approval, and marks the punches as MANUAL.
///
/// A second API of the same kind, `my-attendance/missed-day/`, fills a day that
/// has no punches at all. It lives here too. Because of it, "Fix a punch" is
/// always locked to the chosen record's own day; any other date goes through
/// "Missed day".

/// Shows the "Apply directly" switch in the correction form.
const bool _allowDirectCorrection = true;

/// true  = the passkey below is asked before "Apply directly" unlocks
///         (once each time the correction form is opened).
/// false = no passkey.
const bool _directCorrectionRequiresPasskey = true;

/// Passkey for the direct correction. Set it here, in code. Same note as the
/// manual punch passkey: it is only a convenience gate.
const String _directCorrectionPasskey = 'CHANGE-ME';

/// Path of the API, relative to the normal base URL (`ApiConfig.baseUrl`).
/// Kept here on purpose, not in `api_config.dart`.
const String _directCorrectionEndpoint = 'attendance/my-attendance/correct/';

/// Path of the missed-day API (a day with no check in and no check out).
const String _directMissedDayEndpoint = 'attendance/my-attendance/missed-day/';

/// POST [_directMissedDayEndpoint]. Both times and a reason are required; the
/// backend rejects a day that already has a punch or a pending correction.
Future<ApiResult<dynamic>> _directMissedDay({
  required DateTime workDate,
  required DateTime checkIn,
  required DateTime checkOut,
  required String reason,
}) {
  return ApiService.instance.post(_directMissedDayEndpoint, body: {
    'work_date': Fmt.ymd(workDate),
    'check_in': Fmt.isoWithOffset(checkIn),
    'check_out': Fmt.isoWithOffset(checkOut),
    'reason': reason,
  });
}

/// POST [_directCorrectionEndpoint]. At least one of [checkIn] / [checkOut].
/// Goes through the shared client, so the bearer token, organization id and
/// silent token refresh work as everywhere else. Never throws.
Future<ApiResult<dynamic>> _directCorrect({
  required int attendanceId,
  DateTime? checkIn,
  DateTime? checkOut,
  required String reason,
}) {
  return ApiService.instance.post(_directCorrectionEndpoint, body: {
    'attendance_id': attendanceId,
    if (checkIn != null) 'check_in': Fmt.isoWithOffset(checkIn),
    if (checkOut != null) 'check_out': Fmt.isoWithOffset(checkOut),
    'reason': reason,
  });
}

/// GPS accuracy (metres) suggested in manual mode when the device GPS has no
/// accuracy reading yet. When a reading exists, that value is suggested.
const double _defaultManualAccuracyMeters = 10.0;

/// BROWSER TESTING SUPPORT (this file only)
/// -----------------------------------------------------------------------------
/// On the web a picked photo's path is a blob URL: `Image.file` cannot show it
/// and the normal upload (which reads a file by path) cannot send it. These two
/// helpers handle the browser case so the manual variant can be tried in Chrome.
/// On Android, iOS and desktop everything uses the normal code paths.

/// Shows a picked photo on every platform.
class _PickedImage extends StatelessWidget {
  const _PickedImage(this.path, {this.width, this.height, this.fit = BoxFit.cover});
  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    Widget broken() => Container(
      width: width,
      height: height,
      color: context.pal.glassFill,
      child: Icon(Icons.broken_image_rounded, color: context.pal.textMuted),
    );
    return kIsWeb
        ? Image.network(path, width: width, height: height, fit: fit, errorBuilder: (_, __, ___) => broken())
        : Image.file(File(path), width: width, height: height, fit: fit, errorBuilder: (_, __, ___) => broken());
  }
}

/// Browser-only multipart upload of [photoPath] under the `selfie` field.
/// Mirrors what ApiService does (bearer token, organization_id) without
/// touching the shared code. No token refresh: for testing only.
Future<ApiResult<dynamic>> _webUpload(String endpoint, Map<String, String> fields, String photoPath) async {
  try {
    final api = ApiService.instance;
    final bytes = await XFile(photoPath).readAsBytes();
    final form = FormData.fromMap({
      ...fields,
      if (api.organizationId != null) 'organization_id': api.organizationId.toString(),
    });
    form.files.add(MapEntry('selfie', MultipartFile.fromBytes(bytes, filename: 'selfie.jpg')));
    final dio = Dio(BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      validateStatus: (_) => true,
      headers: {if (api.accessToken != null) 'Authorization': 'Bearer ${api.accessToken}'},
    ));
    final res = await dio.post<dynamic>(endpoint, data: form);
    final m = Json.map(res.data);
    final code = res.statusCode ?? 0;
    final ok = code >= 200 && code < 300 && m['status'] != false;
    return ApiResult<dynamic>(
      ok: ok,
      statusCode: code,
      message: Json.str(m['message']) ?? (ok ? 'Done.' : 'The request failed.'),
      rawData: m['data'],
      errors: Json.map(m['errors']),
    );
  } catch (_) {
    return ApiResult<dynamic>.failure(
      'Could not upload from the browser. Check that the server allows this address (CORS).',
    );
  }
}

/// Opens the front camera and returns the captured image path.
Future<String?> captureSelfie() async {
  try {
    final x = await ImagePicker().pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      maxWidth: 1280,
      imageQuality: 85,
    );
    return x?.path;
  } catch (_) {
    return null;
  }
}

/// Picks an existing photo (gallery) or takes one with the rear/any camera.
Future<String?> pickPhoto(ImageSource source) async {
  try {
    final x = await ImagePicker().pickImage(source: source, maxWidth: 1280, imageQuality: 85);
    return x?.path;
  } catch (_) {
    return null;
  }
}

class _LocationException implements Exception {
  const _LocationException(this.message, {this.openSettings = false});
  final String message;
  final bool openSettings;
}

String _formatCorrectionValue(String field, String? value) {
  if (value == null) return '—';
  if (field.toUpperCase() == 'STATUS') return Fmt.humanize(value);
  final d = DateTime.tryParse(value);
  return d == null ? value : Fmt.dateTime(d.toLocal());
}

// =============================================================================
// Tab page
// =============================================================================

class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key});

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  int _tab = 0;
  int _epoch = 0;

  Future<void> _newCorrection() async {
    final msg = await showCorrectionSheet(context);
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      isTab: true,
      title: 'Attendance',
      subtitle: 'Punch, history and corrections',
      floatingActionButton: _tab == 2
          ? GradientFab(label: 'New request', icon: Icons.add_rounded, onPressed: _newCorrection)
          : null,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SegmentTabs(
              labels: const ['Punch', 'History', 'Corrections'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: KeyedSubtree(
                key: ValueKey('$_tab$_epoch'),
                child: switch (_tab) {
                  0 => const _PunchTab(),
                  1 => const _HistoryTab(),
                  _ => const _CorrectionsTab(),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Punch tab
// =============================================================================

class _PunchTab extends StatefulWidget {
  const _PunchTab();

  @override
  State<_PunchTab> createState() => _PunchTabState();
}

class _PunchTabState extends State<_PunchTab> {
  int _epoch = 0;

  Future<ApiResult<List<AttendanceRecord>>> _load() =>
      AttendanceService.instance.myAttendance(workDate: Fmt.ymd(DateTime.now()));

  Future<void> _punch(String label) async {
    final msg = await showAppSheet<String>(
      context,
      title: label,
      subtitle: 'Verified with your location and a photo',
      builder: (_) => const _PunchSheet(),
    );
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  Future<void> _faceTest() async {
    await showAppSheet<void>(
      context,
      title: 'Face check',
      subtitle: 'Pre-check only. Nothing is recorded.',
      builder: (_) => const _FaceTestSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ApiLoader<List<AttendanceRecord>>(
      reloadKey: _epoch,
      loader: _load,
      builder: (context, list, refresh) {
        final p = context.pal;
        final rec = list.firstOrNull;
        final open = rec != null && rec.checkIn != null && rec.checkOut == null;
        final label = rec == null ? 'Check in' : (open ? 'Check out' : 'Punch');
        final now = DateTime.now();
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            FadeSlideIn(
              child: GlassCard(
                radius: AppRadius.xl,
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                child: Column(
                  children: [
                    Text('${Fmt.weekdayShort(now)}, ${Fmt.date(now)}', style: context.tt.bodyMedium),
                    const SizedBox(height: 4),
                    Text(Fmt.time(now), style: context.tt.displaySmall),
                    const SizedBox(height: 22),
                    Pressable(
                      onTap: () => _punch(label),
                      scale: 0.94,
                      child: Container(
                        width: 164,
                        height: 164,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: p.brand,
                          boxShadow: [
                            BoxShadow(color: p.primary.withValues(alpha: 0.45), blurRadius: 36, spreadRadius: 2, offset: const Offset(0, 14)),
                          ],
                        ),
                        foregroundDecoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.white.withValues(alpha: 0.25), Colors.white.withValues(alpha: 0)],
                            stops: const [0, 0.5],
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.fingerprint_rounded, size: 58, color: p.onPrimary),
                            const SizedBox(height: 4),
                            Text(label, style: context.tt.titleMedium!.copyWith(color: p.onPrimary)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        if (rec != null) StatusChip(status: rec.status) else const StatusChip(status: 'PENDING', label: 'Not punched today'),
                        if (rec != null && rec.shiftName.isNotEmpty)
                          StatusChip(status: 'SHIFT', label: rec.shiftName, kind: StatusKind.info),
                      ],
                    ),
                    if (rec != null) ...[
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(child: _kv(context, 'Check in', Fmt.time(rec.checkIn))),
                          Expanded(child: _kv(context, 'Check out', Fmt.time(rec.checkOut))),
                          Expanded(child: _kv(context, 'Worked', Fmt.minutes(rec.netWorkMinutes))),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (rec != null && rec.punches.isNotEmpty) ...[
              const SectionHeader(title: "Today's punches"),
              for (final pu in rec.punches) PunchTile(punch: pu),
            ],
            const SectionHeader(title: 'Face check'),
            GlassCard(
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: p.accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
                    child: Icon(Icons.face_rounded, color: p.accent),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text('Test your face match before punching to avoid a failed attempt.', style: context.tt.bodyMedium),
                  ),
                  const SizedBox(width: 10),
                  SoftButton(label: 'Test', expanded: false, height: 42, onPressed: _faceTest),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _kv(BuildContext context, String k, String v) => Column(
    children: [
      Text(v, style: context.tt.titleMedium),
      const SizedBox(height: 2),
      Text(k, style: context.tt.bodySmall),
    ],
  );
}

/// One punch with its verification results.
class PunchTile extends StatelessWidget {
  const PunchTile({super.key, required this.punch});
  final AttendancePunch punch;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = punch.isCheckIn ? p.success : p.orange;
    Widget badge(String text, bool ok) => Container(
      margin: const EdgeInsets.only(right: 6, top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: (ok ? p.success : p.danger).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: 12, color: ok ? p.success : p.danger),
          const SizedBox(width: 3),
          Text(text, style: context.tt.labelSmall!.copyWith(color: ok ? p.success : p.danger, letterSpacing: 0)),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: c.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
              child: Icon(punch.isCheckIn ? Icons.login_rounded : Icons.logout_rounded, color: c, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(punch.isCheckIn ? 'Checked in' : 'Checked out', style: context.tt.titleSmall),
                  Text(Fmt.dateTime(punch.punchedAt), style: context.tt.bodySmall),
                  Wrap(
                    children: [
                      badge('Location', punch.locationVerified),
                      badge('Face', punch.faceVerified),
                      if (punch.isManual) badge('Manual', true),
                    ],
                  ),
                ],
              ),
            ),
            if (punch.selfieUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  punch.selfieUrl!,
                  width: 52,
                  height: 52,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(width: 52, height: 52),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Punch sheet (location + selfie + submit)
// =============================================================================

class _PunchSheet extends StatefulWidget {
  const _PunchSheet();

  @override
  State<_PunchSheet> createState() => _PunchSheetState();
}

class _PunchSheetState extends State<_PunchSheet> {
  final _service = AttendanceService.instance;

  Position? _pos;
  bool _locating = true;
  String? _locError;
  bool _locOpenSettings = false;

  /// false = live (GPS + selfie). true = manual (map pin + uploaded photo).
  bool _manual = false;
  bool _manualUnlocked = !_manualPunchRequiresPasskey;

  // Manual inputs (typed, or filled from the map).
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  final _accCtrl = TextEditingController(text: _defaultManualAccuracyMeters.toStringAsFixed(1));
  bool _accTouched = false; // the user edited the accuracy, so stop auto-suggesting

  String? _selfie;
  bool _busy = false;
  bool _faceBusy = false;
  ApiResult<dynamic>? _result;
  ApiResult<dynamic>? _faceResult;

  @override
  void initState() {
    super.initState();
    _locate();
  }

  @override
  void dispose() {
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _accCtrl.dispose();
    super.dispose();
  }

  // ----- manual input helpers

  LatLng? get _manualPoint {
    final lat = double.tryParse(_latCtrl.text.trim());
    final lng = double.tryParse(_lngCtrl.text.trim());
    if (lat == null || lng == null || lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
    return LatLng(lat, lng);
  }

  /// null when the field is empty (nothing is sent) or invalid.
  double? get _manualAccuracy {
    final v = double.tryParse(_accCtrl.text.trim());
    return (v == null || v < 0) ? null : v;
  }

  /// Message for the first invalid manual input, or null when fine.
  String? get _manualError {
    final lat = _latCtrl.text.trim();
    final lng = _lngCtrl.text.trim();
    if (lat.isNotEmpty || lng.isNotEmpty) {
      final la = double.tryParse(lat);
      final lo = double.tryParse(lng);
      if (la == null || lo == null) return 'Enter both latitude and longitude as numbers.';
      if (la < -90 || la > 90) return 'Latitude must be between -90 and 90.';
      if (lo < -180 || lo > 180) return 'Longitude must be between -180 and 180.';
    }
    final acc = _accCtrl.text.trim();
    if (acc.isNotEmpty && _manualAccuracy == null) return 'GPS accuracy must be a number of metres (0 or more).';
    return null;
  }

  bool get _manualValid => _manualPoint != null && _manualError == null;

  /// Device GPS accuracy if known, otherwise the default.
  String get _suggestedAccuracy => (_pos?.accuracy ?? _defaultManualAccuracyMeters).toStringAsFixed(1);

  void _suggestAccuracy() {
    if (!_accTouched) _accCtrl.text = _suggestedAccuracy;
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _locError = null;
      _locOpenSettings = false;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const _LocationException('Location services are turned off. Please enable them and try again.');
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied) {
        throw const _LocationException('Location permission was denied.');
      }
      if (perm == LocationPermission.deniedForever) {
        throw const _LocationException('Location permission is blocked. Enable it in app settings.', openSettings: true);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 25)),
      );
      if (!mounted) return;
      setState(() {
        _pos = pos;
        _locating = false;
        _suggestAccuracy();
      });
    } on _LocationException catch (e) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locError = e.message;
        _locOpenSettings = e.openSettings;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locError = 'Could not get your location. Please try again.';
      });
    }
  }

  Future<void> _takeSelfie() async {
    final path = await captureSelfie();
    if (!mounted) return;
    if (path == null) {
      showAppSnack(context, 'Could not open the camera. Check camera permission and try again.', error: true);
      return;
    }
    setState(() {
      _selfie = path;
      _faceResult = null;
      _result = null;
    });
  }

  Future<void> _chooseOnMap() async {
    final point = await pickLocationOnMap(
      context,
      initial: _manualPoint ?? (_pos == null ? null : LatLng(_pos!.latitude, _pos!.longitude)),
    );
    if (point == null || !mounted) return;
    setState(() {
      _latCtrl.text = point.latitude.toStringAsFixed(6);
      _lngCtrl.text = point.longitude.toStringAsFixed(6);
      _result = null;
    });
  }

  Future<void> _uploadPhoto(ImageSource source) async {
    final path = await pickPhoto(source);
    if (!mounted) return;
    if (path == null) return;
    setState(() {
      _selfie = path;
      _faceResult = null;
      _result = null;
    });
  }

  Future<void> _requestManual() async {
    if (_manual) return;
    if (!_manualUnlocked) {
      final ok = await showAppSheet<bool>(
        context,
        title: 'Passkey required',
        subtitle: 'Manual punch needs a passkey',
        builder: (_) => const _PasskeySheet(),
      );
      if (ok != true || !mounted) return;
      _manualUnlocked = true;
    }
    _setManual(true);
  }

  void _setManual(bool manual) {
    if (manual == _manual) return;
    setState(() {
      _manual = manual;
      _selfie = null; // a photo from one mode is not reused in the other
      _faceResult = null;
      _result = null;
      if (manual) _suggestAccuracy();
    });
    if (!manual && _pos == null && !_locating) _locate();
  }

  Future<void> _faceCheck() async {
    final path = _selfie;
    if (path == null) return;
    setState(() {
      _faceBusy = true;
      _faceResult = null;
    });
    final ApiResult<dynamic> r = kIsWeb
        ? await _webUpload(ApiConfig.faceRecognition, const {}, path)
        : await _service.faceTest(path);
    if (!mounted) return;
    setState(() {
      _faceBusy = false;
      _faceResult = r;
    });
  }

  Future<void> _submit() async {
    final pos = _pos;
    final picked = _manualPoint;
    final selfie = _selfie;
    if (selfie == null || (_manual ? !_manualValid : pos == null)) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    final ApiResult<dynamic> r;
    if (kIsWeb) {
      final lat = _manual ? picked!.latitude : pos!.latitude;
      final lng = _manual ? picked!.longitude : pos!.longitude;
      final acc = _manual ? _manualAccuracy : pos!.accuracy;
      r = await _webUpload(
        ApiConfig.punch,
        {
          'latitude': lat.toStringAsFixed(7),
          'longitude': lng.toStringAsFixed(7),
          if (acc != null) 'gps_accuracy_meters': acc.toStringAsFixed(1),
        },
        selfie,
      );
    } else if (_manual) {
      r = await _service.punch(
        latitude: picked!.latitude,
        longitude: picked.longitude,
        accuracy: _manualAccuracy,
        selfiePath: selfie,
      );
    } else {
      r = await _service.punch(
        latitude: pos!.latitude,
        longitude: pos.longitude,
        accuracy: pos.accuracy,
        selfiePath: selfie,
      );
    }
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(r.message);
      return;
    }
    // The selfie stays in memory so the user can retake and retry.
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final ready = _selfie != null && (_manual ? _manualValid : _pos != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_allowManualPunch) ...[
          SegmentTabs(
            labels: [
              'Live (GPS + selfie)',
              _manualUnlocked ? 'Manual (map + photo)' : 'Manual (passkey)',
            ],
            index: _manual ? 1 : 0,
            onChanged: (i) => i == 1 ? _requestManual() : _setManual(false),
          ),
          const SizedBox(height: 12),
        ],
        _manual ? _manualLocationTile(context) : _locationTile(context),
        const SizedBox(height: 12),
        _manual ? _photoUploadTile(context) : _selfieTile(context),
        if (_selfie != null) ...[
          const SizedBox(height: 12),
          SoftButton(
            label: _faceBusy ? 'Checking…' : 'Check face match (optional)',
            icon: Icons.face_rounded,
            onPressed: _faceBusy || _busy ? null : _faceCheck,
          ),
        ],
        if (_faceResult != null) ...[
          const SizedBox(height: 12),
          ApiBanner.result(_faceResult!),
        ],
        if (_result != null) ...[
          const SizedBox(height: 12),
          ApiBanner.result(_result!),
        ],
        const SizedBox(height: 18),
        GradientButton(
          label: 'Confirm',
          icon: Icons.check_rounded,
          loading: _busy,
          onPressed: ready && !_faceBusy ? _submit : null,
        ),
        if (!ready)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _manual ? 'Enter the coordinates (or pick them on the map) and add a photo to continue.' : 'Wait for your location and take a selfie to continue.',
              textAlign: TextAlign.center,
              style: context.tt.bodySmall!.copyWith(color: p.textMuted),
            ),
          ),
      ],
    );
  }

  Widget _locationTile(BuildContext context) {
    final p = context.pal;
    final pos = _pos;
    final Widget leading;
    final String title;
    String? sub;
    Widget? action;
    if (_locating) {
      leading = const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4));
      title = 'Getting your location…';
    } else if (pos != null) {
      leading = Icon(Icons.my_location_rounded, color: p.success);
      title = 'Location captured';
      sub = '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}  ·  ±${pos.accuracy.toStringAsFixed(0)} m';
      action = AppIconButton(icon: Icons.refresh_rounded, size: 38, onTap: _locate);
    } else {
      leading = Icon(Icons.location_off_rounded, color: p.danger);
      title = _locError ?? 'Location unavailable';
      action = SoftButton(
        label: _locOpenSettings ? 'Settings' : 'Retry',
        expanded: false,
        height: 38,
        onPressed: _locOpenSettings ? Geolocator.openAppSettings : _locate,
      );
    }
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          SizedBox(width: 28, child: Center(child: leading)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.tt.titleSmall),
                if (sub != null) Text(sub, style: context.tt.bodySmall),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(width: 8), action],
        ],
      ),
    );
  }

  Widget _manualLocationTile(BuildContext context) {
    final p = context.pal;
    final valid = _manualPoint != null;
    final error = _manualError;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(valid ? Icons.place_rounded : Icons.edit_location_alt_rounded, color: valid ? p.success : p.textMuted),
              const SizedBox(width: 10),
              Expanded(child: Text(valid ? 'Location set' : 'Enter the location', style: context.tt.titleSmall)),
              SoftButton(
                label: 'Map',
                icon: Icons.map_rounded,
                expanded: false,
                height: 38,
                onPressed: _busy ? null : _chooseOnMap,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: _latCtrl,
                  label: 'Latitude',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppTextField(
                  controller: _lngCtrl,
                  label: 'Longitude',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _accCtrl,
            label: 'GPS accuracy (metres)',
            icon: Icons.gps_fixed_rounded,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() => _accTouched = true),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _pos == null
                  ? 'Suggested ${_defaultManualAccuracyMeters.toStringAsFixed(1)} m. Edit it, or clear it to send none.'
                  : 'Suggested from your device GPS (±${_pos!.accuracy.toStringAsFixed(1)} m). Edit it, or clear it to send none.',
              style: context.tt.bodySmall,
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(error, style: context.tt.bodySmall!.copyWith(color: p.danger)),
            ),
        ],
      ),
    );
  }

  Widget _photoUploadTile(BuildContext context) {
    final p = context.pal;
    final path = _selfie;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 84,
              height: 84,
              color: p.primary.withValues(alpha: 0.12),
              child: path == null
                  ? Icon(Icons.add_photo_alternate_rounded, color: p.primary, size: 30)
                  : _PickedImage(path, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(path == null ? 'Photo required' : 'Photo ready', style: context.tt.titleSmall),
                const SizedBox(height: 2),
                Text(path == null ? 'Upload a clear photo of yourself.' : 'Want a different one? Replace it.', style: context.tt.bodySmall),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SoftButton(
                      label: 'Gallery',
                      icon: Icons.photo_library_rounded,
                      expanded: false,
                      height: 38,
                      onPressed: _busy ? null : () => _uploadPhoto(ImageSource.gallery),
                    ),
                    SoftButton(
                      label: 'Camera',
                      icon: Icons.camera_alt_rounded,
                      expanded: false,
                      height: 38,
                      onPressed: _busy ? null : () => _uploadPhoto(ImageSource.camera),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _selfieTile(BuildContext context) {
    final p = context.pal;
    final path = _selfie;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 84,
              height: 84,
              color: p.primary.withValues(alpha: 0.12),
              child: path == null
                  ? Icon(Icons.camera_alt_rounded, color: p.primary, size: 30)
                  : _PickedImage(path, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(path == null ? 'Selfie required' : 'Selfie ready', style: context.tt.titleSmall),
                const SizedBox(height: 2),
                Text(
                  path == null ? 'Use the front camera, face the light.' : 'Not happy with it? Retake.',
                  style: context.tt.bodySmall,
                ),
                const SizedBox(height: 10),
                SoftButton(
                  label: path == null ? 'Take selfie' : 'Retake',
                  icon: Icons.camera_alt_rounded,
                  expanded: false,
                  height: 38,
                  onPressed: _busy ? null : _takeSelfie,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FaceTestSheet extends StatefulWidget {
  const _FaceTestSheet();

  @override
  State<_FaceTestSheet> createState() => _FaceTestSheetState();
}

class _FaceTestSheetState extends State<_FaceTestSheet> {
  bool _busy = false;
  String? _path;
  ApiResult<dynamic>? _result;

  Future<void> _run() async {
    final path = await captureSelfie();
    if (!mounted) return;
    if (path == null) {
      showAppSnack(context, 'Could not open the camera. Check camera permission and try again.', error: true);
      return;
    }
    setState(() {
      _path = path;
      _busy = true;
      _result = null;
    });
    final ApiResult<dynamic> r = kIsWeb
        ? await _webUpload(ApiConfig.faceRecognition, const {}, path)
        : await AttendanceService.instance.faceTest(path);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final data = r?.data;
    final similarity = data is FaceResult ? data.similarity : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_path != null)
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: _PickedImage(_path!, width: 140, height: 140),
            ),
          ),
        if (_path != null) const SizedBox(height: 14),
        if (r != null) ...[
          ApiBanner.result(r),
          if (r.ok && similarity != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Similarity ${similarity!.toStringAsFixed(3)}',
                textAlign: TextAlign.center,
                style: context.tt.bodySmall,
              ),
            ),
          const SizedBox(height: 14),
        ],
        GradientButton(
          label: _path == null ? 'Take selfie' : 'Try again',
          icon: Icons.camera_alt_rounded,
          loading: _busy,
          onPressed: _run,
        ),
      ],
    );
  }
}

// =============================================================================
// History tab + detail
// =============================================================================

class _HistoryTab extends StatefulWidget {
  const _HistoryTab();

  @override
  State<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<_HistoryTab> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  bool get _isCurrentMonth {
    final n = DateTime.now();
    return _month.year == n.year && _month.month == n.month;
  }

  void _shift(int delta) => setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              AppIconButton(icon: Icons.chevron_left_rounded, size: 40, onTap: () => _shift(-1)),
              Expanded(
                child: Text(Fmt.monthYear(_month), textAlign: TextAlign.center, style: context.tt.titleMedium),
              ),
              Opacity(
                opacity: _isCurrentMonth ? 0.35 : 1,
                child: AppIconButton(icon: Icons.chevron_right_rounded, size: 40, onTap: _isCurrentMonth ? null : () => _shift(1)),
              ),
            ],
          ),
        ),
        Expanded(
          child: ApiLoader<List<AttendanceRecord>>(
            reloadKey: _month,
            loader: () => AttendanceService.instance.myAttendance(
              fromDate: Fmt.ymd(_month),
              toDate: Fmt.ymd(DateTime(_month.year, _month.month + 1, 0)),
            ),
            builder: (context, list, refresh) {
              if (list.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: 360,
                      child: EmptyState(
                        icon: Icons.event_busy_rounded,
                        title: 'No attendance records',
                        message: 'Nothing recorded for ${Fmt.monthYear(_month)}.',
                      ),
                    ),
                  ],
                );
              }
              final sorted = [...list]..sort((a, b) => (b.workDate ?? DateTime(2000)).compareTo(a.workDate ?? DateTime(2000)));
              final counts = <String, int>{};
              for (final r in sorted) {
                counts.update(r.status.toUpperCase(), (v) => v + 1, ifAbsent: () => 1);
              }
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  _MonthSummary(
                    present: counts['PRESENT'] ?? 0,
                    half: counts['HALF_DAY'] ?? 0,
                    absent: counts['ABSENT'] ?? 0,
                    total: sorted.length,
                  ),
                  if (counts.keys.any((k) => k != 'PRESENT' && k != 'HALF_DAY' && k != 'ABSENT')) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final e in counts.entries)
                          if (e.key != 'PRESENT' && e.key != 'HALF_DAY' && e.key != 'ABSENT')
                            StatusChip(status: e.key, label: '${e.value} ${StatusChip.resolve(e.key).$1}'),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  for (final r in sorted)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassCard(
                        onTap: () => pushPage(context, AttendanceDetailPage(attendanceId: r.id)),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 52,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(14)),
                              child: Column(
                                children: [
                                  Text('${r.workDate?.day ?? ''}', style: context.tt.titleMedium),
                                  Text(r.workDate == null ? '' : Fmt.weekdayShort(r.workDate!), style: context.tt.labelSmall),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${Fmt.time(r.checkIn)}  →  ${Fmt.time(r.checkOut)}',
                                          style: context.tt.titleSmall,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      StatusChip(status: r.status, dense: true),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      if (r.shiftName.isNotEmpty) r.shiftName,
                                      'Worked ${Fmt.minutes(r.netWorkMinutes)}',
                                    ].join('  ·  '),
                                    style: context.tt.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, color: p.textMuted),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class AttendanceDetailPage extends StatefulWidget {
  const AttendanceDetailPage({super.key, required this.attendanceId});
  final int attendanceId;

  @override
  State<AttendanceDetailPage> createState() => _AttendanceDetailPageState();
}

class _AttendanceDetailPageState extends State<AttendanceDetailPage> {
  int _epoch = 0;

  Future<void> _correct(AttendanceRecord rec) async {
    final msg = await showCorrectionSheet(context, record: rec);
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Attendance details',
      child: ApiLoader<AttendanceRecord>(
        reloadKey: _epoch,
        loader: () => AttendanceService.instance.detail(widget.attendanceId),
        builder: (context, rec, refresh) {
          final p = context.pal;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              GlassCard(
                radius: AppRadius.xl,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            rec.workDate == null ? rec.workDateText : '${Fmt.weekdayShort(rec.workDate!)}, ${Fmt.date(rec.workDate)}',
                            style: context.tt.titleLarge,
                          ),
                        ),
                        StatusChip(status: rec.status),
                      ],
                    ),
                    if (rec.shiftName.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${rec.shiftName}  ·  ${Fmt.time(rec.scheduledStart)} – ${Fmt.time(rec.scheduledEnd)}',
                        style: context.tt.bodySmall,
                      ),
                    ],
                    const SizedBox(height: 8),
                    InfoRow(label: 'Check in', value: Fmt.time(rec.checkIn), icon: Icons.login_rounded),
                    InfoRow(label: 'Check out', value: Fmt.time(rec.checkOut), icon: Icons.logout_rounded),
                    InfoRow(label: 'Net work', value: Fmt.minutes(rec.netWorkMinutes), icon: Icons.timer_rounded),
                    if (rec.overtimeMinutes > 0)
                      InfoRow(label: 'Overtime', value: Fmt.minutes(rec.overtimeMinutes), icon: Icons.more_time_rounded),
                    if (rec.lateMinutes > 0)
                      InfoRow(label: 'Late by', value: Fmt.minutes(rec.lateMinutes), icon: Icons.schedule_rounded, valueColor: p.warning),
                    if (rec.earlyDepartureMinutes > 0)
                      InfoRow(label: 'Left early by', value: Fmt.minutes(rec.earlyDepartureMinutes), icon: Icons.exit_to_app_rounded, valueColor: p.warning),
                  ],
                ),
              ),
              if (rec.punches.isNotEmpty) ...[
                const SectionHeader(title: 'Punches'),
                for (final pu in rec.punches) PunchTile(punch: pu),
              ],
              const SizedBox(height: 16),
              SoftButton(label: 'Request correction', icon: Icons.edit_calendar_rounded, onPressed: () => _correct(rec)),
            ],
          );
        },
      ),
    );
  }
}

// =============================================================================
// Corrections tab + form
// =============================================================================

class _CorrectionsTab extends StatefulWidget {
  const _CorrectionsTab();

  @override
  State<_CorrectionsTab> createState() => _CorrectionsTabState();
}

class _CorrectionsTabState extends State<_CorrectionsTab> {
  String _status = 'ALL';
  int _epoch = 0;
  int? _withdrawingId;

  /// Withdraws one of your own PENDING requests (a missed-day pair goes together).
  Future<void> _withdraw(AttendanceCorrection c) async {
    if (_withdrawingId != null) return;
    setState(() => _withdrawingId = c.id);
    final r = await AttendanceService.instance.cancelCorrection(c.id);
    if (!mounted) return;
    setState(() => _withdrawingId = null);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      setState(() => _epoch++);
      DataRefresh.instance.bump();
    }
  }

  static const _filters = [
    PickerOption(value: 'ALL', label: 'All'),
    PickerOption(value: 'PENDING', label: 'Pending'),
    PickerOption(value: 'APPLIED', label: 'Applied'),
    PickerOption(value: 'APPROVED', label: 'Approved'),
    PickerOption(value: 'REJECTED', label: 'Rejected'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FilterChipsRow<String>(options: _filters, selected: _status, onSelected: (v) => setState(() => _status = v)),
        const SizedBox(height: 10),
        Expanded(
          child: ApiLoader<List<AttendanceCorrection>>(
            reloadKey: '$_status|$_epoch',
            loader: () => AttendanceService.instance.corrections(status: _status == 'ALL' ? null : _status),
            builder: (context, list, refresh) {
              if (list.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(
                      height: 360,
                      child: EmptyState(
                        icon: Icons.edit_calendar_rounded,
                        title: 'No correction requests',
                        message: 'Missed a punch? Tap "New request" to ask for a fix.',
                      ),
                    ),
                  ],
                );
              }
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                children: [
                  for (final c in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _CorrectionCard(
                        correction: c,
                        withdrawing: _withdrawingId == c.id,
                        onWithdraw: _withdrawingId == null ? () => _withdraw(c) : null,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CorrectionCard extends StatelessWidget {
  const _CorrectionCard({required this.correction, this.onWithdraw, this.withdrawing = false});
  final AttendanceCorrection correction;
  final VoidCallback? onWithdraw;
  final bool withdrawing;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = correction;
    final pending = c.status.toUpperCase() == 'PENDING';
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${Fmt.humanize(c.fieldName)} · ${c.workDate == null ? c.workDateText : Fmt.date(c.workDate)}',
                  style: context.tt.titleSmall,
                ),
              ),
              StatusChip(status: c.status, label: pending ? 'Pending approval' : null, dense: true),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _valueBox(context, 'Current', _formatCorrectionValue(c.fieldName, c.oldValue), p.textMuted)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.arrow_forward_rounded, size: 18, color: p.textMuted),
              ),
              Expanded(child: _valueBox(context, 'Requested', _formatCorrectionValue(c.fieldName, c.newValue), p.primary)),
            ],
          ),
          if (c.reason.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(c.reason, style: context.tt.bodyMedium),
          ],
          if (c.reviewNote != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: p.glassFill, borderRadius: BorderRadius.circular(12)),
              child: Text('Review note: ${c.reviewNote}', style: context.tt.bodySmall),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text('Requested ${Fmt.dateTime(c.createdAt)}', style: context.tt.bodySmall)),
              if (pending)
                TextButton.icon(
                  onPressed: onWithdraw,
                  style: TextButton.styleFrom(foregroundColor: p.danger),
                  icon: withdrawing
                      ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: p.danger))
                      : const Icon(Icons.undo_rounded, size: 18),
                  label: const Text('Withdraw'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _valueBox(BuildContext context, String label, String value, Color color) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.tt.labelSmall),
        const SizedBox(height: 2),
        Text(value, style: context.tt.titleSmall!.copyWith(fontSize: 12.5)),
      ],
    ),
  );
}

/// Opens the correction form. Returns the backend success message, or null.
Future<String?> showCorrectionSheet(BuildContext context, {AttendanceRecord? record}) {
  return showAppSheet<String>(
    context,
    title: 'Request correction',
    subtitle: 'An admin reviews it before your attendance changes',
    builder: (_) => _CorrectionForm(record: record),
  );
}

class _CorrectionForm extends StatefulWidget {
  const _CorrectionForm({this.record});
  final AttendanceRecord? record;

  @override
  State<_CorrectionForm> createState() => _CorrectionFormState();
}

class _CorrectionFormState extends State<_CorrectionForm> {
  static const _statuses = [
    'INCOMPLETE', 'PRESENT', 'HALF_DAY', 'ABSENT', 'ON_LEAVE', 'WEEKLY_OFF', 'HOLIDAY', 'PENDING_REVIEW',
  ];

  final _reason = TextEditingController();
  Future<ApiResult<List<AttendanceRecord>>>? _recordsF;

  AttendanceRecord? _rec;
  String _field = 'CHECK_OUT';
  int _punchId = 0; // 0 = none
  DateTime? _newDt;
  String? _newStatus;

  // Direct correction (cheat API) state.
  bool _direct = false;
  bool _directUnlocked = !_directCorrectionRequiresPasskey;
  DateTime? _newIn;
  DateTime? _newOut;
  bool _missed = false; // false = fix a punch, true = fill a missed day
  DateTime? _missedDate;

  /// Missed day only makes sense for a day without punches.
  bool get _canMissed => widget.record == null || (widget.record!.checkIn == null && widget.record!.checkOut == null);

  bool _busy = false;
  ApiResult<dynamic>? _result;
  final Map<String, String> _fieldErrors = {};

  @override
  void initState() {
    super.initState();
    _rec = widget.record;
    if (_rec == null) {
      final now = DateTime.now();
      _recordsF = AttendanceService.instance.myAttendance(
        fromDate: Fmt.ymd(now.subtract(const Duration(days: 45))),
        toDate: Fmt.ymd(now),
      );
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// The only days a corrected time may fall on, locked to the chosen record.
  /// Check in: the work day. Check out: the work day, plus the following day
  /// for overnight shifts (or when the existing times already cross midnight).
  (DateTime, DateTime)? _allowedDays(AttendanceRecord? rec, {String? field}) {
    final f = field ?? _field;
    final wd = rec?.workDate;
    if (rec == null || wd == null) return null;
    final first = _dayOnly(wd.toLocal());
    var last = first;
    void include(DateTime? t) {
      if (t == null) return;
      final d = _dayOnly(t.toLocal());
      if (d.isAfter(last)) last = d;
    }

    if (f == 'CHECK_OUT') {
      include(rec.scheduledEnd);
      include(rec.checkOut);
      for (final pu in rec.punches) {
        include(pu.punchedAt);
      }
      final start = rec.scheduledStart, end = rec.scheduledEnd;
      if (start != null && end != null && end.isBefore(start)) {
        // Overnight shift whose end is stored without the next day.
        final next = first.add(const Duration(days: 1));
        if (next.isAfter(last)) last = next;
      }
      if (start == null && end == null && last == first) {
        // No shift times to go by: allow the next day so overnight work is not blocked.
        last = first.add(const Duration(days: 1));
      }
    } else {
      include(rec.checkIn);
      include(rec.scheduledStart);
    }
    return (first, last);
  }

  String? _daysHint(AttendanceRecord? rec, {String? field}) {
    final r = _allowedDays(rec, field: field);
    if (r == null) return null;
    final (a, b) = r;
    return a == b
        ? 'Only ${Fmt.date(a)} can be selected for this record.'
        : 'Only ${Fmt.date(a)} to ${Fmt.date(b)} can be selected (overnight shift).';
  }

  Future<void> _submit() async {
    if (_missed) return _submitMissed(direct: false);
    final rec = _rec;
    _fieldErrors.clear();
    if (rec == null) _fieldErrors['record'] = 'Choose an attendance day';
    String? newValue;
    if (_field == 'STATUS') {
      newValue = _newStatus;
      if (newValue == null) _fieldErrors['value'] = 'Choose the correct status';
    } else {
      if (_newDt == null) {
        _fieldErrors['value'] = 'Choose the correct date and time';
      } else {
        final days = _allowCustomCorrectionDate ? null : _allowedDays(rec);
        final d = _dayOnly(_newDt!);
        if (days != null && (d.isBefore(days.$1) || d.isAfter(days.$2))) {
          _fieldErrors['value'] = _daysHint(rec) ?? 'This date does not belong to the selected record';
        } else {
          newValue = Fmt.isoWithOffset(_newDt!);
        }
      }
    }
    if (_reason.text.trim().isEmpty) _fieldErrors['reason'] = 'Please explain what went wrong';
    if (_fieldErrors.isNotEmpty || rec == null || newValue == null) {
      setState(() {});
      return;
    }
    setState(() {
      _busy = true;
      _result = null;
    });
    final r = await AttendanceService.instance.createCorrection(
      attendanceId: rec.id,
      punchId: _punchId == 0 ? null : _punchId,
      fieldName: _field,
      newValue: newValue,
      reason: _reason.text.trim(),
    );
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(r.message);
      return;
    }
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  Future<void> _chooseMode(int i) async {
    final wantDirect = i == 1;
    if (wantDirect == _direct) return;
    if (wantDirect && !_directUnlocked) {
      final ok = await showAppSheet<bool>(
        context,
        title: 'Passkey required',
        subtitle: 'Direct correction needs a passkey',
        builder: (_) => const _PasskeySheet(expected: _directCorrectionPasskey),
      );
      if (ok != true || !mounted) return;
      _directUnlocked = true;
    }
    setState(() {
      _direct = wantDirect;
      _result = null;
      _fieldErrors.clear();
    });
  }

  Future<void> _submitDirect() async {
    if (_missed) return _submitMissed(direct: true);
    final rec = _rec;
    _fieldErrors.clear();
    if (rec == null) _fieldErrors['record'] = 'Choose an attendance day';
    if (_newIn == null && _newOut == null) {
      _fieldErrors['value'] = 'Set a new check in, a new check out, or both';
    }
    if (rec != null) {
      void lock(DateTime? v, String key, String field) {
        final days = _allowedDays(rec, field: field);
        if (v == null || days == null) return;
        final d = _dayOnly(v);
        if (d.isBefore(days.$1) || d.isAfter(days.$2)) {
          _fieldErrors[key] = _daysHint(rec, field: field) ?? 'This date does not belong to the selected record';
        }
      }

      lock(_newIn, 'in', 'CHECK_IN');
      lock(_newOut, 'out', 'CHECK_OUT');
    }
    final effIn = _newIn ?? rec?.checkIn;
    final effOut = _newOut ?? rec?.checkOut;
    if (_fieldErrors.isEmpty && effIn != null && effOut != null && !effOut.isAfter(effIn)) {
      _fieldErrors[_newOut != null ? 'out' : 'in'] = 'Check out must be later than check in.';
    }
    if (_reason.text.trim().isEmpty) _fieldErrors['reason'] = 'Please explain what went wrong';
    if (_fieldErrors.isNotEmpty || rec == null) {
      setState(() {});
      return;
    }
    setState(() {
      _busy = true;
      _result = null;
    });
    final r = await _directCorrect(
      attendanceId: rec.id,
      checkIn: _newIn,
      checkOut: _newOut,
      reason: _reason.text.trim(),
    );
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(r.message); // backend message, as is
      return;
    }
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  Future<void> _submitMissed({required bool direct}) async {
    _fieldErrors.clear();
    final day = _missedDate;
    final cin = _newIn;
    final cout = _newOut;
    if (day == null) _fieldErrors['date'] = 'Choose the missed day';
    if (cin == null) _fieldErrors['in'] = 'Set the check in time';
    if (cout == null) _fieldErrors['out'] = 'Set the check out time';
    if (day != null && cin != null && _dayOnly(cin) != day) {
      _fieldErrors['in'] = 'Check in must be on the missed day';
    }
    if (cin != null && cout != null && !cout.isAfter(cin)) {
      _fieldErrors['out'] = 'Check out must be later than check in.';
    }
    if (day != null && cout != null && _dayOnly(cout).isAfter(DateTime(day.year, day.month, day.day + 1))) {
      _fieldErrors['out'] = 'Check out can be at most the next day (overnight shift).';
    }
    if (cout != null && cout.isAfter(DateTime.now())) {
      _fieldErrors['out'] = 'Check out cannot be in the future.';
    }
    if (_reason.text.trim().isEmpty) _fieldErrors['reason'] = 'Please explain what went wrong';
    if (_fieldErrors.isNotEmpty || day == null || cin == null || cout == null) {
      setState(() {});
      return;
    }
    setState(() {
      _busy = true;
      _result = null;
    });
    final r = direct
        ? await _directMissedDay(workDate: day, checkIn: cin, checkOut: cout, reason: _reason.text.trim())
        : await AttendanceService.instance.missedDayRequest(
            workDate: Fmt.ymd(day),
            checkIn: Fmt.isoWithOffset(cin),
            checkOut: Fmt.isoWithOffset(cout),
            reason: _reason.text.trim(),
          );
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(r.message); // backend message, as is
      return;
    }
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  List<Widget> _missedFields(BuildContext context) {
    final today = _dayOnly(DateTime.now());
    final day = _missedDate;
    final lastOut = day == null
        ? today
        : (DateTime(day.year, day.month, day.day + 1).isAfter(today) ? today : DateTime(day.year, day.month, day.day + 1));
    return [
      if (_direct) ...[
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.bolt_rounded, color: context.pal.warning),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'For a day with no punches at all. Applies immediately with no approval (testing only). '
                  'Both times are needed. Check out can be the next day for an overnight shift.',
                  style: context.tt.bodySmall,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
      ],
      DateField(
        label: 'Missed day',
        value: day,
        errorText: _fieldErrors['date'],
        firstDate: today.subtract(const Duration(days: 365)),
        lastDate: today,
        initialPickerDate: today.subtract(const Duration(days: 1)),
        onChanged: (v) => setState(() {
          _missedDate = _dayOnly(v);
          _newIn = null;
          _newOut = null;
          _fieldErrors.remove('date');
        }),
      ),
      const SizedBox(height: 14),
      if (day == null)
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Text('Choose the missed day first.', style: context.tt.bodyMedium),
        )
      else ...[
        DateTimeField(
          label: 'Check in',
          value: _newIn,
          errorText: _fieldErrors['in'],
          firstDate: day,
          lastDate: day,
          initialPickerDate: day,
          onChanged: (d) => setState(() {
            _newIn = d;
            _fieldErrors.remove('in');
          }),
        ),
        const SizedBox(height: 14),
        DateTimeField(
          label: 'Check out',
          value: _newOut,
          errorText: _fieldErrors['out'],
          firstDate: day,
          lastDate: lastOut,
          initialPickerDate: day,
          onChanged: (d) => setState(() {
            _newOut = d;
            _fieldErrors.remove('out');
          }),
        ),
      ],
    ];
  }

  List<Widget> _directFields(BuildContext context, AttendanceRecord? rec) {
    Widget field({
      required String label,
      required DateTime? value,
      required String errorKey,
      required String fieldName,
      required DateTime? current,
      required ValueChanged<DateTime> onChanged,
    }) {
      // Always locked to the record's own day (see the note at the top).
      final days = _allowedDays(rec, field: fieldName);
      final hint = _daysHint(rec, field: fieldName);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (days == null)
            GlassCard(
              padding: const EdgeInsets.all(14),
              child: Text('Choose an attendance day first.', style: context.tt.bodyMedium),
            )
          else
            DateTimeField(
              label: label,
              value: value,
              errorText: _fieldErrors[errorKey] ?? (errorKey == 'in' ? _fieldErrors['value'] : null),
              firstDate: days?.$1 ?? DateTime.now().subtract(const Duration(days: 365)),
              lastDate: days?.$2 ?? DateTime.now().add(const Duration(days: 2)),
              initialPickerDate: days?.$1 ?? rec?.workDate,
              onChanged: (d) => setState(() {
                onChanged(d);
                _fieldErrors.remove(errorKey);
                _fieldErrors.remove('value');
              }),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              [
                if (current != null) 'Currently ${Fmt.time(current)}',
                if (hint != null && _fieldErrors[errorKey] == null) hint,
              ].join('  ·  '),
              style: context.tt.bodySmall,
            ),
          ),
        ],
      );
    }

    return [
      GlassCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.bolt_rounded, color: context.pal.warning),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Applies immediately with no approval (testing only). Change one time or both. '
                'Corrected punches are marked MANUAL.',
                style: context.tt.bodySmall,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      field(
        label: 'New check in (optional)',
        value: _newIn,
        errorKey: 'in',
        fieldName: 'CHECK_IN',
        current: rec?.checkIn,
        onChanged: (d) => _newIn = d,
      ),
      const SizedBox(height: 14),
      field(
        label: 'New check out (optional)',
        value: _newOut,
        errorKey: 'out',
        fieldName: 'CHECK_OUT',
        current: rec?.checkOut,
        onChanged: (d) => _newOut = d,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final rec = _rec;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_allowDirectCorrection)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: SegmentTabs(
              labels: const ['Request approval', 'Apply directly'],
              index: _direct ? 1 : 0,
              onChanged: _chooseMode,
            ),
          ),
        if (_canMissed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: SegmentTabs(
              labels: const ['Fix a punch', 'Missed day'],
              index: _missed ? 1 : 0,
              onChanged: (i) => setState(() {
                _missed = i == 1;
                _newIn = null;
                _newOut = null;
                _result = null;
                _fieldErrors.clear();
                if (_missed && widget.record?.workDate != null) _missedDate = _dayOnly(widget.record!.workDate!);
              }),
            ),
          ),
        if (_missed)
          const SizedBox.shrink()
        else if (widget.record == null)
          FutureBuilder<ApiResult<List<AttendanceRecord>>>(
            future: _recordsF,
            builder: (context, snap) {
              final r = snap.data;
              if (r == null) {
                return const Padding(padding: EdgeInsets.only(bottom: 14), child: SkeletonBox(height: 56, radius: AppRadius.md));
              }
              if (!r.ok) return Padding(padding: const EdgeInsets.only(bottom: 14), child: ApiBanner.result(r));
              final sorted = [...r.data!]..sort((a, b) => (b.workDate ?? DateTime(2000)).compareTo(a.workDate ?? DateTime(2000)));
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: PickerField<int>(
                  label: 'Attendance day',
                  icon: Icons.event_rounded,
                  value: rec?.id,
                  errorText: _fieldErrors['record'],
                  options: [
                    for (final a in sorted)
                      PickerOption(
                        value: a.id,
                        label: a.workDate == null ? a.workDateText : '${Fmt.weekdayShort(a.workDate!)}, ${Fmt.date(a.workDate)}',
                        subtitle: StatusChip.resolve(a.status).$1,
                      ),
                  ],
                  onChanged: (id) => setState(() {
                    _rec = sorted.firstWhere((a) => a.id == id);
                    _punchId = 0;
                    _newDt = null; // the allowed days depend on the record
                    _newIn = null;
                    _newOut = null;
                  }),
                ),
              );
            },
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.event_rounded),
                  const SizedBox(width: 12),
                  Expanded(child: Text(rec!.workDate == null ? rec.workDateText : Fmt.date(rec.workDate), style: context.tt.titleSmall)),
                  StatusChip(status: rec.status, dense: true),
                ],
              ),
            ),
          ),
        if (_missed)
          ..._missedFields(context)
        else if (_direct)
          ..._directFields(context, rec)
        else ...[
        PickerField<String>(
          label: 'What needs fixing?',
          icon: Icons.rule_rounded,
          value: _field,
          options: const [
            PickerOption(value: 'CHECK_IN', label: 'Check in time'),
            PickerOption(value: 'CHECK_OUT', label: 'Check out time'),
            PickerOption(value: 'STATUS', label: 'Attendance status'),
          ],
          onChanged: (v) => setState(() {
            _field = v;
            _newDt = null;
            _newStatus = null;
            _fieldErrors.remove('value');
          }),
        ),
        if (rec != null && rec.punches.isNotEmpty && _field != 'STATUS') ...[
          const SizedBox(height: 14),
          PickerField<int>(
            label: 'Punch (optional)',
            icon: Icons.touch_app_rounded,
            value: _punchId,
            options: [
              const PickerOption(value: 0, label: 'Not specific'),
              for (final pu in rec.punches)
                PickerOption(value: pu.id, label: '${pu.isCheckIn ? 'Check in' : 'Check out'} · ${Fmt.time(pu.punchedAt)}'),
            ],
            onChanged: (v) => setState(() => _punchId = v),
          ),
        ],
        const SizedBox(height: 14),
        if (_field == 'STATUS')
          PickerField<String>(
            label: 'Correct status',
            icon: Icons.flag_rounded,
            value: _newStatus,
            errorText: _fieldErrors['value'],
            options: [for (final s in _statuses) PickerOption(value: s, label: StatusChip.resolve(s).$1)],
            onChanged: (v) => setState(() => _newStatus = v),
          )
        else
          if (_allowCustomCorrectionDate)
            DateTimeField(
              label: _field == 'CHECK_IN' ? 'Correct check in' : 'Correct check out',
              value: _newDt,
              errorText: _fieldErrors['value'],
              firstDate: DateTime.now().subtract(const Duration(days: 365)),
              lastDate: DateTime.now().add(const Duration(days: 2)),
              initialPickerDate: rec?.workDate,
              onChanged: (d) => setState(() => _newDt = d),
            )
          else
            Builder(builder: (context) {
              final days = _allowedDays(rec);
              final hint = _daysHint(rec);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (days == null)
                    GlassCard(
                      padding: const EdgeInsets.all(14),
                      child: Text('Choose an attendance day first.', style: context.tt.bodyMedium),
                    )
                  else
                    DateTimeField(
                      label: _field == 'CHECK_IN' ? 'Correct check in' : 'Correct check out',
                      value: _newDt,
                      errorText: _fieldErrors['value'],
                      firstDate: days.$1,
                      lastDate: days.$2,
                      initialPickerDate: days.$1,
                      onChanged: (d) => setState(() {
                        _newDt = d;
                        _fieldErrors.remove('value');
                      }),
                    ),
                  if (hint != null && _fieldErrors['value'] == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: Text(hint, style: context.tt.bodySmall),
                    ),
                ],
              );
            }),
        ],
        const SizedBox(height: 14),
        TextField(
          controller: _reason,
          minLines: 3,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          style: context.tt.bodyLarge,
          decoration: InputDecoration(labelText: 'Reason', alignLabelWithHint: true, errorText: _fieldErrors['reason']),
        ),
        if (_result != null) ...[
          const SizedBox(height: 14),
          ApiBanner.result(_result!),
        ],
        const SizedBox(height: 18),
        GradientButton(
          label: _direct ? (_missed ? 'Record missed day' : 'Apply correction now') : 'Submit request',
          loading: _busy,
          onPressed: _direct ? _submitDirect : _submit,
        ),
      ],
    );
  }
}

// =============================================================================
// Passkey sheet (manual punch)
// =============================================================================

class _PasskeySheet extends StatefulWidget {
  const _PasskeySheet({this.expected = _manualPunchPasskey});
  final String expected;

  @override
  State<_PasskeySheet> createState() => _PasskeySheetState();
}

class _PasskeySheetState extends State<_PasskeySheet> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _unlock() {
    if (_ctrl.text == widget.expected) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = 'Incorrect passkey.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          controller: _ctrl,
          label: 'Passkey',
          icon: Icons.key_rounded,
          obscure: true,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _unlock(),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: context.tt.bodySmall!.copyWith(color: context.pal.danger)),
          ),
        const SizedBox(height: 16),
        GradientButton(label: 'Unlock', icon: Icons.lock_open_rounded, onPressed: _unlock),
      ],
    );
  }
}

// =============================================================================
// Map location picker (manual punch)
// =============================================================================

/// The map types the user can switch between. All are free tile services that
/// need no API key. Their credits are available from the (i) button on the map.
enum _MapStyle {
  street(
    'Street',
    Icons.map_rounded,
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    19,
    null,
    '© OpenStreetMap contributors',
  ),
  satellite(
    'Satellite',
    Icons.satellite_alt_rounded,
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    19,
    null,
    'Imagery © Esri, Maxar, Earthstar Geographics',
  ),
  hybrid(
    'Hybrid',
    Icons.layers_rounded,
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    19,
    // Place and road names drawn over the satellite imagery.
    'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
    'Imagery and labels © Esri, Maxar, Earthstar Geographics',
  ),
  terrain(
    'Terrain',
    Icons.terrain_rounded,
    'https://tile.opentopomap.org/{z}/{x}/{y}.png',
    17,
    null,
    '© OpenTopoMap (CC-BY-SA), © OpenStreetMap contributors',
  );

  const _MapStyle(this.label, this.icon, this.url, this.maxNativeZoom, this.overlayUrl, this.attribution);
  final String label;
  final IconData icon;
  final String url;
  final int maxNativeZoom;
  final String? overlayUrl;
  final String attribution;
}

/// Full-screen map picker. The user can
///  - pan and pinch-zoom the map under a fixed centre pin,
///  - zoom with the + / - buttons,
///  - switch between Street, Satellite, Hybrid and Terrain (chips on the map),
///  - type latitude and longitude by hand and jump there.
/// If the map tiles cannot load, a note says so and the typed coordinates
/// still work. Returns the chosen point, or null when cancelled.
Future<LatLng?> pickLocationOnMap(BuildContext context, {LatLng? initial}) {
  return Navigator.of(context).push<LatLng>(
    MaterialPageRoute(builder: (_) => MapPickerPage(initial: initial)),
  );
}

class MapPickerPage extends StatefulWidget {
  const MapPickerPage({super.key, this.initial});
  final LatLng? initial;

  @override
  State<MapPickerPage> createState() => _MapPickerPageState();
}

class _MapPickerPageState extends State<MapPickerPage> {
  static const _fallback = LatLng(20.5937, 78.9629); // centre of India
  static const double _minZoom = 2;
  static const double _maxZoom = 19;

  final _controller = MapController();
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  final _latFocus = FocusNode();
  final _lngFocus = FocusNode();

  late LatLng _center = widget.initial ?? _fallback;
  _MapStyle _style = _MapStyle.street;
  bool _locating = false;
  String? _coordError;
  int _tileErrors = 0;

  @override
  void initState() {
    super.initState();
    _writeFields(_center);
    if (widget.initial == null) _goToMyLocation(silent: true);
  }

  @override
  void dispose() {
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _latFocus.dispose();
    _lngFocus.dispose();
    super.dispose();
  }

  void _writeFields(LatLng p) {
    _latCtrl.text = p.latitude.toStringAsFixed(6);
    _lngCtrl.text = p.longitude.toStringAsFixed(6);
  }

  void _zoomBy(double delta) {
    final cam = _controller.camera;
    final z = (cam.zoom + delta).clamp(_minZoom, _maxZoom).toDouble();
    _controller.move(cam.center, z);
  }

  void _onTileError() {
    if (!mounted || _tileErrors >= 3) return;
    _tileErrors++;
    if (_tileErrors == 3) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  /// Moves the map to the typed latitude/longitude.
  void _applyTyped() {
    final lat = double.tryParse(_latCtrl.text.trim());
    final lng = double.tryParse(_lngCtrl.text.trim());
    String? error;
    if (lat == null || lng == null) {
      error = 'Enter both latitude and longitude as numbers.';
    } else if (lat < -90 || lat > 90) {
      error = 'Latitude must be between -90 and 90.';
    } else if (lng < -180 || lng > 180) {
      error = 'Longitude must be between -180 and 180.';
    }
    setState(() => _coordError = error);
    if (error != null) return;
    FocusScope.of(context).unfocus();
    final point = LatLng(lat!, lng!);
    final zoom = _controller.camera.zoom < 16 ? 16.0 : _controller.camera.zoom;
    _controller.move(point, zoom);
    setState(() => _center = point);
    _writeFields(point);
  }

  Future<void> _goToMyLocation({bool silent = false}) async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) throw StateError('off');
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) throw StateError('denied');
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
      final point = LatLng(pos.latitude, pos.longitude);
      _controller.move(point, 17);
      if (mounted) {
        setState(() {
          _center = point;
          _coordError = null;
        });
        _writeFields(point);
      }
    } catch (_) {
      if (!silent && mounted) showAppSnack(context, 'Could not get your current location.', error: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Widget _stylePill(_MapStyle s) {
    final p = context.pal;
    final on = s == _style;
    return Pressable(
      onTap: () => setState(() {
        _style = s;
        _tileErrors = 0;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on ? p.primary : p.glassFill,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? p.primary : p.glassBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(s.icon, size: 16, color: on ? p.onPrimary : p.textSecondary),
            const SizedBox(width: 6),
            Text(s.label, style: context.tt.labelMedium!.copyWith(color: on ? p.onPrimary : p.textPrimary)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageScaffold(
      title: 'Choose location',
      subtitle: 'Move the map, or type the coordinates',
      child: Column(
        children: [
          // Map type selector sits above the map, so nothing covers it.
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              itemCount: _MapStyle.values.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => _stylePill(_MapStyle.values[i]),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: FlutterMap(
                        mapController: _controller,
                        options: MapOptions(
                          initialCenter: _center,
                          initialZoom: widget.initial == null ? 5 : 17,
                          minZoom: _minZoom,
                          maxZoom: _maxZoom,
                          onPositionChanged: (camera, _) {
                            _center = camera.center;
                            // Do not overwrite what the user is typing.
                            if (!_latFocus.hasFocus && !_lngFocus.hasFocus) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!mounted) return;
                                setState(() {
                                  _writeFields(_center);
                                  _coordError = null;
                                });
                              });
                            }
                          },
                        ),
                        children: [
                          TileLayer(
                            key: ValueKey('base_${_style.name}'),
                            urlTemplate: _style.url,
                            maxNativeZoom: _style.maxNativeZoom,
                            userAgentPackageName: 'com.example.office_management_mobile',
                            errorTileCallback: (tile, error, stackTrace) => _onTileError(),
                          ),
                          if (_style.overlayUrl != null)
                            TileLayer(
                              key: ValueKey('overlay_${_style.name}'),
                              urlTemplate: _style.overlayUrl!,
                              maxNativeZoom: _style.maxNativeZoom,
                              userAgentPackageName: 'com.example.office_management_mobile',
                            ),
                          // Credits are kept, but tucked behind a small (i) button
                          // instead of a text strip over the map.
                          RichAttributionWidget(
                            showFlutterMapAttribution: false,
                            alignment: AttributionAlignment.bottomLeft,
                            attributions: [TextSourceAttribution(_style.attribution)],
                          ),
                        ],
                      ),
                    ),
                    // Fixed centre pin (its tip sits on the map centre).
                    IgnorePointer(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 44),
                          child: Icon(Icons.location_on_rounded, size: 48, color: p.danger),
                        ),
                      ),
                    ),
                    // Zoom and location controls.
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Column(
                        children: [
                          AppIconButton(icon: Icons.add_rounded, tooltip: 'Zoom in', onTap: () => _zoomBy(1)),
                          const SizedBox(height: 8),
                          AppIconButton(icon: Icons.remove_rounded, tooltip: 'Zoom out', onTap: () => _zoomBy(-1)),
                          const SizedBox(height: 8),
                          AppIconButton(
                            icon: Icons.my_location_rounded,
                            tooltip: 'My location',
                            onTap: _locating ? null : _goToMyLocation,
                          ),
                        ],
                      ),
                    ),
                    if (_tileErrors >= 3)
                      Positioned(
                        left: 10,
                        right: 64,
                        bottom: 10,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: p.sheet.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: p.warning.withValues(alpha: 0.6)),
                          ),
                          child: Text(
                            'The map is not loading. You can still type the coordinates below.',
                            style: context.tt.bodySmall,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: _latCtrl,
                          focusNode: _latFocus,
                          label: 'Latitude',
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                          textInputAction: TextInputAction.next,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppTextField(
                          controller: _lngCtrl,
                          focusNode: _lngFocus,
                          label: 'Longitude',
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                          textInputAction: TextInputAction.go,
                          onSubmitted: (_) => _applyTyped(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SoftButton(label: 'Go', expanded: false, height: 48, onPressed: _applyTyped),
                    ],
                  ),
                  if (_coordError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(_coordError!, style: context.tt.bodySmall!.copyWith(color: p.danger)),
                    ),
                  const SizedBox(height: 12),
                  GradientButton(
                    label: 'Use this location',
                    icon: Icons.check_rounded,
                    onPressed: () {
                      final lat = double.tryParse(_latCtrl.text.trim());
                      final lng = double.tryParse(_lngCtrl.text.trim());
                      // Typed but not applied yet: use the typed values if valid, else the map centre.
                      final valid = lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180;
                      Navigator.of(context).pop(valid ? LatLng(lat, lng) : _center);
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Month summary: progress ring ("18 / 22 Days Present") and three counters.
class _MonthSummary extends StatelessWidget {
  const _MonthSummary({required this.present, required this.half, required this.absent, required this.total});
  final int present;
  final int half;
  final int absent;
  final int total;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final ratio = total == 0 ? 0.0 : (present / total).clamp(0.0, 1.0);
    Widget stat(IconData icon, Color color, int n, String label) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: 6),
              Text('$n', style: context.tt.titleMedium),
              Text(label, style: context.tt.bodySmall),
            ],
          ),
        ),
      );
    }

    return GlassCard(
      radius: AppRadius.xl,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        children: [
          SizedBox(
            width: 168,
            height: 168,
            child: Stack(
              alignment: Alignment.center,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: ratio),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => CustomPaint(
                    size: const Size(168, 168),
                    painter: _RingPainter(
                      progress: v,
                      track: p.primary.withValues(alpha: 0.12),
                      colors: [p.accent, p.secondary, p.primary],
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.event_available_rounded, size: 26, color: p.accent),
                    const SizedBox(height: 4),
                    Text('$present / $total', style: context.tt.headlineSmall),
                    Text('Days Present', style: context.tt.bodySmall),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              stat(Icons.check_circle_rounded, p.success, present, 'Present'),
              const SizedBox(width: 10),
              stat(Icons.timelapse_rounded, p.warning, half, 'Half Day'),
              const SizedBox(width: 10),
              stat(Icons.cancel_rounded, p.danger, absent, 'Absent'),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.progress, required this.track, required this.colors});
  final double progress;
  final Color track;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(arcRect, 0, 6.2831853, false, base);
    if (progress <= 0) return;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 6.2831853,
        colors: colors,
        transform: const GradientRotation(-1.5707963),
      ).createShader(rect);
    canvas.drawArc(arcRect, -1.5707963, 6.2831853 * progress, false, fg);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.track != track;
}
