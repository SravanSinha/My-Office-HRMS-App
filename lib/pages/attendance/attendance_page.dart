import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/navigation.dart';
import '../../core/network/api_service.dart';
import '../../core/permissions/permission_service.dart';
import '../../core/plan_access.dart';
import '../../core/theme/app_theme.dart';
import '../../models/attendance_model.dart';
import '../../services/attendance_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/approver_line.dart';
import 'widgets/attendance_common.dart';
import 'widgets/attendance_rules.dart';
import 'widgets/corrections_tab.dart';
import 'widgets/history_tab.dart';
import 'widgets/punch_tab.dart';

/// Attendance tab: punch (live location + front-camera selfie), history and
/// correction requests. Shared parts live in `widgets/`. The dev version of
/// this file (test/dev/attendance_page.dart) adds manual punch and direct
/// fixes; copy it over this file to switch.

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
    // Batch 59: in manual mode HR enters attendance, so there is no Punch tab.
    final canPunch = AttendanceMode.canPunch;
    final labels = [if (canPunch) 'Punch', 'History', 'Corrections'];
    final tab = _tab.clamp(0, labels.length - 1);
    final onCorrections = labels[tab] == 'Corrections';
    return PageScaffold(
      isTab: true,
      title: tr('Attendance'),
      floatingActionButton: onCorrections
          ? GradientFab(
              label: tr('New request'),
              icon: Icons.add_rounded,
              onPressed: _newCorrection)
          : null,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SegmentTabs(
              labels: labels,
              index: tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: KeyedSubtree(
                key: ValueKey('${labels[tab]}$_epoch'),
                child: switch (labels[tab]) {
                  'Punch' => PunchTab(punchSheet: (_) => const _PunchSheet()),
                  'History' => const HistoryTab(onCorrect: showCorrectionSheet),
                  _ => const CorrectionsTab(),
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
        throw const LocationException(
            'Location services are turned off. Please enable them and try again.');
      }
      if (!await PermissionService.instance
          .ensure(context, AppPermission.location)) {
        throw const LocationException(
            'Location is needed to punch. Allow it and try again.');
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied)
        perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied) {
        throw const LocationException('Location permission was denied.');
      }
      if (perm == LocationPermission.deniedForever) {
        throw const LocationException(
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
    } on LocationException catch (e) {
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
    final path = await captureSelfie(context);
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

  /// Batch 59: the company may not need a selfie or a location.
  bool get _needPhoto => AttendanceMode.photoRequired;
  bool get _needLocation => AttendanceMode.locationRequired;

  Future<void> _submit() async {
    final pos = _pos;
    final selfie = _selfie;
    if ((pos == null && _needLocation) || (selfie == null && _needPhoto))
      return;
    setState(() {
      _busy = true;
      _result = null;
    });
    final r = await _service.punch(
      latitude: pos?.latitude,
      longitude: pos?.longitude,
      accuracy: pos?.accuracy,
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
    final ready = (_pos != null || !_needLocation) &&
        (_selfie != null || !_needPhoto) &&
        !(_locating && _needLocation);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _locationTile(context),
        const SizedBox(height: 12),
        // No selfie needed: the camera step is left out.
        if (_needPhoto) _selfieTile(context),
        if (_selfie != null && _needPhoto) ...[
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
          label: tr('Confirm'),
          icon: Icons.check_rounded,
          loading: _busy,
          onPressed: ready && !_faceBusy ? _submit : null,
        ),
        if (!ready)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _needPhoto && _needLocation
                  ? 'Wait for your location and take a selfie to continue.'
                  : _needPhoto
                      ? 'Take a selfie to continue.'
                      : 'Wait for your location to continue.',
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
    } else if (!_needLocation) {
      // Optional at this company: a missing location does not block the punch.
      leading = Icon(Icons.location_off_rounded, color: p.textMuted);
      title = 'Location not captured';
      sub = 'Optional at your company. You can punch without it.';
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

/// Opens the correction form. Returns the backend success message, or null.
Future<String?> showCorrectionSheet(BuildContext context,
    {AttendanceRecord? record, DateTime? missedDate}) {
  return showAppSheet<String>(
    context,
    title: tr('Request correction'),
    subtitle: tr('An admin reviews it before your attendance changes'),
    builder: (_) => _CorrectionForm(record: record, missedDate: missedDate),
  );
}

class _CorrectionForm extends StatefulWidget {
  const _CorrectionForm({this.record, this.missedDate});
  final AttendanceRecord? record;

  /// Opens straight in "missed day" mode for this date (from the calendar).
  final DateTime? missedDate;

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

  /// Register, pending requests and shifts for the date locks (null while loading).
  CorrectionContext? _ctx;

  /// Opened from a day (the day popup or the calendar): the day cannot change.
  bool get _dayLocked => widget.record != null || widget.missedDate != null;

  /// A missed day only makes sense for a day without any punch.
  bool get _canMissed =>
      widget.record == null ||
      (widget.record!.checkIn == null && widget.record!.checkOut == null);

  @override
  void initState() {
    super.initState();
    if (widget.missedDate != null) {
      _missed = true;
      _missedDate = widget.missedDate;
    }
    _rec = widget.record;
    if (_rec == null) {
      _recordsF = AttendanceService.instance.myAttendance(
        fromDate: Fmt.ymd(AttendanceRules.windowStart),
        toDate: Fmt.ymd(AttendanceRules.today),
      );
    }
    CorrectionContext.load().then((c) {
      if (mounted) setState(() => _ctx = c);
    });
  }

  /// The record's day is older than the correction window.
  bool get _recTooOld {
    final wd = _rec?.workDate;
    return wd != null && !AttendanceRules.inWindow(wd.toLocal());
  }

  /// A request for this day and field is already waiting for review.
  bool get _fieldPending {
    final rec = _rec;
    return rec != null && (_ctx?.isPending(rec.id, _field) ?? false);
  }

  /// Something on the form makes the request impossible (explained on the form).
  bool get _blocked {
    if (_missed) {
      final d = _missedDate;
      return d != null && _ctx?.missedDayProblem(d) != null;
    }
    return _recTooOld || _fieldPending;
  }

  /// Why the chosen punch time cannot be used, or null.
  String? _punchTimeError(AttendanceRecord? rec, DateTime dt) {
    if (dt.isAfter(DateTime.now())) return 'This time is in the future.';
    final days = _allowedDays(rec);
    final d = _dayOnly(dt);
    if (days != null && (d.isBefore(days.$1) || d.isAfter(days.$2)))
      return _daysHint(rec);
    if (rec == null) return null;
    final cin = rec.checkIn?.toLocal(), cout = rec.checkOut?.toLocal();
    if (_field == 'CHECK_IN' && cout != null && !dt.isBefore(cout)) {
      return 'Check in must be before your check out (${Fmt.time(cout)}).';
    }
    if (_field == 'CHECK_OUT' && cin != null && !dt.isAfter(cin)) {
      return 'Check out must be after your check in (${Fmt.time(cin)}).';
    }
    return null;
  }

  /// Whether the shift on [day] ends after midnight; null when unknown.
  bool? _overnight(DateTime day) => _ctx?.crossesMidnight(day);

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
      final night = _overnight(first);
      if (night == true) {
        final next = first.add(const Duration(days: 1));
        if (next.isAfter(last)) last = next;
      } else if (night == null &&
          start == null &&
          end == null &&
          last == first) {
        // No shift times to go by: allow the next day so overnight work is not blocked.
        last = first.add(const Duration(days: 1));
      }
    } else {
      include(rec.checkIn);
      include(rec.scheduledStart);
    }
    final today = AttendanceRules.today;
    if (last.isAfter(today)) last = today;
    if (first.isAfter(last)) last = first;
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
    final problem = day == null ? null : _ctx?.missedDayProblem(day);
    if (problem != null) _fieldErrors['date'] = problem;
    if (day != null &&
        cout != null &&
        _overnight(day) == false &&
        _dayOnly(cout) != day) {
      _fieldErrors['out'] =
          'Your shift ends the same day, so check out must be on ${Fmt.date(day)}.';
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
    final today = AttendanceRules.today;
    final day = _missedDate;
    final ctx = _ctx;
    final night = day == null ? null : _overnight(day);
    // Check out: the same day, or the next day for an overnight shift (or when the shift is unknown).
    var lastOut = day == null
        ? today
        : (night == false ? day : DateTime(day.year, day.month, day.day + 1));
    if (lastOut.isAfter(today)) lastOut = today;
    final problem =
        day == null || ctx == null ? null : ctx.missedDayProblem(day);
    final yesterday = today.subtract(const Duration(days: 1));
    final anyDay = ctx == null ||
        AttendanceRules.firstSelectable(yesterday, AttendanceRules.windowStart,
                yesterday, ctx.isMissable) !=
            null;
    return [
      GlassCard(
        padding: const EdgeInsets.all(14),
        child: Text(
          night == true
              ? 'For a day with no punches at all. Your shift ends after midnight, so check out can be the next day.'
              : 'For a day with no punches at all. Give both times.',
          style: context.tt.bodySmall,
        ),
      ),
      const SizedBox(height: 14),
      if (!_dayLocked && ctx == null)
        const SkeletonBox(height: 56, radius: AppRadius.md)
      else if (!_dayLocked && !anyDay)
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Text(
            tr('No missed days in the last {0} days. Days with punches, holidays, weekly offs, leave and days already requested are left out.', [AttendanceRules.correctionWindowDays]),
            style: context.tt.bodyMedium,
          ),
        )
      else
        DateField(
          label: tr('Missed day'),
          value: day,
          locked: _dayLocked,
          errorText: _fieldErrors['date'] ?? problem,
          helperText: _dayLocked
              ? null
              : 'Only days with no punches in the last ${AttendanceRules.correctionWindowDays} days can be picked.',
          firstDate: AttendanceRules.windowStart,
          lastDate: yesterday,
          initialPickerDate: yesterday,
          selectable: ctx?.isMissable,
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
          child: Text(tr('Choose the missed day first.'),
              style: context.tt.bodyMedium),
        )
      else if (problem == null) ...[
        DateTimeField(
          label: tr('Check in'),
          value: _newIn,
          errorText: _fieldErrors['in'],
          firstDate: day,
          lastDate: day,
          initialPickerDate: day,
          onChanged: (d) => setState(() {
            _newIn = d;
            _fieldErrors.remove('in');
            if (d.isAfter(DateTime.now()))
              _fieldErrors['in'] = 'This time is in the future.';
            if (_newOut != null && !_newOut!.isAfter(d))
              _fieldErrors['out'] = 'Check out must be later than check in.';
          }),
        ),
        const SizedBox(height: 14),
        DateTimeField(
          label: tr('Check out'),
          value: _newOut,
          errorText: _fieldErrors['out'],
          helperText: lastOut.isAfter(day)
              ? 'Can be ${Fmt.date(day)} or ${Fmt.date(lastOut)} (overnight shift).'
              : null,
          firstDate: day,
          lastDate: lastOut,
          initialPickerDate: day,
          onChanged: (d) => setState(() {
            _newOut = d;
            _fieldErrors.remove('out');
            if (d.isAfter(DateTime.now())) {
              _fieldErrors['out'] = 'This time is in the future.';
            } else if (_newIn != null && !d.isAfter(_newIn!)) {
              _fieldErrors['out'] = 'Check out must be later than check in.';
            }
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
        final e = _punchTimeError(rec, _newDt!);
        if (e != null) {
          _fieldErrors['value'] = e;
        } else {
          newValue = Fmt.isoWithOffset(_newDt!);
        }
      }
    }
    if (_reason.text.trim().isEmpty)
      _fieldErrors['reason'] = 'Please explain what went wrong';
    if (_fieldErrors.isNotEmpty ||
        rec == null ||
        newValue == null ||
        _blocked) {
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
              final sorted = [
                ...r.data!.where((a) =>
                    a.workDate == null ||
                    AttendanceRules.inWindow(a.workDate!.toLocal())),
              ]..sort((a, b) => (b.workDate ?? DateTime(2000))
                  .compareTo(a.workDate ?? DateTime(2000)));
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: PickerField<int>(
                  label: tr('Attendance day'),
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
            label: tr('What needs fixing?'),
            icon: Icons.rule_rounded,
            value: _field,
            options: [
              for (final o in const [
                ('CHECK_IN', 'Check in time'),
                ('CHECK_OUT', 'Check out time'),
                ('STATUS', 'Attendance status'),
              ])
                PickerOption(
                  value: o.$1,
                  label: o.$2,
                  subtitle:
                      rec != null && (_ctx?.isPending(rec.id, o.$1) ?? false)
                          ? 'Already requested, waiting for review'
                          : null,
                ),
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
              label: tr('Punch (optional)'),
              icon: Icons.touch_app_rounded,
              value: _punchId,
              options: [
                PickerOption(value: 0, label: tr('Not specific')),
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
              label: tr('Correct status'),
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
                      child: Text(tr('Choose an attendance day first.'),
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
                        final e = _punchTimeError(rec, d);
                        if (e != null) _fieldErrors['value'] = e;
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
        if (!_missed && (_recTooOld || _fieldPending)) ...[
          const SizedBox(height: 14),
          _LockNote(
            _recTooOld
                ? 'Only the last ${AttendanceRules.correctionWindowDays} days can be corrected. This day is older.'
                : 'You already asked to fix this for this day. Wait for the review, or cancel it in Corrections.',
          ),
        ],
        const SizedBox(height: 14),
        TextField(
          controller: _reason,
          minLines: 3,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          style: context.tt.bodyLarge,
          decoration: InputDecoration(
              labelText: tr('Reason'),
              alignLabelWithHint: true,
              errorText: _fieldErrors['reason']),
        ),
        if (_result != null) ...[
          const SizedBox(height: 14),
          ApiBanner.result(_result!),
        ],
        const ApproverLine(module: 'ATTENDANCE_REQUEST'),
        const SizedBox(height: 18),
        GradientButton(
            label: tr('Submit request'),
            loading: _busy,
            onPressed: _busy || _blocked ? null : _submit),
      ],
    );
  }
}

class _LockNote extends StatelessWidget {
  const _LockNote(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: p.warning.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_clock_rounded, size: 18, color: p.warning),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: context.tt.bodySmall)),
        ],
      ),
    );
  }
}
