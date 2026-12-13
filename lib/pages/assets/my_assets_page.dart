import 'package:flutter/material.dart';

import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../models/asset_model.dart';
import '../../services/asset_service.dart';

/// Assets currently issued to the signed-in employee.
class MyAssetsPage extends StatelessWidget {
  const MyAssetsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'My assets',
      subtitle: 'Equipment issued to you',
      child: ApiLoader<List<MyAsset>>(
        loader: () => AssetService.instance.myAssets(),
        builder: (context, items, refresh) {
          if (items.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(
                  height: 320,
                  child: EmptyState(
                    icon: Icons.devices_other_rounded,
                    title: 'No assets issued',
                    message: 'Equipment assigned to you will show up here.',
                  ),
                ),
              ],
            );
          }
          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) => FadeSlideIn(child: _AssetCard(asset: items[i])),
          );
        },
      ),
    );
  }
}

IconData _categoryIcon(String category) {
  final c = category.toLowerCase();
  if (c.contains('laptop') || c.contains('computer') || c.contains('desktop')) return Icons.laptop_mac_rounded;
  if (c.contains('phone') || c.contains('mobile') || c.contains('tablet')) return Icons.smartphone_rounded;
  if (c.contains('monitor') || c.contains('screen') || c.contains('display')) return Icons.desktop_windows_rounded;
  if (c.contains('key') || c.contains('card') || c.contains('access')) return Icons.vpn_key_rounded;
  if (c.contains('chair') || c.contains('desk') || c.contains('furniture')) return Icons.chair_alt_rounded;
  if (c.contains('vehicle') || c.contains('car') || c.contains('bike')) return Icons.directions_car_rounded;
  return Icons.devices_other_rounded;
}

class _AssetCard extends StatelessWidget {
  const _AssetCard({required this.asset});
  final MyAsset asset;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final a = asset;
    final brandModel = [if (a.brand != null) a.brand!, if (a.modelNumber != null) a.modelNumber!].join(' · ');
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                child: Icon(_categoryIcon(a.category), color: p.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.name, style: context.tt.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(
                      [if (a.category.isNotEmpty) a.category, if (brandModel.isNotEmpty) brandModel].join('  ·  '),
                      style: context.tt.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          InfoRow(label: 'Asset code', value: a.code, icon: Icons.qr_code_2_rounded),
          if (a.serialNumber != null) InfoRow(label: 'Serial number', value: a.serialNumber, icon: Icons.tag_rounded),
          InfoRow(label: 'Issued on', value: a.assignedOn == null ? null : Fmt.date(a.assignedOn), icon: Icons.event_available_rounded),
          if (a.warrantyUntil != null)
            InfoRow(
              label: a.warrantyExpired ? 'Warranty expired' : 'Warranty until',
              value: Fmt.date(a.warrantyUntil),
              icon: Icons.verified_user_rounded,
              valueColor: a.warrantyExpired ? p.danger : null,
            ),
        ],
      ),
    );
  }
}
