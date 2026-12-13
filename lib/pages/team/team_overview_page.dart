import 'package:flutter/material.dart';

import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../config/api_config.dart';
import '../../models/team_model.dart';
import '../../services/team_service.dart';

/// The people who report to me, with today's attendance.
class MyTeamPage extends StatefulWidget {
  const MyTeamPage({super.key});

  @override
  State<MyTeamPage> createState() => _MyTeamPageState();
}

class _MyTeamPageState extends State<MyTeamPage> {
  final _search = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  (String, StatusKind) _today(TeamMember m) {
    if (m.onLeave) return ('On leave', StatusKind.info);
    final s = m.attendanceStatus;
    if (s == null) return ('Not in yet', StatusKind.neutral);
    final r = StatusChip.resolve(s);
    return (r.$1, r.$2);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageScaffold(
      title: 'My team',
      subtitle: 'People who report to you',
      child: ApiLoader<TeamData>(
        loader: () => TeamService.instance.myTeam(),
        builder: (context, data, refresh) {
          final q = _q.trim().toLowerCase();
          final shown = data.members.where((m) => q.isEmpty || m.name.toLowerCase().contains(q) || m.code.toLowerCase().contains(q)).toList();
          final present = data.members.where((m) => !m.onLeave && (m.attendanceStatus ?? '').toUpperCase() == 'PRESENT').length;
          final onLeave = data.members.where((m) => m.onLeave).length;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              if (data.members.isEmpty)
                SizedBox(
                  height: 340,
                  child: EmptyState(
                    icon: Icons.groups_rounded,
                    title: data.enabled ? 'No one reports to you' : 'Manager access is off',
                    message: data.enabled
                        ? 'People who report to you appear here.'
                        : 'Your organization has switched off reporting-manager approvals.',
                  ),
                )
              else ...[
                GlassCard(
                  child: Row(
                    children: [
                      _Stat(label: 'In team', value: '${data.members.length}', color: p.primary),
                      _Stat(label: 'Present', value: '$present', color: p.success),
                      _Stat(label: 'On leave', value: '$onLeave', color: p.info),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    data.reach == 'ALL_LEVELS' ? 'Includes everyone below you.' : 'Your direct reports.',
                    style: context.tt.bodySmall,
                  ),
                ),
                if (data.members.length > 6)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppTextField(
                      controller: _search,
                      label: 'Search by name or code',
                      icon: Icons.search_rounded,
                      onChanged: (v) => setState(() => _q = v),
                    ),
                  ),
                for (final m in shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          AppAvatar(name: m.name, imageUrl: ApiConfig.mediaUrl(m.photo), size: 46),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.name, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                                Text(
                                  [m.designation, m.department].where((e) => e.isNotEmpty).join(' · '),
                                  style: context.tt.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (!m.isDirect) Text('Reports through someone else', style: context.tt.labelSmall),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Builder(builder: (context) {
                            final t = _today(m);
                            return StatusChip(status: t.$1, label: t.$1, kind: t.$2, dense: true);
                          }),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: context.tt.headlineSmall!.copyWith(color: color)),
          Text(label, style: context.tt.bodySmall),
        ],
      ),
    );
  }
}
