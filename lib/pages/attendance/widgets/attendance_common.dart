import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_service.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/attendance_model.dart';
import '../../../services/attendance_service.dart';
import '../../../widgets/approval_stepper.dart';
import '../../../widgets/common_widgets.dart';

// Shared by the normal and the dev attendance page.

/// Opens the live front camera (no gallery) and returns the image path.
/// Shows the camera "why" sheet first when permission is not granted yet.
Future<String?> captureSelfie([BuildContext? context]) async {
  if (context != null &&
      !await PermissionService.instance.ensure(context, AppPermission.camera))
    return null;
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

class LocationException implements Exception {
  const LocationException(this.message, {this.openSettings = false});
  final String message;
  final bool openSettings;
}

String formatCorrectionValue(String field, String? value) {
  if (value == null) return '—';
  if (field.toUpperCase() == 'STATUS') return Fmt.humanize(value);
  final d = DateTime.tryParse(value);
  return d == null ? value : Fmt.dateTime(d.toLocal());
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

class FaceTestSheet extends StatefulWidget {
  const FaceTestSheet();

  @override
  State<FaceTestSheet> createState() => _FaceTestSheetState();
}

class _FaceTestSheetState extends State<FaceTestSheet> {
  bool _busy = false;
  String? _path;
  ApiResult<FaceResult>? _result;

  Future<void> _run() async {
    final path = await captureSelfie(context);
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
                tr('Similarity {0}', [r.data!.similarity!.toStringAsFixed(3)]),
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

class CorrectionCard extends StatelessWidget {
  const CorrectionCard(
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
                  '${c.isMissedDay ? tr('Missed day') : Fmt.humanize(c.fieldName)} · ${c.workDate == null ? c.workDateText : Fmt.date(c.workDate)}',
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
          if (c.isMissedDay)
            // One request: the in and out times asked for, side by side.
            Row(
              key: ValueKey('missed-day-${c.id}'),
              children: [
                Expanded(
                    child: _valueBox(
                        context, tr('In'), _hm(c.newValue), p.primary)),
                const SizedBox(width: 10),
                Expanded(
                    child: _valueBox(
                        context, tr('Out'), _hm(c.pair!.newValue), p.primary)),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                    child: _valueBox(
                        context,
                        'Current',
                        formatCorrectionValue(c.fieldName, c.oldValue),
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
                        formatCorrectionValue(c.fieldName, c.newValue),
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
              child: Text(tr('Review note: {0}', [c.reviewNote]),
                  style: context.tt.bodySmall),
            ),
          ],
          ApprovalStepper(record: c.raw),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                  child: Text(tr('Requested {0}', [Fmt.dateTime(c.createdAt)]),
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
                  label: Text(tr('Withdraw')),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _hm(String? v) {
    final d = v == null ? null : DateTime.tryParse(v);
    return d == null ? (v ?? '—') : Fmt.time(d.toLocal());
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

/// Month summary: progress ring ("18 / 22 Days Present") and three counters.
class MonthSummary extends StatelessWidget {
  const MonthSummary(
      {required this.present,
      required this.half,
      required this.absent,
      required this.total});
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
                    painter: AttendanceRingPainter(
                      progress: v,
                      track: p.primary.withValues(alpha: 0.12),
                      colors: [p.accent, p.secondary, p.primary],
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.event_available_rounded,
                        size: 26, color: p.accent),
                    const SizedBox(height: 4),
                    Text('$present / $total', style: context.tt.headlineSmall),
                    Text(tr('Days Present'), style: context.tt.bodySmall),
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

class AttendanceRingPainter extends CustomPainter {
  const AttendanceRingPainter(
      {required this.progress, required this.track, required this.colors});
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
  bool shouldRepaint(AttendanceRingPainter old) =>
      old.progress != progress || old.track != track;
}

/// Batch 59: "Marked by HR" tag with HR's note, for MANUAL / BULK days.
class MarkedByHrNote extends StatelessWidget {
  const MarkedByHrNote({super.key, required this.record});
  final AttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Wrap(
      key: const ValueKey('marked-by-hr'),
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StatusChip(
            status: 'MANUAL',
            label: tr('Marked by HR'),
            kind: StatusKind.info,
            dense: true),
        if (record.manualNote.isNotEmpty)
          Text(record.manualNote,
              style: context.tt.bodySmall!.copyWith(color: p.textMuted)),
      ],
    );
  }
}
