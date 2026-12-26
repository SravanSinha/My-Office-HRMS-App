import '../attendance/widgets/attendance_rules.dart';
import 'package:flutter/material.dart';

import '../../widgets/approval_stepper.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/approver_line.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/comp_off_model.dart';
import '../../services/comp_off_service.dart';

StatusKind compOffKind(String status) {
  switch (status) {
    case 'APPROVED':
      return StatusKind.success;
    case 'PENDING':
      return StatusKind.warning;
    case 'REJECTED':
      return StatusKind.danger;
    default:
      return StatusKind.neutral; // CANCELLED, EXPIRED
  }
}

/// Opens the request form. Returns the backend message on success.
Future<String?> showCompOffRequestSheet(BuildContext context) {
  return showAppSheet<String>(
    context,
    title: tr('Request comp-off'),
    subtitle: tr('For a weekly off or holiday you worked'),
    builder: (_) => const _RequestSheet(),
  );
}

// =============================================================================
// Tab inside the Leave page
// =============================================================================

class CompOffTab extends StatefulWidget {
  const CompOffTab({super.key, this.onChanged});
  final VoidCallback? onChanged;

  @override
  State<CompOffTab> createState() => _CompOffTabState();
}

class _CompOffTabState extends State<CompOffTab> {
  int _epoch = 0;
  int? _busyId;

