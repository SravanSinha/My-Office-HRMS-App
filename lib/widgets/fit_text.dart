import 'package:flutter/material.dart';

/// One line of short text (a number, a chip, a label, a button) that shrinks a
/// little to fit a narrow space instead of being cut. It never goes below
/// [minScale] of its size; only past that does it fall back to "…".
///
/// [maxLines] and [overflow] are accepted so it can replace a [Text] as is;
/// it is always one line.
class FitText extends StatelessWidget {
  const FitText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.strutStyle,
    this.minScale = 0.8,
    // ignore: avoid_unused_constructor_parameters
    int? maxLines,
    // ignore: avoid_unused_constructor_parameters
    TextOverflow? overflow,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final StrutStyle? strutStyle;
  final double minScale;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      Text plain([TextStyle? s]) => Text(
            data,
            style: s ?? style,
            textAlign: textAlign,
            strutStyle: strutStyle,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          );
      if (!c.hasBoundedWidth || data.isEmpty) return plain();
      final base = DefaultTextStyle.of(context).style.merge(style);
      final tp = TextPainter(
        text: TextSpan(text: data, style: base),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final width = tp.width;
      tp.dispose();
      if (width <= c.maxWidth) return plain();
      final k = (c.maxWidth / width * 0.98).clamp(minScale, 1.0);
      final size = (base.fontSize ?? 14) * k;
      return plain((style ?? const TextStyle()).copyWith(fontSize: size));
    });
  }
}

/// A heading on the left with a short note on the right. When both do not fit
/// on one line, the note moves to its own line under the heading.
class SplitRow extends StatelessWidget {
  const SplitRow({super.key, required this.left, required this.right, this.gap = 10});

  final Widget left;
  final Widget right;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: gap,
      runSpacing: 2,
      children: [left, right],
      ),
    );
  }
}
