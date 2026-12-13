
import 'package:flutter/material.dart';

import '../../../core/navigation.dart';
import '../../../models/attendance_model.dart';
import '../../../services/attendance_service.dart';
import '../../../widgets/common_widgets.dart';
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

