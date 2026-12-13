import 'package:my_office_hrms/widgets/fit_text.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// The ribbon from the My Office HRMS logo, drawn as a soft decoration
/// behind headers and brand cards.
class RibbonPainter extends CustomPainter {
  const RibbonPainter({required this.color, this.strokeFactor = 0.17});
  final Color color;
  final double strokeFactor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.05, h * 0.85)
      ..cubicTo(w * 0.15, h * 0.20, w * 0.35, h * 0.10, w * 0.475, h * 0.55)
      ..cubicTo(w * 0.60, h * 1.00, w * 0.80, h * 1.00, w * 0.90, h * 0.50)
      ..cubicTo(w * 1.00, h * 0.00, w * 0.60, h * 0.05, w * 0.475, h * 0.55);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * strokeFactor
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant RibbonPainter old) => old.color != color;
}

/// Positioned ribbon used inside a Stack.
class HeaderRibbon extends StatelessWidget {
  const HeaderRibbon({super.key, required this.color, this.width = 240, this.right = -60, this.top = -24});
  final Color color;
  final double width;
  final double right;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: right,
      top: top,
      child: IgnorePointer(
        child: CustomPaint(size: Size(width, width / 2), painter: RibbonPainter(color: color)),
      ),
    );
  }
}

/// Two-line menu mark; the short line grows while pressed.
class BurgerIcon extends StatelessWidget {
  const BurgerIcon({super.key, required this.color, this.active = false});
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    Widget line(double w) => AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: w,
          height: 2.4,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        );
    return SizedBox(
      width: 22,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [line(22), const SizedBox(height: 6), line(active ? 22 : 13.5)],
      ),
    );
  }
}

/// Header icon tile. On a brand header it is translucent white; on a
/// transparent header it uses the brand tint.
class HeaderIconButton extends StatefulWidget {
  const HeaderIconButton({
    super.key,
    this.icon,
    this.child,
    required this.onTap,
    required this.onBrand,
    this.tooltip,
    this.badge = 0,
  });

  final IconData? icon;
  final Widget? child;
  final VoidCallback? onTap;
  final bool onBrand;
  final String? tooltip;
  final int badge;

  @override
  State<HeaderIconButton> createState() => _HeaderIconButtonState();
}

class _HeaderIconButtonState extends State<HeaderIconButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fg = widget.onBrand ? Colors.white : p.primary;
    final bg = widget.onBrand ? Colors.white.withValues(alpha: _down ? 0.26 : 0.16) : (_down ? p.primary.withValues(alpha: 0.18) : p.primarySoft);
    final tile = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.94 : 1,
        duration: const Duration(milliseconds: 110),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(13),
            border: widget.onBrand ? Border.all(color: Colors.white.withValues(alpha: 0.22)) : null,
          ),
          child: widget.child is BurgerIcon
              ? BurgerIcon(color: fg, active: _down)
              : (widget.child ?? Icon(widget.icon, size: 21, color: fg)),
        ),
      ),
    );
    final withBadge = widget.badge <= 0
        ? tile
        : Stack(
            clipBehavior: Clip.none,
            children: [
              tile,
              Positioned(
                right: -3,
                top: -4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: widget.onBrand ? p.gradient.first : p.ground, width: 1.5),
                  ),
                  child: Text(
                    widget.badge > 99 ? '99+' : '${widget.badge}',
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          );
    return widget.tooltip == null ? withBadge : Tooltip(message: widget.tooltip!, child: withBadge);
  }
}

/// Square tile with a tinted background and a coloured icon.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, required this.color, this.size = 38});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: context.pal.soft(color), borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(icon, size: size * 0.5, color: color),
    );
  }
}

/// Animated progress ring with a centre label.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 64,
    this.stroke = 7,
    this.color,
    this.center,
  });

  final double value;
  final double size;
  final double stroke;
  final Color? color;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: v),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => CustomPaint(
          painter: _RingPainter(t, color ?? p.primary, p.hairline, stroke),
          child: child,
        ),
        child: Center(child: center),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t, this.color, this.track, this.stroke);
  final double t;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(rect, 0, 6.2832, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track);
    if (t <= 0) return;
    canvas.drawArc(rect, -1.5708, 6.2832 * t, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.t != t || old.color != color || old.track != track;
}

// =============================================================================
// Count-up number
// =============================================================================

/// Animates a number from 0 to [value] the first time it shows.
class CountUpText extends StatelessWidget {
  const CountUpText({super.key, required this.value, required this.format, this.style, this.duration = const Duration(milliseconds: 900)});
  final double value;
  final String Function(double v) format;
  final TextStyle? style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => FitText(format(v), style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

// =============================================================================
// Donut chart
// =============================================================================

class RingSlice {
  const RingSlice(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;
}

/// Ring split into coloured slices, with an optional centre widget.
class RingChart extends StatelessWidget {
  const RingChart({super.key, required this.slices, this.size = 150, this.stroke = 18, this.center, this.track});
  final List<RingSlice> slices;
  final double size;
  final double stroke;
  final Widget? center;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingSlicePainter(slices, stroke, t, track ?? const Color(0x14000000)),
          child: Center(child: center),
        ),
      ),
    );
  }
}

