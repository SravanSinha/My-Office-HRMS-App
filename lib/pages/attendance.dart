import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../common/approval_stepper.dart';
import '../common/common_widgets.dart';
import '../common/navigation.dart';
import '../common/theme_manager.dart';
import '../config/api_service.dart';
import '../models/attendance_model.dart';
import '../services/attendance_service.dart';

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
          ? GradientFab(
          label: 'New request',
          icon: Icons.add_rounded,
          onPressed: _newCorrection)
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
      AttendanceService.instance
          .myAttendance(workDate: Fmt.ymd(DateTime.now()));

  Future<void> _punch(String label) async {
    final msg = await showAppSheet<String>(
      context,
      title: label,
      subtitle: 'Location and a selfie are captured for verification',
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
                    Text('${Fmt.weekdayShort(now)}, ${Fmt.date(now)}',
                        style: context.tt.bodyMedium),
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
                            BoxShadow(
                                color: p.primary.withValues(alpha: 0.45),
                                blurRadius: 36,
                                spreadRadius: 2,
                                offset: const Offset(0, 14)),
                          ],
                        ),
                        foregroundDecoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0.25),
                              Colors.white.withValues(alpha: 0)
                            ],
                            stops: const [0, 0.5],
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.fingerprint_rounded,
                                size: 58, color: p.onPrimary),
                            const SizedBox(height: 4),
                            Text(label,
                                style: context.tt.titleMedium!
                                    .copyWith(color: p.onPrimary)),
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
                        if (rec != null)
                          StatusChip(status: rec.status)
                        else
                          const StatusChip(
                              status: 'PENDING', label: 'Not punched today'),
                        if (rec != null && rec.shiftName.isNotEmpty)
                          StatusChip(
                              status: 'SHIFT',
                              label: rec.shiftName,
                              kind: StatusKind.info),
                      ],
                    ),
                    if (rec != null) ...[
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                              child: _kv(
                                  context, 'Check in', Fmt.time(rec.checkIn))),
                          Expanded(
                              child: _kv(context, 'Check out',
                                  Fmt.time(rec.checkOut))),
                          Expanded(
                              child: _kv(context, 'Worked',
                                  Fmt.minutes(rec.netWorkMinutes))),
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
                    decoration: BoxDecoration(
                        color: p.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14)),
                    child: Icon(Icons.face_rounded, color: p.accent),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                        'Test your face match before punching to avoid a failed attempt.',
                        style: context.tt.bodyMedium),
                  ),
                  const SizedBox(width: 10),
                  SoftButton(
                      label: 'Test',
                      expanded: false,
                      height: 42,
                      onPressed: _faceTest),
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
          Icon(ok ? Icons.check_rounded : Icons.close_rounded,
              size: 12, color: ok ? p.success : p.danger),
          const SizedBox(width: 3),
          Text(text,
              style: context.tt.labelSmall!.copyWith(
                  color: ok ? p.success : p.danger, letterSpacing: 0)),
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
              decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14)),
              child: Icon(
                  punch.isCheckIn ? Icons.login_rounded : Icons.logout_rounded,
                  color: c,
                  size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(punch.isCheckIn ? 'Checked in' : 'Checked out',
                      style: context.tt.titleSmall),
                  Text(Fmt.dateTime(punch.punchedAt),
                      style: context.tt.bodySmall),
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
                  errorBuilder: (_, __, ___) =>
                  const SizedBox(width: 52, height: 52),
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

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _locError = null;
      _locOpenSettings = false;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const _LocationException(
            'Location services are turned off. Please enable them and try again.');
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied)
        perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied) {
        throw const _LocationException('Location permission was denied.');
      }
      if (perm == LocationPermission.deniedForever) {
        throw const _LocationException(
            'Location permission is blocked. Enable it in app settings.',
            openSettings: true);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 25)),
      );
      if (!mounted) return;
      setState(() {
        _pos = pos;
        _locating = false;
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
      showAppSnack(context,
          'Could not open the camera. Check camera permission and try again.',
          error: true);
      return;
    }
    setState(() {
      _selfie = path;
      _faceResult = null;
      _result = null;
    });
  }

  Future<void> _faceCheck() async {
    final path = _selfie;
    if (path == null) return;
    setState(() {
      _faceBusy = true;
      _faceResult = null;
    });
    final r = await _service.faceTest(path);
    if (!mounted) return;
    setState(() {
      _faceBusy = false;
      _faceResult = r;
    });
  }

  Future<void> _submit() async {
    final pos = _pos;
    final selfie = _selfie;
    if (pos == null || selfie == null) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    final r = await _service.punch(
      latitude: pos.latitude,
      longitude: pos.longitude,
      accuracy: pos.accuracy,
      selfiePath: selfie,
    );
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
    final ready = _pos != null && _selfie != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _locationTile(context),
        const SizedBox(height: 12),
        _selfieTile(context),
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
              'Wait for your location and take a selfie to continue.',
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
      leading = const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.4));
      title = 'Getting your location…';
    } else if (pos != null) {
      leading = Icon(Icons.my_location_rounded, color: p.success);
      title = 'Location captured';
      sub =
      '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}  ·  ±${pos.accuracy.toStringAsFixed(0)} m';
      action =
          AppIconButton(icon: Icons.refresh_rounded, size: 38, onTap: _locate);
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
                  : Image.file(File(path), fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(path == null ? 'Selfie required' : 'Selfie ready',
                    style: context.tt.titleSmall),
                const SizedBox(height: 2),
                Text(
                  path == null
                      ? 'Use the front camera, face the light.'
                      : 'Not happy with it? Retake.',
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
  ApiResult<FaceResult>? _result;

  Future<void> _run() async {
    final path = await captureSelfie();
    if (!mounted) return;
    if (path == null) {
      showAppSnack(context,
          'Could not open the camera. Check camera permission and try again.',
          error: true);
      return;
    }
    setState(() {
      _path = path;
      _busy = true;
      _result = null;
    });
    final r = await AttendanceService.instance.faceTest(path);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_path != null)
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.file(File(_path!),
                  width: 140, height: 140, fit: BoxFit.cover),
            ),
          ),
        if (_path != null) const SizedBox(height: 14),
        if (r != null) ...[
          ApiBanner.result(r),
          if (r.ok && r.data?.similarity != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Similarity ${r.data!.similarity!.toStringAsFixed(3)}',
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

  void _shift(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              AppIconButton(
                  icon: Icons.chevron_left_rounded,
                  size: 40,
                  onTap: () => _shift(-1)),
              Expanded(
                child: Text(Fmt.monthYear(_month),
                    textAlign: TextAlign.center, style: context.tt.titleMedium),
              ),
              Opacity(
                opacity: _isCurrentMonth ? 0.35 : 1,
                child: AppIconButton(
                    icon: Icons.chevron_right_rounded,
                    size: 40,
                    onTap: _isCurrentMonth ? null : () => _shift(1)),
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
                        message:
                        'Nothing recorded for ${Fmt.monthYear(_month)}.',
                      ),
                    ),
                  ],
                );
              }
              final sorted = [...list]..sort((a, b) =>
                  (b.workDate ?? DateTime(2000))
                      .compareTo(a.workDate ?? DateTime(2000)));
              final counts = <String, int>{};
              for (final r in sorted) {
                counts.update(r.status.toUpperCase(), (v) => v + 1,
                    ifAbsent: () => 1);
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
                            StatusChip(
                                status: e.key,
                                label: '${e.value} ${StatusChip.resolve(e.key).$1}'),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  for (final r in sorted)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassCard(
                        onTap: () => pushPage(
                            context, AttendanceDetailPage(attendanceId: r.id)),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 52,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                  color: p.primary.withValues(alpha: 0.13),
                                  borderRadius: BorderRadius.circular(14)),
                              child: Column(
                                children: [
                                  Text('${r.workDate?.day ?? ''}',
                                      style: context.tt.titleMedium),
                                  Text(
                                      r.workDate == null
                                          ? ''
                                          : Fmt.weekdayShort(r.workDate!),
                                      style: context.tt.labelSmall),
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
                            Icon(Icons.chevron_right_rounded,
                                color: p.textMuted),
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
                            rec.workDate == null
                                ? rec.workDateText
                                : '${Fmt.weekdayShort(rec.workDate!)}, ${Fmt.date(rec.workDate)}',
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
                    InfoRow(
                        label: 'Check in',
                        value: Fmt.time(rec.checkIn),
                        icon: Icons.login_rounded),
                    InfoRow(
                        label: 'Check out',
                        value: Fmt.time(rec.checkOut),
                        icon: Icons.logout_rounded),
                    InfoRow(
                        label: 'Net work',
                        value: Fmt.minutes(rec.netWorkMinutes),
                        icon: Icons.timer_rounded),
                    if (rec.breakMinutesDeducted > 0)
                      InfoRow(
                          label: 'Break deducted',
                          value: Fmt.minutes(rec.breakMinutesDeducted),
                          icon: Icons.free_breakfast_rounded),
                    if (rec.overtimeMinutes > 0)
                      InfoRow(
                          label: 'Overtime',
                          value: Fmt.minutes(rec.overtimeMinutes),
                          icon: Icons.more_time_rounded),
                    if (rec.lateMinutes > 0)
                      InfoRow(
                          label: 'Late by',
                          value: Fmt.minutes(rec.lateMinutes),
                          icon: Icons.schedule_rounded,
                          valueColor: p.warning),
                    if (rec.earlyDepartureMinutes > 0)
                      InfoRow(
                          label: 'Left early by',
                          value: Fmt.minutes(rec.earlyDepartureMinutes),
                          icon: Icons.exit_to_app_rounded,
                          valueColor: p.warning),
                  ],
                ),
              ),
              if (rec.punches.isNotEmpty) ...[
                const SectionHeader(title: 'Punches'),
                for (final pu in rec.punches) PunchTile(punch: pu),
              ],
              const SizedBox(height: 16),
              SoftButton(
                  label: 'Request correction',
                  icon: Icons.edit_calendar_rounded,
                  onPressed: () => _correct(rec)),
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
        FilterChipsRow<String>(
            options: _filters,
            selected: _status,
            onSelected: (v) => setState(() => _status = v)),
        const SizedBox(height: 10),
        Expanded(
          child: ApiLoader<List<AttendanceCorrection>>(
            reloadKey: '$_status|$_epoch',
            loader: () => AttendanceService.instance
                .corrections(status: _status == 'ALL' ? null : _status),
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
                        message:
                        'Missed a punch? Tap "New request" to ask for a fix.',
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
                        onWithdraw:
                        _withdrawingId == null ? () => _withdraw(c) : null,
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
  const _CorrectionCard(
      {required this.correction, this.onWithdraw, this.withdrawing = false});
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
              StatusChip(
                  status: c.status,
                  label: pending ? 'Pending approval' : null,
                  dense: true),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child: _valueBox(
                      context,
                      'Current',
                      _formatCorrectionValue(c.fieldName, c.oldValue),
                      p.textMuted)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.arrow_forward_rounded,
                    size: 18, color: p.textMuted),
              ),
              Expanded(
                  child: _valueBox(
                      context,
                      'Requested',
                      _formatCorrectionValue(c.fieldName, c.newValue),
                      p.primary)),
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
              decoration: BoxDecoration(
                  color: p.glassFill, borderRadius: BorderRadius.circular(12)),
              child: Text('Review note: ${c.reviewNote}',
                  style: context.tt.bodySmall),
            ),
          ],
          ApprovalStepper(record: c.raw),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                  child: Text('Requested ${Fmt.dateTime(c.createdAt)}',
                      style: context.tt.bodySmall)),
              if (pending)
                TextButton.icon(
                  onPressed: onWithdraw,
                  style: TextButton.styleFrom(foregroundColor: p.danger),
                  icon: withdrawing
                      ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: p.danger))
                      : const Icon(Icons.undo_rounded, size: 18),
                  label: const Text('Withdraw'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _valueBox(
      BuildContext context, String label, String value, Color color) =>
      Container(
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
Future<String?> showCorrectionSheet(BuildContext context,
    {AttendanceRecord? record}) {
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
    'INCOMPLETE',
    'PRESENT',
    'HALF_DAY',
    'ABSENT',
    'ON_LEAVE',
    'WEEKLY_OFF',
    'HOLIDAY',
    'PENDING_REVIEW',
  ];

  final _reason = TextEditingController();
  Future<ApiResult<List<AttendanceRecord>>>? _recordsF;

  AttendanceRecord? _rec;
  String _field = 'CHECK_OUT';
  int _punchId = 0; // 0 = none
  DateTime? _newDt;
  String? _newStatus;

  bool _busy = false;
  ApiResult<dynamic>? _result;
  final Map<String, String> _fieldErrors = {};
  bool _missed = false; // false = fix a punch, true = fill a missed day
  DateTime? _missedDate;
  DateTime? _newIn;
  DateTime? _newOut;

  /// A missed day only makes sense for a day without any punch.
  bool get _canMissed =>
      widget.record == null ||
          (widget.record!.checkIn == null && widget.record!.checkOut == null);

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
  (DateTime, DateTime)? _allowedDays(AttendanceRecord? rec) {
    final wd = rec?.workDate;
    if (rec == null || wd == null) return null;
    final first = _dayOnly(wd.toLocal());
    var last = first;
    void include(DateTime? t) {
      if (t == null) return;
      final d = _dayOnly(t.toLocal());
      if (d.isAfter(last)) last = d;
    }

    if (_field == 'CHECK_OUT') {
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

  String? _daysHint(AttendanceRecord? rec) {
    final r = _allowedDays(rec);
    if (r == null) return null;
    final (a, b) = r;
    return a == b
        ? 'Only ${Fmt.date(a)} can be selected for this record.'
        : 'Only ${Fmt.date(a)} to ${Fmt.date(b)} can be selected (overnight shift).';
  }

  Future<void> _submitMissed() async {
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
    if (day != null &&
        cout != null &&
        _dayOnly(cout).isAfter(DateTime(day.year, day.month, day.day + 1))) {
      _fieldErrors['out'] =
      'Check out can be at most the next day (overnight shift).';
    }
    if (cout != null && cout.isAfter(DateTime.now())) {
      _fieldErrors['out'] = 'Check out cannot be in the future.';
    }
    if (_reason.text.trim().isEmpty)
      _fieldErrors['reason'] = 'Please explain what went wrong';
    if (_fieldErrors.isNotEmpty || day == null || cin == null || cout == null) {
      setState(() {});
      return;
    }
    setState(() {
      _busy = true;
      _result = null;
    });
    final r = await AttendanceService.instance.missedDayRequest(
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
        : (DateTime(day.year, day.month, day.day + 1).isAfter(today)
        ? today
        : DateTime(day.year, day.month, day.day + 1));
    return [
      GlassCard(
        padding: const EdgeInsets.all(14),
        child: Text(
          'For a day with no punches at all. Give both times; check out can be the next day for an overnight shift.',
          style: context.tt.bodySmall,
        ),
      ),
      const SizedBox(height: 14),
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
          child: Text('Choose the missed day first.',
              style: context.tt.bodyMedium),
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

  Future<void> _submit() async {
    if (_missed) return _submitMissed();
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
        final days = _allowedDays(rec);
        final d = _dayOnly(_newDt!);
        if (days != null && (d.isBefore(days.$1) || d.isAfter(days.$2))) {
          _fieldErrors['value'] = _daysHint(rec) ??
              'This date does not belong to the selected record';
        } else {
          newValue = Fmt.isoWithOffset(_newDt!);
        }
      }
    }
    if (_reason.text.trim().isEmpty)
      _fieldErrors['reason'] = 'Please explain what went wrong';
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

  @override
  Widget build(BuildContext context) {
    final rec = _rec;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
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
                if (_missed && widget.record?.workDate != null)
                  _missedDate = _dayOnly(widget.record!.workDate!);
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
                return const Padding(
                    padding: EdgeInsets.only(bottom: 14),
                    child: SkeletonBox(height: 56, radius: AppRadius.md));
              }
              if (!r.ok)
                return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: ApiBanner.result(r));
              final sorted = [...r.data!]..sort((a, b) =>
                  (b.workDate ?? DateTime(2000))
                      .compareTo(a.workDate ?? DateTime(2000)));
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
                        label: a.workDate == null
                            ? a.workDateText
                            : '${Fmt.weekdayShort(a.workDate!)}, ${Fmt.date(a.workDate)}',
                        subtitle: StatusChip.resolve(a.status).$1,
                      ),
                  ],
                  onChanged: (id) => setState(() {
                    _rec = sorted.firstWhere((a) => a.id == id);
                    _punchId = 0;
                    _newDt = null; // the allowed days depend on the record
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
                  Expanded(
                      child: Text(
                          rec!.workDate == null
                              ? rec.workDateText
                              : Fmt.date(rec.workDate),
                          style: context.tt.titleSmall)),
                  StatusChip(status: rec.status, dense: true),
                ],
              ),
            ),
          ),
        if (_missed)
          ..._missedFields(context)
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
                  PickerOption(
                      value: pu.id,
                      label:
                      '${pu.isCheckIn ? 'Check in' : 'Check out'} · ${Fmt.time(pu.punchedAt)}'),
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
              options: [
                for (final s in _statuses)
                  PickerOption(value: s, label: StatusChip.resolve(s).$1)
              ],
              onChanged: (v) => setState(() => _newStatus = v),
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
                      child: Text('Choose an attendance day first.',
                          style: context.tt.bodyMedium),
                    )
                  else
                    DateTimeField(
                      label: _field == 'CHECK_IN'
                          ? 'Correct check in'
                          : 'Correct check out',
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
          decoration: InputDecoration(
              labelText: 'Reason',
              alignLabelWithHint: true,
              errorText: _fieldErrors['reason']),
        ),
        if (_result != null) ...[
          const SizedBox(height: 14),
          ApiBanner.result(_result!),
        ],
        const SizedBox(height: 18),
        GradientButton(
            label: 'Submit request', loading: _busy, onPressed: _submit),
      ],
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
