import 'package:flutter/material.dart';

import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../models/bonus_model.dart';
import '../../services/bonus_service.dart';

String _entryLabel(String type) {
  switch (type) {
    case 'ACCRUAL':
      return 'Added';
    case 'PAYOUT':
      return 'Paid out';
    case 'FORFEIT':
      return 'Forfeited';
    case 'ADJUST':
      return 'Adjustment';
    default:
      return Fmt.humanize(type);
  }
}

/// "My bonus": balance per accrual plan and the bonus payouts.
class BonusPage extends StatelessWidget {
  const BonusPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'My bonus',
      subtitle: 'Balance and payouts',
      child: ApiLoader<BonusData>(
        loader: () => BonusService.instance.mine(),
        builder: (context, data, refresh) {
          if (data.isEmpty) {
            return const EmptyState(
              icon: Icons.card_giftcard_rounded,
              title: 'No bonus yet',
              message: 'When you are added to a bonus plan or a payout is approved, it will show here.',
            );
          }
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              for (var i = 0; i < data.accruals.length; i++)
                FadeSlideIn(
                  delay: Duration(milliseconds: 40 * (i > 5 ? 5 : i)),
                  child: Padding(padding: const EdgeInsets.only(bottom: 12), child: _AccrualCard(accrual: data.accruals[i])),
                ),
              if (data.payouts.isNotEmpty) ...[
                const SectionHeader(title: 'Bonus payouts'),
                for (final o in data.payouts)
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: _PayoutCard(payout: o)),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _AccrualCard extends StatelessWidget {
  const _AccrualCard({required this.accrual});
  final BonusAccrual accrual;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final a = accrual;
    final month = a.payoutMonth;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: p.accent.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.savings_rounded, color: p.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.name, style: context.tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    if (month != null && month >= 1 && month <= 12)
                      Text('Paid in ${Fmt.monthShort(month)}', style: context.tt.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text('Available', style: context.tt.bodySmall),
          Text(Fmt.money(a.available), style: context.tt.headlineSmall),
          if (a.reserved > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('${Fmt.money(a.reserved)} is set aside for a payout', style: context.tt.bodySmall),
            ),
          const SizedBox(height: 8),
          InfoRow(label: 'Total added', value: Fmt.money(a.accrued), icon: Icons.add_circle_outline_rounded),
          InfoRow(label: 'Paid out', value: Fmt.money(a.paid), icon: Icons.account_balance_wallet_outlined),
          if (a.forfeited > 0) InfoRow(label: 'Forfeited', value: Fmt.money(a.forfeited), icon: Icons.remove_circle_outline_rounded),
          if (a.adjusted != 0) InfoRow(label: 'Adjustments', value: Fmt.money(a.adjusted), icon: Icons.tune_rounded),
          InfoRow(label: 'Balance', value: Fmt.money(a.current), icon: Icons.balance_rounded),
          if (a.entries.isNotEmpty)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: Text('Recent entries', style: context.tt.titleSmall),
                children: [
                  for (final e in a.entries)
                    InfoRow(
                      label: '${_entryLabel(e.type)} · ${Fmt.date(e.entryDate)}',
                      value: Fmt.money(e.amount),
                      icon: e.amount < 0 ? Icons.south_east_rounded : Icons.north_east_rounded,
                      valueColor: e.amount < 0 ? p.danger : p.success,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PayoutCard extends StatelessWidget {
  const _PayoutCard({required this.payout});
  final BonusPayout payout;

  @override
  Widget build(BuildContext context) {
    final o = payout;
    final paid = o.status == 'PAID';
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(o.title.isEmpty ? o.plan : o.title, style: context.tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  paid && o.paidOn != null ? 'Paid ${Fmt.date(o.paidOn)}' : 'Due ${Fmt.date(o.dueOn)}',
                  style: context.tt.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(Fmt.money(o.amount), style: context.tt.titleSmall),
              const SizedBox(height: 4),
              StatusChip(status: o.status, label: Fmt.humanize(o.status), kind: paid ? StatusKind.success : StatusKind.info, dense: true),
            ],
          ),
        ],
      ),
    );
  }
}