class _RingSlicePainter extends CustomPainter {
  _RingSlicePainter(this.slices, this.stroke, this.t, this.track);
  final List<RingSlice> slices;
  final double stroke;
  final double t;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    final total = slices.fold<double>(0, (a, s) => a + (s.value < 0 ? 0 : s.value));
    if (total <= 0) return;
    var start = -math.pi / 2;
    const gap = 0.03;
    for (final s in slices) {
      if (s.value <= 0) continue;
      final sweep = (s.value / total) * math.pi * 2 * t;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = s.color;
      canvas.drawArc(rect, start, math.max(0, sweep - gap), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _RingSlicePainter old) => old.t != t || old.slices != slices;
}

// =============================================================================
// Press scale
// =============================================================================

/// Shrinks its child slightly while pressed.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.onTap, this.scale = 0.96});
  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(scale: _down ? widget.scale : 1, duration: const Duration(milliseconds: 120), child: widget.child),
    );
  }
}

// =============================================================================
// Logo pull-to-refresh
// =============================================================================

/// Pull-to-refresh that shows the My Office HRMS logo spinning instead of
/// the stock spinner. Wrap a scroll view that uses
/// `AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics())`.
class LogoRefresh extends StatefulWidget {
  const LogoRefresh({super.key, required this.child, required this.onRefresh, this.top = 0});
  final Widget child;
  final Future<void> Function() onRefresh;

  /// Where the logo sits (below a header, for example).
  final double top;

  @override
  State<LogoRefresh> createState() => _LogoRefreshState();
}

class _LogoRefreshState extends State<LogoRefresh> with SingleTickerProviderStateMixin {
  static const double _trigger = 80;
  double _pull = 0;
  bool _busy = false;
  // Created up front: a lazy controller would be built inside dispose()
  // when the page closes before any pull, which throws.
  late final AnimationController _spin;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    final px = n.metrics.pixels;
    if (!_busy) {
      final pull = px < 0 ? -px : 0.0;
      if (pull != _pull) setState(() => _pull = pull);
    }
    if (n is ScrollEndNotification || (n is ScrollUpdateNotification && n.dragDetails == null)) {
      if (!_busy && _pull >= _trigger) _run();
    }
    return false;
  }

  Future<void> _run() async {
    setState(() => _busy = true);
    _spin.repeat();
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        _spin.stop();
        setState(() {
          _busy = false;
          _pull = 0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = _busy ? 1.0 : (_pull / _trigger).clamp(0.0, 1.0);
    return Stack(
      children: [
        NotificationListener<ScrollNotification>(onNotification: _onScroll, child: widget.child),
        if (t > 0)
          Positioned(
            top: widget.top + 10 + 24 * t,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: Opacity(
                  opacity: t,
                  child: Container(
                    width: 40,
                    height: 40,
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(color: p.surface, shape: BoxShape.circle, boxShadow: p.cardShadows),
                    child: RotationTransition(
                      turns: _busy ? _spin : AlwaysStoppedAnimation(t * 0.75),
                      child: Image.asset('assets/icons/icon_foreground.png', errorBuilder: (_, __, ___) => Icon(Icons.refresh_rounded, color: p.primary)),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}


/// Face-scan icon: four corner brackets around a simple face (eyes, nose
/// line, smile), drawn like the line icons in the design preview.
class ScanFaceIcon extends StatelessWidget {
  const ScanFaceIcon({super.key, this.size = 24, required this.color, this.stroke});
  final double size;
  final Color color;
  final double? stroke;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _ScanFacePainter(color, stroke ?? size / 12)),
      );
}

class _ScanFacePainter extends CustomPainter {
  _ScanFacePainter(this.color, this.stroke);
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 24; // drawn on a 24 x 24 grid
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Offset o(double x, double y) => Offset(x * u, y * u);
    // Corner brackets with rounded corners.
    void corner(double x0, double y0, double x1, double y1, double cx, double cy) {
      final path = Path()
        ..moveTo(o(x0, y0).dx, o(x0, y0).dy)
        ..quadraticBezierTo(o(cx, cy).dx, o(cx, cy).dy, o(x1, y1).dx, o(x1, y1).dy);
      canvas.drawPath(path, paint);
    }
    // top-left: (3,7) -> (3,5) arc -> (5,3) -> (7,3)
    canvas.drawLine(o(3, 8), o(3, 6), paint);
    corner(3, 6, 6, 3, 3, 3);
    canvas.drawLine(o(6, 3), o(8, 3), paint);
    // top-right
    canvas.drawLine(o(16, 3), o(18, 3), paint);
    corner(18, 3, 21, 6, 21, 3);
    canvas.drawLine(o(21, 6), o(21, 8), paint);
    // bottom-right
    canvas.drawLine(o(21, 16), o(21, 18), paint);
    corner(21, 18, 18, 21, 21, 21);
    canvas.drawLine(o(18, 21), o(16, 21), paint);
    // bottom-left
    canvas.drawLine(o(8, 21), o(6, 21), paint);
    corner(6, 21, 3, 18, 3, 21);
    canvas.drawLine(o(3, 18), o(3, 16), paint);
    // Eyes.
    canvas.drawLine(o(9, 9), o(9.01, 9), paint);
    canvas.drawLine(o(15, 9), o(15.01, 9), paint);
    // Smile.
    final smile = Path()
      ..moveTo(o(8, 14).dx, o(8, 14).dy)
      ..quadraticBezierTo(o(12, 18.2).dx, o(12, 18.2).dy, o(16, 14).dx, o(16, 14).dy);
    canvas.drawPath(smile, paint);
  }

  @override
  bool shouldRepaint(covariant _ScanFacePainter old) => old.color != color || old.stroke != stroke;
}
