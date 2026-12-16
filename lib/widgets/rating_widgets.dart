import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'common_widgets.dart';

/// 1-5 stars. Tappable when [onChanged] is set; otherwise read only.
class StarRating extends StatelessWidget {
  const StarRating({super.key, required this.value, this.onChanged, this.size = 30, this.color});
  final int value;
  final ValueChanged<int>? onChanged;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final on = color ?? p.warning;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            key: ValueKey('star-$i'),
            behavior: HitTestBehavior.opaque,
            onTap: onChanged == null ? null : () => onChanged!(i),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: size > 20 ? 2 : 0.5),
              child: AnimatedScale(
                scale: i <= value && onChanged != null ? 1.08 : 1,
                duration: const Duration(milliseconds: 160),
                child: Icon(
                  i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: size,
                  color: i <= value ? on : p.textMuted.withValues(alpha: 0.55),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A labelled 0-100 slider with the value at the right.
class PercentSlider extends StatelessWidget {
  const PercentSlider({super.key, required this.label, required this.value, required this.onChanged, this.color});
  final String label;
  final int value;
  final ValueChanged<int>? onChanged;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = color ?? p.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: context.tt.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            Text('$value%', style: context.tt.titleSmall!.copyWith(color: c)),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 5,
            activeTrackColor: c,
            inactiveTrackColor: c.withValues(alpha: 0.15),
            thumbColor: c,
            overlayColor: c.withValues(alpha: 0.12),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
          ),
          child: Slider(
            value: value.clamp(0, 100).toDouble(),
            max: 100,
            divisions: 20,
            onChanged: onChanged == null ? null : (v) => onChanged!(v.round()),
          ),
        ),
      ],
    );
  }
}

/// Small round icon tile with a tinted background, used for list rows.
class TintIcon extends StatelessWidget {
  const TintIcon({super.key, required this.icon, required this.color, this.size = 40, this.emoji});
  final IconData icon;
  final Color color;
  final double size;
  final String? emoji;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(size * 0.3)),
      child: emoji != null
          ? Text(emoji!, style: TextStyle(fontSize: size * 0.48))
          : Icon(icon, color: color, size: size * 0.5),
    );
  }
}

/// A tappable row with an icon tile, title, subtitle and a trailing badge or chevron.
class LinkRow extends StatelessWidget {
  const LinkRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.color,
    this.badge,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? color;
  final String? badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = color ?? p.primary;
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            TintIcon(icon: icon, color: c, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr(title), style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (subtitle != null) Text(subtitle!, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            if (badge != null)
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: p.danger.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                child: Text(badge!, style: context.tt.labelSmall!.copyWith(color: p.danger, fontWeight: FontWeight.w700)),
              ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: p.textMuted, size: 20),
          ],
        ),
      ),
    );
  }
}

/// "2h ago", "Yesterday", or a date.
String timeAgo(DateTime? t) {
  if (t == null) return '';
  final d = DateTime.now().difference(t.toLocal());
  if (d.inMinutes < 1) return tr('Just now');
  if (d.inMinutes < 60) return '${d.inMinutes}m ${tr('ago')}';
  if (d.inHours < 24) return '${d.inHours}h ${tr('ago')}';
  if (d.inDays == 1) return tr('Yesterday');
  if (d.inDays < 7) return '${d.inDays}d ${tr('ago')}';
  return Fmt.date(t);
}
