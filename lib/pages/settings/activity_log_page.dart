import 'package:flutter/material.dart';

import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../models/activity_model.dart';
import '../../services/activity_service.dart';

/// Login activity: the recent access history of the account, grouped by day.
class SignInActivityPage extends StatelessWidget {
  const SignInActivityPage({super.key});

  static String _dayLabel(DateTime? d) {
    if (d == null) return 'Earlier';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return Fmt.date(d);
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Login activity',
      subtitle: 'Recent access to your account',
      child: ApiLoader<List<SignInEvent>>(
        loader: () => ActivityService.instance.recent(),
        builder: (context, events, refresh) {
          if (events.isEmpty) {
            return const EmptyState(
              icon: Icons.fact_check_outlined,
              title: 'No activity recorded',
              message: 'Sign-ins to your account will be listed here.',
            );
          }
          final p = context.pal;
          final lastSuccess = events.where((e) => e.action == 'LOGIN').firstOrNull;
          final failed = events.where((e) => e.failed).length;

          // Group by calendar day, keeping the newest-first order.
          final groups = <String, List<SignInEvent>>{};
          for (final e in events) {
            groups.putIfAbsent(_dayLabel(e.at), () => []).add(e);
          }

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InfoRow(
                      label: 'Last successful sign-in',
                      value: lastSuccess == null ? null : Fmt.dateTime(lastSuccess.at),
                      icon: Icons.verified_user_outlined,
                    ),
                    if (lastSuccess != null && lastSuccess.device.isNotEmpty)
                      InfoRow(label: 'Device', value: lastSuccess.device, icon: Icons.devices_rounded),
                    InfoRow(
                      label: 'Failed attempts',
                      value: failed == 0 ? 'None in the last ${events.length} events' : '$failed in the last ${events.length} events',
                      icon: Icons.gpp_maybe_outlined,
                      valueColor: failed == 0 ? p.success : p.danger,
                    ),
                  ],
                ),
              ),
              for (final entry in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
                  child: Text(
                    entry.key.toUpperCase(),
                    style: context.tt.labelMedium?.copyWith(color: p.textMuted, letterSpacing: 1.1, fontWeight: FontWeight.w800),
                  ),
                ),
                GlassCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < entry.value.length; i++) ...[
                        if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: p.glassBorder),
                        _EventRow(event: entry.value[i]),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Showing the 30 most recent events. If you see access you do not recognise, report it to your administrator.',
                  style: context.tt.bodySmall,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event});
  final SignInEvent event;

  (String, StatusKind) _result() {
    switch (event.action) {
      case 'LOGIN':
        return ('Successful', StatusKind.success);
      case 'LOGIN_FAILED':
        return ('Failed', StatusKind.danger);
      case 'LOGOUT':
        return ('Signed out', StatusKind.neutral);
      case 'PASSWORD_CHANGE':
        return ('Password changed', StatusKind.warning);
      default:
        return (event.label, StatusKind.neutral);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = event;
    final (resultLabel, kind) = _result();
    final details = [if (e.device.isNotEmpty) e.device, if (e.ip.isNotEmpty) 'IP ${e.ip}'].join('  ·  ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.label, style: context.tt.titleSmall),
                const SizedBox(height: 3),
                Text(details.isEmpty ? 'Device not recorded' : details, style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusChip(status: e.action, label: resultLabel, kind: kind, dense: true),
              const SizedBox(height: 5),
              Text(e.at == null ? '' : Fmt.time(e.at), style: context.tt.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}
