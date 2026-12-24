
import 'package:flutter/material.dart';

import '../../../core/navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/attendance_model.dart';
import '../../../services/attendance_service.dart';
import '../../../widgets/common_widgets.dart';
import '../../../widgets/filter_sheet.dart';
import 'attendance_common.dart';

// =============================================================================
// Corrections tab + form
// =============================================================================
class CorrectionsTab extends StatefulWidget {
  const CorrectionsTab({super.key});

  @override
  State<CorrectionsTab> createState() => _CorrectionsTabState();
}

class _CorrectionsTabState extends State<CorrectionsTab> {
  FilterValue _filter = const FilterValue();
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

  static final _statusGroup = FilterGroup(
    key: 'status',
    title: tr('Status'),
    options: [
      PickerOption(value: 'PENDING', label: tr('Pending')),
      PickerOption(value: 'APPLIED', label: tr('Applied')),
      PickerOption(value: 'APPROVED', label: tr('Approved')),
      PickerOption(value: 'REJECTED', label: tr('Rejected')),
    ],
  );

  Future<void> _openFilter() async {
    final v = await showFilterSheet(context, groups: [_statusGroup], initial: _filter);
    if (v != null && mounted) setState(() => _filter = v);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _filter.count == 0 ? tr('All requests') : '${tr('Filtered')} · ${_filter.count}',
                  style: context.tt.titleSmall,
                ),
              ),
              FilterAction(count: _filter.count, onTap: _openFilter),
            ],
          ),
        ),
        Expanded(
          child: ApiLoader<List<AttendanceCorrection>>(
            reloadKey: '${_filter['status']}|$_epoch',
            loader: () => AttendanceService.instance.corrections(status: _filter['status']),
            builder: (context, all, refresh) {
              final list = all.where((c) => _filter.matchesDate(c.workDate ?? c.createdAt)).toList();
              if (list.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: 360,
                      child: EmptyState(
                        icon: Icons.edit_calendar_rounded,
                        title: tr('No correction requests'),
                        message:
                        tr('Missed a punch? Tap "New request" to ask for a fix.'),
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
                      child: CorrectionCard(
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

