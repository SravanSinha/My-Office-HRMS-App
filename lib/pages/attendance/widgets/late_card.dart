import 'package:flutter/material.dart';

import '../../../config/api_config.dart';
import '../../../core/network/api_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../widgets/common_widgets.dart';
import '../../../widgets/rating_widgets.dart';

/// attendance/my-late/ answer (batch 63).
class LateSummary extends JsonModel {
  const LateSummary(super.raw);

  /// NONE | PER_MINUTE | COUNT_RULE
  String get mode => text('mode', 'NONE').toUpperCase();
  String get message => text('message');
  bool get countRule => mode == 'COUNT_RULE';
  int get lateMinutes => Json.intOf(raw['late_minutes']) ?? 0;
  int get overtimeMinutes => Json.intOf(raw['overtime_minutes']) ?? 0; // batch 64
  int get lateDays => Json.list(raw['days']).length;
  int get countedLateDays => Json.intOf(raw['counted_late_days']) ?? lateDays;
  int get penaltyCount => Json.intOf(raw['penalty_count']) ?? 0;
  int get freeLeft => Json.intOf(raw['free_left']) ?? 0;
  bool get nextIsPenalty => flag('next_late_is_penalty');
  bool get halfDay => text('late_penalty', 'HALF_DAY').toUpperCase() == 'HALF_DAY';
  List<DateTime> get penaltyDays => _dates('penalty_days');
  List<DateTime> get coveredDays => _dates('covered_by_overtime');

  List<DateTime> _dates(String k) => [
        for (final e in Json.list(raw[k]))
          if (Json.date(e is Map ? e['date'] ?? e['work_date'] : e) != null)
            Json.date(e is Map ? e['date'] ?? e['work_date'] : e)!,
      ];

  /// Nothing worth a card: no rule and never late.
  bool get quiet => mode == 'NONE' && lateDays == 0;
}

/// "Late marks this pay period" on the attendance screen. Draws nothing when
/// there is nothing to say or the call fails.
class LateCard extends StatefulWidget {
  const LateCard({super.key, this.reloadKey});
  final Object? reloadKey;

  @override
  State<LateCard> createState() => _LateCardState();
}

class _LateCardState extends State<LateCard> {
  LateSummary? _s;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(LateCard old) {
    super.didUpdateWidget(old);
    if (old.reloadKey != widget.reloadKey) _load();
  }

  Future<void> _load() async {
    final r = await ApiService.instance.post(ApiConfig.myLate);
    if (!mounted || !r.ok) return;
    setState(() => _s = LateSummary(Json.map(r.data)));
  }

  String _days(List<DateTime> d) => d.map((x) => Fmt.date(x)).join(', ');

  @override
  Widget build(BuildContext context) {
    final s = _s;
    if (s == null || s.quiet) return const SizedBox.shrink();
    final p = context.pal;
    final warn = s.countRule && s.nextIsPenalty;
    final tone = warn ? p.warning : p.primary;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: GlassCard(
        key: const ValueKey('late-card'),
        padding: const EdgeInsets.all(14),
        borderColor: warn ? p.warning.withValues(alpha: 0.55) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                TintIcon(icon: Icons.timer_outlined, color: tone, size: 38),
                const SizedBox(width: 12),
                Expanded(child: Text(tr('Late marks this pay period'), style: context.tt.titleSmall)),
              ],
            ),
            const SizedBox(height: 10),
            Text(s.message, style: context.tt.bodyMedium),
            if (s.lateMinutes > 0 || s.overtimeMinutes > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(spacing: 6, runSpacing: 4, children: [
                  StatusChip(
                      status: 'LATE',
                      label: tr('Late {0}', [Fmt.minutes(s.lateMinutes)]),
                      kind: StatusKind.warning,
                      dense: true),
                  StatusChip(
                      key: const ValueKey('late-overtime'),
                      status: 'OVERTIME',
                      label: tr('Overtime {0}', [Fmt.minutes(s.overtimeMinutes)]),
                      kind: StatusKind.success,
                      dense: true),
                ]),
              ),
            if (s.countRule) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  _stat(context, '${s.countedLateDays}', tr('Late days')),
                  _stat(context, '${s.penaltyCount}', s.halfDay ? tr('Half days') : tr('Absent days')),
                  _stat(context, '${s.freeLeft}', tr('Still allowed'), color: warn ? p.warning : null),
                ],
              ),
              if (warn)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    s.halfDay
                        ? tr('Your next late day will count as a half day.')
                        : tr('Your next late day will count as an absent day.'),
                    key: const ValueKey('late-warning'),
                    style: context.tt.bodySmall!.copyWith(color: p.warning, fontWeight: FontWeight.w700),
                  ),
                ),
              if (s.penaltyDays.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${s.halfDay ? tr('Half day (late)') : tr('Absent (late)')}: ${_days(s.penaltyDays)}',
                    style: context.tt.bodySmall,
                  ),
                ),
              if (s.coveredDays.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('${tr('Late cancelled by overtime')}: ${_days(s.coveredDays)}',
                      style: context.tt.bodySmall!.copyWith(color: p.success)),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stat(BuildContext context, String v, String k, {Color? color}) => Expanded(
        child: Column(
          children: [
            Text(v, style: context.tt.titleLarge!.copyWith(color: color, fontWeight: FontWeight.w800)),
            Text(k, style: context.tt.bodySmall, textAlign: TextAlign.center),
          ],
        ),
      );
}