  Future<void> _cancel(CompOffRequest r) async {
    final ok = await showConfirmDialog(
      context,
      title: tr('Cancel this request?'),
      message: tr('Your comp-off request for {0} will be withdrawn.', [Fmt.date(r.workDate)]),
      confirmLabel: tr('Cancel request'),
      cancelLabel: tr('Keep it'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busyId = r.id);
    final res = await CompOffService.instance.cancel(r.id);
    if (!mounted) return;
    setState(() => _busyId = null);
    showAppSnack(context, res.message, error: !res.ok);
    if (res.ok) {
      setState(() => _epoch++);
      widget.onChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ApiLoader<CompOffData>(
      reloadKey: _epoch,
      loader: () => CompOffService.instance.mine(),
      builder: (context, data, refresh) {
        final s = data.summary;
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
          children: [
            GlassCard(
              radius: AppRadius.xl,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.success.withValues(alpha: 0.28), p.primary.withValues(alpha: 0.10)],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('Comp-off available'), style: context.tt.bodyMedium),
                        const SizedBox(height: 4),
                        Text(tr('{0} days', [Fmt.days(s.availableDays)]), style: context.tt.displaySmall),
                        const SizedBox(height: 4),
                        Text(tr('Use it by applying leave with the "Comp Off" type.'), style: context.tt.bodySmall),
                      ],
                    ),
                  ),
                  Icon(Icons.more_time_rounded, size: 44, color: p.success.withValues(alpha: 0.85)),
                ],
              ),
            ),
            for (final e in s.expiringSoon) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.warning.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.warning.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.hourglass_bottom_rounded, color: p.warning, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tr('{0} day(s) expire on {1}', [Fmt.days(e.days), Fmt.date(e.expiresOn)]),
                        style: context.tt.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (data.requests.isEmpty)
              SizedBox(
                height: 300,
                child: EmptyState(
                  icon: Icons.more_time_rounded,
                  title: tr('No comp-off requests'),
                  message: tr('Worked on a weekly off or holiday? Tap "Request" to ask for a day off in return.'),
                ),
              )
            else
              for (var i = 0; i < data.requests.length; i++)
                FadeSlideIn(
                  delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CompOffCard(
                      request: data.requests[i],
                      busy: _busyId == data.requests[i].id,
                      onCancel: data.requests[i].canCancel ? () => _cancel(data.requests[i]) : null,
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}

class CompOffCard extends StatelessWidget {
  const CompOffCard({super.key, required this.request, this.busy = false, this.onCancel, this.showEmployee = false});
  final CompOffRequest request;
  final bool busy;
  final VoidCallback? onCancel;
  final bool showEmployee;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final r = request;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  showEmployee && r.employeeName.isNotEmpty ? r.employeeName : 'Worked on ${Fmt.date(r.workDate)}',
                  style: context.tt.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              StatusChip(status: r.status, kind: compOffKind(r.status), dense: true),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              if (showEmployee) Text(tr('Worked {0}', [Fmt.date(r.workDate)]), style: context.tt.bodySmall),
              if (r.dayType.isNotEmpty) Text(Fmt.humanize(r.dayType), style: context.tt.bodySmall),
              Text(tr('{0} day(s)', [Fmt.days(r.days)]), style: context.tt.labelMedium),
              if (r.status == 'APPROVED' && r.expiresOn != null)
                Text(tr('Expires {0}', [Fmt.date(r.expiresOn)]), style: context.tt.bodySmall!.copyWith(color: p.warning)),
              if (r.expiredDays > 0) Text(tr('{0} day(s) expired', [Fmt.days(r.expiredDays)]), style: context.tt.bodySmall!.copyWith(color: p.danger)),
            ],
          ),
          if (r.reason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(r.reason, style: context.tt.bodyMedium),
          ],
          if (r.reviewNote.isNotEmpty || r.reviewedByName != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: p.glassFill, borderRadius: BorderRadius.circular(12)),
              child: Text(
                [if (r.reviewedByName != null) 'Reviewed by ${r.reviewedByName}', if (r.reviewNote.isNotEmpty) r.reviewNote].join(' · '),
                style: context.tt.bodySmall,
              ),
            ),
          ],
          ApprovalStepper(record: r.raw),
          if (onCancel != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: busy ? null : onCancel,
                style: TextButton.styleFrom(foregroundColor: p.danger),
                icon: const Icon(Icons.undo_rounded, size: 18),
                label: Text(tr('Cancel request')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// Request sheet
// =============================================================================

class _RequestSheet extends StatefulWidget {
  const _RequestSheet();

  @override
  State<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends State<_RequestSheet> {
  final _reason = TextEditingController();
  DateTime? _date;
  bool _busy = false;
  ApiResult<dynamic>? _result;
  String? _dateError;

  /// Worked weekly offs and holidays that can still be claimed (null while loading).
  CompOffDays? _days;

  @override
  void initState() {
    super.initState();
    CompOffDays.load().then((d) {
      if (mounted) setState(() => _days = d);
    });
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_date == null) return setState(() => _dateError = 'Choose the day you worked.');
    setState(() {
      _busy = true;
      _result = null;
      _dateError = null;
    });
    final r = await CompOffService.instance.request(workDate: Fmt.ymd(_date!), reason: _reason.text);
    if (!mounted) return;
    if (r.ok) {
      DataRefresh.instance.bump();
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
    final days = _days;
    final none = days != null && !days.any;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (days == null)
          const SkeletonBox(height: 56, radius: AppRadius.md)
        else if (none)
          GlassCard(
            padding: const EdgeInsets.all(14),
            child: Text(
              tr('No worked weekly offs or holidays to claim in the last {0} days. Only days off you were present on, and not already requested, can be picked.', [AttendanceRules.compOffLookbackDays]),
              style: context.tt.bodyMedium,
            ),
          )
        else
          DateField(
            label: tr('Day you worked'),
            value: _date,
            firstDate: CompOffDays.first,
            lastDate: CompOffDays.last,
            initialPickerDate: CompOffDays.last,
            selectable: days.eligible,
            helperText: tr('Only weekly offs and holidays you were present on can be picked.'),
            errorText: _dateError,
            onChanged: (d) => setState(() {
              _date = d;
              _dateError = null;
            }),
          ),
        const SizedBox(height: 14),
        AppTextField(
          controller: _reason,
          label: tr('Reason (optional)'),
          icon: Icons.notes_rounded,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
        ),
        if (_result != null) ...[
          const SizedBox(height: 14),
          ApiBanner.result(_result!),
        ],
        const ApproverLine(module: 'COMP_OFF'),
        const SizedBox(height: 18),
        GradientButton(label: tr('Send request'), icon: Icons.send_rounded, loading: _busy, onPressed: _busy || none ? null : _send),
      ],
    );
  }
}
