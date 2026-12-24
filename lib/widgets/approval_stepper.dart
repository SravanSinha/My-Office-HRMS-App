import 'package:flutter/material.dart';

import '../models/approval_model.dart';
import 'common_widgets.dart';
import '../core/theme/app_theme.dart';

/// Shows who approved a request and who is next. Draws nothing for records
/// without a useful `approval` block.
class ApprovalStepper extends StatelessWidget {
  const ApprovalStepper({super.key, required this.record, this.padding = const EdgeInsets.only(top: 10)});

  /// The raw record (`raw` of any model) that may carry an `approval` block.
  final Map<String, dynamic> record;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final info = ApprovalInfo.of(record);
    if (info == null) return const SizedBox.shrink();
    return Padding(padding: padding, child: ApprovalSteps(info: info));
  }
}

class ApprovalSteps extends StatelessWidget {
  const ApprovalSteps({super.key, required this.info});
  final ApprovalInfo info;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final stages = info.stages;
    final headline = info.headline;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 16, color: p.primary),
              const SizedBox(width: 6),
              Text(tr('Approval'), style: context.tt.labelMedium!.copyWith(fontWeight: FontWeight.w800)),
              if (info.levels > 1) ...[
                const SizedBox(width: 6),
                Text(tr('{0} steps', [info.levels]), style: context.tt.bodySmall),
              ],
            ],
          ),
          if (stages.isNotEmpty) const SizedBox(height: 8),
          for (var i = 0; i < stages.length; i++) _StageRow(stage: stages[i], last: i == stages.length - 1),
          if (headline != null && stages.every((s) => !s.isRejected)) ...[
            const SizedBox(height: 4),
            Text(headline, style: context.tt.bodySmall!.copyWith(color: p.warning, fontWeight: FontWeight.w700)),
          ],
        ],
      ),
    );
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow({required this.stage, required this.last});
  final ApprovalStage stage;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final IconData icon;
    final Color color;
    switch (stage.state) {
      case 'APPROVED':
        icon = Icons.check_circle_rounded;
        color = p.success;
      case 'REJECTED':
        icon = Icons.cancel_rounded;
        color = p.danger;
      case 'PENDING':
        icon = Icons.hourglass_top_rounded;
        color = p.warning;
      default:
        icon = Icons.radio_button_unchecked_rounded;
        color = p.textMuted;
    }
    final who = stage.byName;
    final when = stage.at;
    final detail = [
      if (who != null) who,
      if (when != null) Fmt.dateTime(when),
    ].join(' · ');
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${stage.label}${stage.state.isEmpty || stage.state == 'NOT_REACHED' ? '' : ' · ${Fmt.humanize(stage.state)}'}',
                  style: context.tt.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                ),
                if (detail.isNotEmpty) Text(detail, style: context.tt.bodySmall),
                if (stage.note != null) Text('"${stage.note}"', style: context.tt.bodySmall!.copyWith(fontStyle: FontStyle.italic)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
