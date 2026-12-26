import 'package:flutter/material.dart';

import '../../../core/navigation.dart';
import '../../../core/network/api_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/attendance_model.dart';
import '../../../services/attendance_service.dart';
import '../../../widgets/brand.dart';
import '../../../widgets/common_widgets.dart';
import 'late_card.dart';
import 'attendance_common.dart';

// =============================================================================
// Punch tab
// =============================================================================

class PunchTab extends StatefulWidget {
  const PunchTab({super.key, required this.punchSheet});

  /// The punch sheet of the page (the dev page brings its own).
  final WidgetBuilder punchSheet;

  @override
  State<PunchTab> createState() => _PunchTabState();
}

class _PunchTabState extends State<PunchTab> {
  int _epoch = 0;

  Future<ApiResult<List<AttendanceRecord>>> _load() =>
      AttendanceService.instance
          .myAttendance(workDate: Fmt.ymd(DateTime.now()));

  Future<void> _punch(String label) async {
    final msg = await showAppSheet<String>(
      context,
      title: label,
      subtitle: tr('Location and a selfie are captured for verification'),
      builder: widget.punchSheet,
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
      title: tr('Face check'),
      subtitle: tr('Pre-check only. Nothing is recorded.'),
      builder: (_) => const FaceTestSheet(),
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
                            ScanFaceIcon(size: 58, color: p.onPrimary),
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
                        if (rec != null) StatusChip(status: rec.status),
                        if (rec != null && rec.markedByHr)
                          StatusChip(
                              key: const ValueKey('marked-by-hr'),
                              status: 'MANUAL',
                              label: tr('Marked by HR'),
                              kind: StatusKind.info),
                        if (rec == null)
                          StatusChip(
                              status: 'PENDING', label: tr('Not punched today')),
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
            LateCard(reloadKey: _epoch),
            if (rec != null && rec.punches.isNotEmpty) ...[
              SectionHeader(title: tr("Today's punches")),
              for (final pu in rec.punches) PunchTile(punch: pu),
            ],
            SectionHeader(title: tr('Face check')),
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
                        tr('Test your face match before punching to avoid a failed attempt.'),
                        style: context.tt.bodyMedium),
                  ),
                  const SizedBox(width: 10),
                  SoftButton(
                      label: tr('Test'),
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
