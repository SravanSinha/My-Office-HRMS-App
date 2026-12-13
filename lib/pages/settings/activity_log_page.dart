import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/activity_model.dart';
import '../../services/activity_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/filter_sheet.dart';

/// Activity log: the recent sign-ins, sign-outs, failed attempts and password
/// changes of the account, grouped by day, with a type and date filter.
/// The backend returns the 30 most recent events; the filter works on those.
class SignInActivityPage extends StatefulWidget {
  const SignInActivityPage({super.key});

  @override
  State<SignInActivityPage> createState() => _SignInActivityPageState();
}

class _SignInActivityPageState extends State<SignInActivityPage> {
  FilterValue _filter = const FilterValue();

  static const _typeGroup = FilterGroup(
    key: 'action',
    title: 'Type',
    options: [
      PickerOption(value: 'LOGIN', label: 'Successful sign-in'),
      PickerOption(value: 'LOGIN_FAILED', label: 'Failed sign-in'),
      PickerOption(value: 'LOGOUT', label: 'Signed out'),
      PickerOption(value: 'PASSWORD_CHANGE', label: 'Password changed'),
    ],
  );

  static String _dayLabel(DateTime? d) {
    if (d == null) return tr('Earlier');
    final now = DateTime.now();
    final diff = DateUtils.dateOnly(now).difference(DateUtils.dateOnly(d)).inDays;
    if (diff == 0) return tr('Today');
    if (diff == 1) return tr('Yesterday');
    return '${tr(Fmt.weekdayShort(d))}, ${Fmt.date(d)}';
  }

  Future<void> _openFilter() async {
    final v = await showFilterSheet(context, groups: const [_typeGroup], initial: _filter);
    if (v != null && mounted) setState(() => _filter = v);
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Activity log',
      subtitle: 'Sign-ins and changes to your account',
      actions: [FilterAction(count: _filter.count, onTap: _openFilter)],
      child: ApiLoader<List<SignInEvent>>(
        loader: () => ActivityService.instance.recent(),
        builder: (context, events, refresh) {
          final p = context.pal;
          if (events.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(
                  height: 380,
                  child: EmptyState(
                    icon: Icons.fact_check_outlined,
                    title: 'No activity recorded',
                    message: 'Sign-ins to your account will be listed here.',
                  ),
                ),
              ],
            );
          }
          final lastSuccess = events.where((e) => e.action == 'LOGIN').firstOrNull;
          final failed = events.where((e) => e.failed).length;
          final shown = events.where((e) {
            final a = _filter['action'];
            return (a == null || e.action == a) && _filter.matchesDate(e.at);
          }).toList();

          final groups = <String, List<SignInEvent>>{};
          for (final e in shown) {
            groups.putIfAbsent(_dayLabel(e.at), () => []).add(e);
          }

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _SummaryTile(
                      icon: Icons.verified_user_outlined,
                      color: p.success,
                      title: lastSuccess?.at == null ? '—' : _dayLabel(lastSuccess!.at),
                      subtitle: lastSuccess?.at == null ? tr('Last sign-in') : '${tr('Last sign-in')} · ${Fmt.time(lastSuccess!.at)}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SummaryTile(
                      icon: failed == 0 ? Icons.gpp_good_outlined : Icons.gpp_maybe_outlined,
                      color: failed == 0 ? p.success : p.danger,
                      title: failed == 0 ? tr('None') : '$failed',
                      subtitle: tr('Failed attempts'),
                    ),
                  ),
                ],
              ),
              if (lastSuccess != null && lastSuccess.device.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('${tr('Last device')}: ${lastSuccess.device}', style: context.tt.bodySmall),
              ],
              if (_filter.count > 0) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: Text('${shown.length} ${tr('of')} ${events.length} ${tr('events')}', style: context.tt.titleSmall)),
                    TextButton(onPressed: () => setState(() => _filter = const FilterValue()), child: Text(tr('Clear filters'))),
                  ],
                ),
              ],
              if (shown.isEmpty)
                const SizedBox(
                  height: 260,
                  child: EmptyState(icon: Icons.filter_alt_off_outlined, title: 'Nothing matches', message: 'Try another date or type.'),
                ),
              for (final entry in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.key.toUpperCase(),
                          style: context.tt.labelMedium?.copyWith(color: p.textMuted, letterSpacing: 1.0, fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text('${entry.value.length}', style: context.tt.labelMedium?.copyWith(color: p.textMuted)),
                    ],
                  ),
                ),
                GlassCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < entry.value.length; i++) ...[
                        if (i > 0) Divider(height: 1, indent: 62, color: p.hairline),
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
                  tr('Showing your 30 most recent events. If you see access you do not recognise, change your password and tell your administrator.'),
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

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({required this.icon, required this.color, required this.title, required this.subtitle});
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall!.copyWith(fontWeight: FontWeight.w800)),
                Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event});
  final SignInEvent event;

  (String, IconData, Color) _look(AppPalette p) {
    switch (event.action) {
      case 'LOGIN':
        return (tr('Signed in'), Icons.login_rounded, p.success);
      case 'LOGIN_FAILED':
        return (tr('Failed sign-in'), Icons.block_rounded, p.danger);
      case 'LOGOUT':
        return (tr('Signed out'), Icons.logout_rounded, p.textMuted);
      case 'PASSWORD_CHANGE':
        return (tr('Password changed'), Icons.key_rounded, p.warning);
      default:
        return (event.label, Icons.history_rounded, p.info);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final e = event;
    final (title, icon, color) = _look(p);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.tt.titleSmall!.copyWith(color: e.failed ? p.danger : p.textPrimary)),
                const SizedBox(height: 2),
                Text(
                  e.device.isEmpty ? tr('Device not recorded') : e.device,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.bodySmall,
                ),
                if (e.ip.isNotEmpty) Text('IP ${e.ip}', style: context.tt.labelSmall!.copyWith(color: p.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(e.at == null ? '' : Fmt.time(e.at), style: context.tt.labelMedium!.copyWith(color: p.textSecondary, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
