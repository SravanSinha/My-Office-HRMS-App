import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../models/visitor_model.dart';
import '../../services/visitor_service.dart';

/// Visitors who came to meet me (I am the host).
class MyVisitorsPage extends StatefulWidget {
  const MyVisitorsPage({super.key});

  @override
  State<MyVisitorsPage> createState() => _MyVisitorsPageState();
}

class _MyVisitorsPageState extends State<MyVisitorsPage> {
  String _range = '30';

  (String, String) _dates() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (_range) {
      case 'today':
        return (Fmt.ymd(today), Fmt.ymd(today));
      case '7':
        return (Fmt.ymd(today.subtract(const Duration(days: 6))), Fmt.ymd(today));
      case 'month':
        return (Fmt.ymd(DateTime(now.year, now.month)), Fmt.ymd(today));
      default:
        return (Fmt.ymd(today.subtract(const Duration(days: 29))), Fmt.ymd(today));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'My visitors',
      subtitle: 'Visitors you are hosting',
      child: Column(
        children: [
          FilterChipsRow<String>(
            selected: _range,
            onSelected: (v) => setState(() => _range = v),
            options: const [
              PickerOption(value: 'today', label: 'Today'),
              PickerOption(value: '7', label: 'Last 7 days'),
              PickerOption(value: '30', label: 'Last 30 days'),
              PickerOption(value: 'month', label: 'This month'),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ApiLoader<List<MyVisit>>(
              reloadKey: _range,
              loader: () {
                final (from, to) = _dates();
                return VisitorService.instance.myVisitors(fromDate: from, toDate: to);
              },
              builder: (context, list, refresh) {
                if (list.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      EmptyState(
                        icon: Icons.how_to_reg_rounded,
                        title: 'No visitors',
                        message: 'Visitors the front desk checks in under your name will show up here.',
                      ),
                    ],
                  );
                }
                final sorted = [...list]
                  ..sort((a, b) => (b.checkInAt ?? DateTime(2000)).compareTo(a.checkInAt ?? DateTime(2000)));
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                      child: Text('${sorted.length} ${sorted.length == 1 ? 'visit' : 'visits'}', style: context.tt.labelMedium),
                    ),
                    for (var i = 0; i < sorted.length; i++)
                      FadeSlideIn(
                        delay: Duration(milliseconds: 40 * (i > 8 ? 8 : i)),
                        child: Padding(padding: const EdgeInsets.only(bottom: 12), child: _VisitCard(visit: sorted[i])),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({required this.visit});
  final MyVisit visit;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final v = visit;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.person_pin_rounded, color: p.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v.visitorName, style: context.tt.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                    if (v.company != null) Text(v.company!, style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              if (v.isInside)
                const StatusChip(status: 'INSIDE', label: 'In office', kind: StatusKind.success, dense: true)
              else
                const StatusChip(status: 'LEFT', label: 'Left', kind: StatusKind.neutral, dense: true),
            ],
          ),
          const SizedBox(height: 12),
          InfoRow(label: 'Purpose', value: Fmt.humanize(v.purpose), icon: Icons.flag_outlined),
          if (v.purposeNote != null) InfoRow(label: 'Note', value: v.purposeNote, icon: Icons.notes_rounded),
          InfoRow(label: 'Check in', value: Fmt.dateTime(v.checkInAt), icon: Icons.login_rounded),
          if (v.checkOutAt != null) InfoRow(label: 'Check out', value: Fmt.dateTime(v.checkOutAt), icon: Icons.logout_rounded),
          if (v.count > 1) InfoRow(label: 'People', value: '${v.count}', icon: Icons.groups_rounded),
          if (v.code.isNotEmpty) InfoRow(label: 'Visit code', value: v.code, icon: Icons.qr_code_2_rounded),
          if (v.mobile != null) ...[
            const SizedBox(height: 8),
            SoftButton(
              label: 'Call ${v.mobile}',
              icon: Icons.call_rounded,
              height: 42,
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: v.mobile)),
            ),
          ],
        ],
      ),
    );
  }
}
