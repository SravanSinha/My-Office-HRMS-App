import 'package:flutter/material.dart';

import '../../widgets/common_widgets.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../models/shift_model.dart';
import '../../models/shift_swap_model.dart';
import '../../services/shift_service.dart';
import 'shift_swaps_page.dart';

/// "My shifts": the current shift in detail, plus upcoming and past assignments.
class MyShiftsPage extends StatefulWidget {
  const MyShiftsPage({super.key});

  @override
  State<MyShiftsPage> createState() => _MyShiftsPageState();
}

class _MyShiftsPageState extends State<MyShiftsPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'My shifts',
      subtitle: 'Timings and grace periods',
      actions: [
        AppIconButton(
          icon: Icons.swap_horiz_rounded,
          tooltip: 'Shift swaps',
          onTap: () => pushPage(context, const ShiftSwapsPage()),
        ),
      ],
      // History needs include_inactive, so everything is loaded in one call.
      child: ApiLoader<MyShifts>(
        loader: () => ShiftService.instance.myShifts(includeInactive: true),
        builder: (context, data, refresh) {
          final upcoming = data.upcoming;
          final history = data.history;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              SegmentTabs(
                labels: ['Current', 'Upcoming (${upcoming.length})', 'History (${history.length})'],
                index: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 16),
              if (_tab == 0) ...[
                _currentTab(context, data),
                ..._swapsSection(context, data.upcomingSwaps),
                const SizedBox(height: 14),
                _swapEntry(context),
              ],
              if (_tab == 1) ..._swapsSection(context, data.upcomingSwaps),
              if (_tab == 1) ..._list(context, upcoming, Icons.update_rounded, 'No upcoming shifts', 'No future shift change is scheduled.'),
              if (_tab == 2) ..._list(context, history, Icons.history_rounded, 'No past shifts', 'Your earlier shifts will show up here.'),
            ],
          );
        },
      ),
    );
  }

  // -------------------------------------------------------------------- swaps

  /// Approved one-day swaps from today on.
  List<Widget> _swapsSection(BuildContext context, List<UpcomingSwap> swaps) {
    if (swaps.isEmpty) return const [];
    final p = context.pal;
    return [
      const SectionHeader(title: 'Upcoming swaps'),
      for (final s in swaps)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            onTap: () => pushPage(context, const ShiftSwapsPage()),
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: p.success.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
                  child: Icon(Icons.swap_horiz_rounded, color: p.success),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s.swapDate == null ? '' : '${Fmt.weekdayShort(s.swapDate!)}, ${Fmt.date(s.swapDate)}'}',
                        style: context.tt.titleSmall,
                      ),
                      Text(
                        'Swapped with ${s.withEmployee.name}: ${s.shift.name} (${s.shift.timeRange})',
                        style: context.tt.bodySmall,
                      ),
                    ],
                  ),
                ),
                const StatusChip(status: 'APPROVED', label: 'Approved', kind: StatusKind.success, dense: true),
              ],
            ),
          ),
        ),
    ];
  }

  Widget _swapEntry(BuildContext context) {
    return SoftButton(
      label: 'Swap a shift with a colleague',
      icon: Icons.swap_horiz_rounded,
      onPressed: () => pushPage(context, const ShiftSwapsPage()),
    );
  }

  // ------------------------------------------------------------------ current

  Widget _currentTab(BuildContext context, MyShifts data) {
    final c = data.current;
    if (c == null) {
      return FadeSlideIn(
        child: const GlassCard(
          child: EmptyState(
            icon: Icons.schedule_rounded,
            title: 'No active shift',
            message: 'You do not have a shift assigned for today. Contact HR if this looks wrong.',
          ),
        ),
      );
    }
    final p = context.pal;
    final length = c.length;
    return FadeSlideIn(
      child: GlassCard(
        radius: AppRadius.xl,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.primary.withValues(alpha: 0.22), p.accent.withValues(alpha: 0.10)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(15)),
                  child: Icon(Icons.schedule_rounded, color: p.primary),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(c.shiftName, style: context.tt.titleLarge, maxLines: 2, overflow: TextOverflow.ellipsis)),
              ],
            ),
            const SizedBox(height: 16),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(c.timeRange, style: context.tt.displaySmall),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                const StatusChip(status: 'ACTIVE', label: 'Current', kind: StatusKind.success),
                if (c.crossesMidnight) const StatusChip(status: 'OVERNIGHT', label: 'Overnight', kind: StatusKind.accent),
                if (length != null) StatusChip(status: 'LENGTH', label: Fmt.minutes(length.inMinutes), kind: StatusKind.info),
              ],
            ),
            if (c.crossesMidnight) ...[
              const SizedBox(height: 10),
              Text('This shift ends the next day. You check out after midnight.', style: context.tt.bodySmall),
            ],
            const SizedBox(height: 14),
            Divider(color: p.glassBorder, height: 1),
            InfoRow(label: 'Effective from', value: Fmt.date(c.effectiveFrom), icon: Icons.play_circle_outline_rounded),
            InfoRow(
              label: 'Until',
              value: c.effectiveTo == null ? 'No end date' : Fmt.date(c.effectiveTo),
              icon: Icons.flag_rounded,
            ),
            const SizedBox(height: 6),
            _grace(context, Icons.login_rounded, p.warning, '${c.lateGraceMinutes} min', 'grace before you are marked late'),
            const SizedBox(height: 10),
            _grace(context, Icons.logout_rounded, p.info, '${c.earlyDepartureGraceMinutes} min', 'grace for leaving early'),
          ],
        ),
      ),
    );
  }

  Widget _grace(BuildContext context, IconData icon, Color color, String value, String text) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: value, style: context.tt.titleSmall),
                TextSpan(text: '  $text', style: context.tt.bodySmall),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------------------------- list

  List<Widget> _list(BuildContext context, List<ShiftAssignment> items, IconData icon, String title, String message) {
    if (items.isEmpty) {
      return [FadeSlideIn(child: EmptyState(icon: icon, title: title, message: message))];
    }
    return [
      for (var i = 0; i < items.length; i++)
        FadeSlideIn(
          delay: Duration(milliseconds: 40 * (i > 8 ? 8 : i)),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ShiftCard(a: items[i]),
          ),
        ),
    ];
  }
}

class _ShiftCard extends StatelessWidget {
  const _ShiftCard({required this.a});
  final ShiftAssignment a;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (label, kind) = a.isCurrent
        ? ('Current', StatusKind.success)
        : (a.isFuture ? ('Upcoming', StatusKind.info) : ('Past', StatusKind.neutral));
    final period = '${Fmt.date(a.effectiveFrom)} – ${a.effectiveTo == null ? 'No end date' : Fmt.date(a.effectiveTo)}';
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(a.shiftName, style: context.tt.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              StatusChip(status: label, label: label, kind: kind, dense: true),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 16, color: p.primary),
              const SizedBox(width: 6),
              Text(a.timeRange, style: context.tt.titleSmall),
              if (a.crossesMidnight) ...[
                const SizedBox(width: 8),
                const StatusChip(status: 'OVERNIGHT', label: 'Overnight', kind: StatusKind.accent, dense: true),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.event_rounded, size: 16, color: p.textMuted),
              const SizedBox(width: 6),
              Expanded(child: Text(period, style: context.tt.bodySmall)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Late grace ${a.lateGraceMinutes} min · Early departure grace ${a.earlyDepartureGraceMinutes} min',
            style: context.tt.bodySmall,
          ),
        ],
      ),
    );
  }
}
