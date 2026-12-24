import 'package:flutter/material.dart';

import '../../widgets/approval_stepper.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/form_widgets.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../models/optional_holiday_model.dart';
import '../../services/optional_holiday_service.dart';

StatusKind optionalKind(String? status) {
  switch (status) {
    case 'APPROVED':
      return StatusKind.success;
    case 'PENDING':
      return StatusKind.warning;
    case 'REJECTED':
      return StatusKind.danger;
    default:
      return StatusKind.neutral;
  }
}

/// Optional (floating) holidays: pick from the list, within the yearly quota.
class OptionalHolidaysPage extends StatefulWidget {
  const OptionalHolidaysPage({super.key, this.embedded = false});

  /// Inside the Holidays page: no page header of its own.
  final bool embedded;

  @override
  State<OptionalHolidaysPage> createState() => _OptionalHolidaysPageState();
}

class _OptionalHolidaysPageState extends State<OptionalHolidaysPage> {
  int _tab = 0; // 0 = available, 1 = my requests
  late int _year = DateTime.now().year;
  int _epoch = 0;
  int? _busyId;

  Future<void> _request(OptionalHoliday h) async {
    final note = await askNote(
      context,
      title: tr('Take {0} off?', [h.name]),
      subtitle: Fmt.date(h.day),
      label: tr('Reason (optional)'),
      confirm: 'Request',
    );
    if (note == null || !mounted) return;
    setState(() => _busyId = h.holidayId);
    final r = await OptionalHolidayService.instance.request(holidayId: h.holidayId, reason: note);
    if (!mounted) return;
    setState(() => _busyId = null);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  Future<void> _cancel({required int requestId, required String name, required int busyKey}) async {
    final ok = await showConfirmDialog(
      context,
      title: tr('Cancel this request?'),
      message: tr('Your request for {0} will be cancelled.', [name]),
      confirmLabel: tr('Cancel request'),
      cancelLabel: tr('Keep it'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busyId = busyKey);
    final r = await OptionalHolidayService.instance.cancel(requestId);
    if (!mounted) return;
    setState(() => _busyId = null);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().year;
    final body = Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SegmentTabs(
              labels: const ['Available', 'My requests'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          FilterChipsRow<int>(
            options: [for (final y in [now, now + 1]) PickerOption(value: y, label: '$y')],
            selected: _year,
            onSelected: (y) => setState(() => _year = y),
          ),
          const SizedBox(height: 10),
          Expanded(child: _tab == 0 ? _available() : _mine()),
        ],
      );
    if (widget.embedded) return body;
    return PageScaffold(
      title: tr('Optional holidays'),
      child: body,
    );
  }

  Widget _available() {
    final p = context.pal;
    return ApiLoader<OptionalAvailable>(
      reloadKey: '$_year-$_epoch',
      loader: () => OptionalHolidayService.instance.available(_year),
      builder: (context, data, refresh) {
        final q = data.quota;
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
          children: [
            GlassCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('Your quota for {0}', [_year]), style: context.tt.bodyMedium),
                        const SizedBox(height: 4),
                        Text(tr('{0} left', [q.left]), style: context.tt.headlineSmall),
                        Text(tr('{0} of {1} used', [q.used, q.allowed]), style: context.tt.bodySmall),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 120,
                    child: AppProgress(value: q.allowed <= 0 ? 0 : q.used / q.allowed, color: p.primary, height: 9),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (data.holidays.isEmpty)
              SizedBox(
                height: 280,
                child: EmptyState(
                  icon: Icons.celebration_outlined,
                  title: tr('No optional holidays'),
                  message: tr('Your organization has not listed optional holidays for this year.'),
                ),
              )
            else
              for (var i = 0; i < data.holidays.length; i++)
                FadeSlideIn(
                  delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _HolidayCard(
                      holiday: data.holidays[i],
                      quotaLeft: q.left,
                      busy: _busyId == data.holidays[i].holidayId,
                      onRequest: () => _request(data.holidays[i]),
                      onCancel: data.holidays[i].requestId == null
                          ? null
                          : () => _cancel(
                                requestId: data.holidays[i].requestId!,
                                name: data.holidays[i].name,
                                busyKey: data.holidays[i].holidayId,
                              ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  Widget _mine() {
    return ApiLoader<List<OptionalRequest>>(
      reloadKey: '$_year-$_epoch',
      loader: () => OptionalHolidayService.instance.mine(_year),
      builder: (context, list, refresh) {
        if (list.isEmpty) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: 320,
                child: EmptyState(
                  icon: Icons.event_busy_outlined,
                  title: tr('No requests yet'),
                  message: tr('Pick a holiday from the "Available" tab.'),
                ),
              ),
            ],
          );
        }
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
          children: [
            for (final r in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OptionalRequestCard(
                  request: r,
                  busy: _busyId == -r.id,
                  onCancel: r.canCancel ? () => _cancel(requestId: r.id, name: r.holidayName, busyKey: -r.id) : null,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.date});
  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      width: 50,
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(color: p.accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          Text('${date?.day ?? ''}', style: context.tt.titleMedium),
          Text(date == null ? '' : Fmt.monthShort(date!.month), style: context.tt.labelSmall),
        ],
      ),
    );
  }
}

class _HolidayCard extends StatelessWidget {
  const _HolidayCard({
    required this.holiday,
    required this.quotaLeft,
    required this.busy,
    required this.onRequest,
    required this.onCancel,
  });
  final OptionalHoliday holiday;
  final int quotaLeft;
  final bool busy;
  final VoidCallback onRequest;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final h = holiday;
    final past = h.day != null && h.day!.isBefore(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day));
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          _DateBadge(date: h.day),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(h.name, style: context.tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                Text(
                  [if (h.day != null) Fmt.weekdayShort(h.day!), if (h.holidayType.isNotEmpty) Fmt.humanize(h.holidayType)].join(' · '),
                  style: context.tt.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (h.requested)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                StatusChip(status: h.requestStatus!, kind: optionalKind(h.requestStatus), dense: true),
                if (onCancel != null && h.requestStatus != 'REJECTED' && !past)
                  GestureDetector(
                    onTap: busy ? null : onCancel,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(tr('Cancel'), style: context.tt.labelMedium!.copyWith(color: p.danger)),
                    ),
                  ),
              ],
            )
          else if (!past)
            SizedBox(
              width: 104,
              child: GradientButton(
                label: tr('Request'),
                height: 40,
                fontSize: 13,
                horizontalPadding: 10,
                loading: busy,
                onPressed: busy || quotaLeft <= 0 ? null : onRequest,
              ),
            ),
        ],
      ),
    );
  }
}

class OptionalRequestCard extends StatelessWidget {
  const OptionalRequestCard({super.key, required this.request, this.busy = false, this.onCancel, this.showEmployee = false});
  final OptionalRequest request;
  final bool busy;
  final VoidCallback? onCancel;
  final bool showEmployee;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final r = request;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _DateBadge(date: r.holidayDate),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.holidayName, style: context.tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    Text(
                      showEmployee && r.employeeName.isNotEmpty ? r.employeeName : Fmt.date(r.holidayDate),
                      style: context.tt.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusChip(status: r.status, kind: optionalKind(r.status), dense: true),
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
