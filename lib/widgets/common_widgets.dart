import 'package:my_office_hrms/widgets/fit_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/network/api_service.dart';
import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';
import 'brand.dart';

export '../core/l10n/app_strings.dart' show tr;
export 'brand.dart';

/// Lets snackbars be shown from anywhere.
final GlobalKey<ScaffoldMessengerState> appMessengerKey = GlobalKey<ScaffoldMessengerState>();

// =============================================================================
// Formatting helpers
// =============================================================================

class Fmt {
  Fmt._();

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  static const _short = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static String two(int n) => n.toString().padLeft(2, '0');

  static String humanize(String s) => tr(Json.humanize(s));

  static String monthName(int m) => tr(_months[(m - 1) % 12]);
  static String monthShort(int m) => tr(_short[(m - 1) % 12]);
  static String weekdayShort(DateTime d) => tr(_weekdays[d.weekday - 1]);
  static List<String> get weekdayLabels => [for (final w in _weekdays) tr(w)];

  /// 14 Nov 2026
  static String date(DateTime? d) =>
      d == null ? '—' : '${d.day} ${monthShort(d.month)} ${d.year}';

  /// 14 Nov
  static String dayMonth(DateTime? d) => d == null ? '—' : '${d.day} ${monthShort(d.month)}';

  /// November 2026
  static String monthYear(DateTime d) => '${monthName(d.month)} ${d.year}';

  /// 4:06 PM
  static String time(DateTime? d) {
    if (d == null) return '—';
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${two(d.minute)} ${d.hour >= 12 ? 'PM' : 'AM'}';
  }

  static String dateTime(DateTime? d) => d == null ? '—' : '${date(d)}, ${time(d)}';

  /// 2026-11-14
  static String ymd(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

  /// "HH:mm:ss" from the API -> 9:00 AM
  static String clock(String? hms) {
    if (hms == null || hms.length < 5) return '—';
    final h = int.tryParse(hms.substring(0, 2));
    final m = int.tryParse(hms.substring(3, 5));
    if (h == null || m == null) return hms;
    final hh = h % 12 == 0 ? 12 : h % 12;
    return '$hh:${two(m)} ${h >= 12 ? 'PM' : 'AM'}';
  }

  /// 450 -> 7h 30m
  static String minutes(int mins) {
    if (mins <= 0) return '0m';
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  /// 9.0 -> "9", 9.5 -> "9.5"
  static String days(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  /// Indian digit grouping: 1234567.8 -> ₹12,34,567.80
  static String money(num? v, {bool symbol = true}) {
    final n = (v ?? 0).toDouble();
    final neg = n < 0;
    final parts = n.abs().toStringAsFixed(2).split('.');
    final whole = parts[0];
    String out;
    if (whole.length <= 3) {
      out = whole;
    } else {
      final last3 = whole.substring(whole.length - 3);
      var rest = whole.substring(0, whole.length - 3);
      final groups = <String>[];
      while (rest.length > 2) {
        groups.insert(0, rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) groups.insert(0, rest);
      out = '${groups.join(',')},$last3';
    }
    return '${neg ? '-' : ''}${symbol ? '₹' : ''}$out.${parts[1]}';
  }

  /// ISO-8601 with the device's UTC offset, e.g. 2026-12-25T18:30:00+05:30
  static String isoWithOffset(DateTime dt) {
    final off = dt.timeZoneOffset;
    final sign = off.isNegative ? '-' : '+';
    final abs = off.abs();
    final hh = two(abs.inHours);
    final mm = two(abs.inMinutes % 60);
    return '${dt.year}-${two(dt.month)}-${two(dt.day)}T${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}$sign$hh:$mm';
  }

  static String greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// XXXXXXXX7890 (keeps the last [keep] characters)
  static String mask(String? v, {int keep = 4}) {
    if (v == null || v.isEmpty) return '—';
    if (v.length <= keep) return v;
    return 'X' * (v.length - keep) + v.substring(v.length - keep);
  }

  /// r****@okhdfcbank
  static String maskUpi(String? v) {
    if (v == null || v.isEmpty) return '—';
    final at = v.indexOf('@');
    if (at <= 1) return mask(v);
    return '${v[0]}****${v.substring(at)}';
  }
}

// =============================================================================
// Background, surfaces and motion
// =============================================================================

/// Plain page background (the ground colour of the theme).
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(color: context.pal.ground, child: const SizedBox.expand());
}

/// Flat card: surface, hairline border, soft shadow. Lifts slightly on hover.
class GlassCard extends StatefulWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.onTap,
    this.radius = AppRadius.lg,
    this.margin,
    this.gradient,
    this.borderColor,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;
  final EdgeInsetsGeometry? margin;
  final Gradient? gradient;
  final Color? borderColor;
  final Color? color;

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final lift = _hover && widget.onTap != null;
    Widget card = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      margin: widget.margin,
      transform: Matrix4.translationValues(0, lift ? -2 : 0, 0),
      decoration: BoxDecoration(
        color: widget.gradient == null ? (widget.color ?? p.surface) : null,
        gradient: widget.gradient,
        borderRadius: BorderRadius.circular(widget.radius),
        border: widget.gradient != null && widget.borderColor == null ? null : Border.all(color: widget.borderColor ?? p.hairline),
        boxShadow: lift
            ? [BoxShadow(color: p.primary.withValues(alpha: p.isDark ? 0.25 : 0.14), blurRadius: 22, offset: const Offset(0, 10))]
            : p.cardShadows,
      ),
      child: Padding(padding: widget.padding, child: widget.child),
    );
    if (widget.onTap != null) {
      card = MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Pressable(onTap: widget.onTap, child: card),
      );
    }
    return card;
  }
}

/// Subtle scale-down on touch.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.scale = 0.97});
  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap == null) return;
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// One-time entrance animation.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = 18,
    this.duration = const Duration(milliseconds: 520),
  });
  final Widget child;
  final Duration delay;
  final double offset;
  final Duration duration;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  Timer? _timer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final v = Curves.easeOutCubic.transform(_c.value);
        return Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, (1 - v) * widget.offset), child: child),
        );
      },
    );
  }
}

// =============================================================================
// Buttons
// =============================================================================

/// Primary button: solid brand colour.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expanded = true,
    this.height = 48,
    this.trailingIcon,
    this.fontSize = 15,
    this.horizontalPadding = 20,
    this.color,
    this.leading,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// A custom leading icon widget (used instead of [icon]).
  final Widget Function(Color color)? leading;
  final IconData? trailingIcon;
  final double fontSize;
  final double horizontalPadding;
  final bool loading;
  final bool expanded;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final enabled = onPressed != null && !loading;
    final bg = color ?? p.primary;
    final fg = color == null ? p.onPrimary : Colors.white;
    return Pressable(
      onTap: enabled ? onPressed : null,
      child: AnimatedOpacity(
        opacity: enabled || loading ? 1 : 0.5,
        duration: const Duration(milliseconds: 150),
        child: Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: [BoxShadow(color: bg.withValues(alpha: 0.28), blurRadius: 14, offset: const Offset(0, 6))],
          ),
          child: Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading)
                SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: fg))
              else if (leading != null)
                leading!(fg)
              else if (icon != null)
                Icon(icon, size: 19, color: fg),
              if (loading || icon != null || leading != null) const SizedBox(width: 8),
              Flexible(
                child: FitText(tr(label), overflow: TextOverflow.ellipsis, style: context.tt.labelLarge!.copyWith(color: fg, fontSize: fontSize)),
              ),
              if (trailingIcon != null) ...[const SizedBox(width: 8), Icon(trailingIcon, size: 19, color: fg)],
            ],
          ),
        ),
      ),
    );
  }
}

/// Secondary button: surface with a hairline border. Red when [danger].
class SoftButton extends StatelessWidget {
  const SoftButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.danger = false,
    this.expanded = true,
    this.height = 46,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;
  final bool expanded;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fg = danger ? p.danger : p.textPrimary;
    return Pressable(
      onTap: onPressed,
      child: Opacity(
        opacity: onPressed == null ? 0.5 : 1,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: danger ? p.soft(p.danger) : p.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: danger ? p.danger.withValues(alpha: 0.35) : p.hairline),
          ),
          child: Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 18, color: danger ? p.danger : p.primary), const SizedBox(width: 8)],
              Flexible(child: FitText(tr(label), overflow: TextOverflow.ellipsis, style: context.tt.labelLarge!.copyWith(color: fg))),
            ],
          ),
        ),
      ),
    );
  }
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({super.key, required this.icon, required this.onTap, this.size = 42, this.tooltip, this.color});
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final String? tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final hs = HeaderScope.maybeOf(context);
    if (hs != null) return HeaderIconButton(icon: icon, onTap: onTap, onBrand: hs.onBrand, tooltip: tooltip);
    final btn = Pressable(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(size * 0.31),
          border: Border.all(color: p.hairline),
        ),
        child: Icon(icon, size: size * 0.48, color: color ?? p.textPrimary),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

/// Extended floating action button.
class GradientFab extends StatelessWidget {
  const GradientFab({super.key, required this.label, required this.icon, required this.onPressed});
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Pressable(
      onTap: onPressed,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: p.primary,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [BoxShadow(color: p.primary.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 10))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: p.onPrimary),
            const SizedBox(width: 8),
            Text(label, style: context.tt.labelLarge!.copyWith(color: p.onPrimary)),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Inputs
// =============================================================================

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    required this.label,
    this.hint,
    this.icon,
    this.obscure = false,
    this.keyboardType,
    this.validator,
    this.maxLines = 1,
    this.minLines,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.suffix,
    this.maxLength,
    this.autofillHints,
    this.enabled = true,
    this.autofocus = false,
    this.textCapitalization = TextCapitalization.none,
    this.focusNode,
  });

  final TextEditingController? controller;
  final String label;
  final String? hint;
  final IconData? icon;
  final bool obscure;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final int maxLines;
  final int? minLines;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;
  final int? maxLength;
  final Iterable<String>? autofillHints;
  final bool enabled;
  final bool autofocus;
  final TextCapitalization textCapitalization;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscure,
      keyboardType: keyboardType,
      validator: validator,
      maxLines: obscure ? 1 : maxLines,
      minLines: minLines,
      textInputAction: textInputAction,
      onFieldSubmitted: onSubmitted,
      onChanged: onChanged,
      maxLength: maxLength,
      autofillHints: autofillHints,
      enabled: enabled,
      autofocus: autofocus,
      textCapitalization: textCapitalization,
      style: context.tt.bodyLarge,
      decoration: InputDecoration(
        labelText: label == null ? null : tr(label!),
        hintText: hint == null ? null : tr(hint!),
        counterText: '',
        prefixIcon: icon == null ? null : Icon(icon, size: 21),
        suffixIcon: suffix,
      ),
    );
  }
}

class PickerOption<T> {
  const PickerOption({required this.value, required this.label, this.subtitle});
  final T value;
  final String label;
  final String? subtitle;
}

/// Tap-to-choose field that opens a bottom sheet (no deprecated dropdown API).
class PickerField<T> extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.icon,
    this.errorText,
    this.enabled = true,
  });

  final String label;
  final List<PickerOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final IconData? icon;
  final String? errorText;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final selected = options.where((o) => o.value == value).firstOrNull;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: !enabled || options.isEmpty ? null : () => _open(context),
      child: InputDecorator(
        isEmpty: selected == null,
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          prefixIcon: icon == null ? null : Icon(icon, size: 21),
          suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
        ),
        child: FitText(
          selected?.label ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.tt.bodyLarge,
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showAppSheet<PickerOption<T>>(
      context,
      title: label,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final o in options)
            _PickerTile(
              label: o.label,
              subtitle: o.subtitle,
              selected: o.value == value,
              onTap: () => Navigator.of(ctx).pop(o),
            ),
        ],
      ),
    );
    if (picked != null) onChanged(picked.value);
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({required this.label, required this.selected, required this.onTap, this.subtitle});
  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? p.primarySoft : p.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: selected ? p.primary : p.hairline),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.tt.titleSmall),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: context.tt.bodySmall),
                  ],
                ],
              ),
            ),
            if (selected) Icon(Icons.check_circle_rounded, color: p.primary, size: 22),
          ],
        ),
      ),
    );
  }
}

class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    this.errorText,
    this.helperText,
    this.initialPickerDate,
    this.selectable,
    this.locked = false,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;
  final String? errorText;
  final String? helperText;
  final DateTime? initialPickerDate;

  /// Only days this returns true for can be picked; the rest are greyed out.
  final bool Function(DateTime day)? selectable;

  /// Shows the date with a lock and does not open the picker.
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: locked
          ? null
          : () async {
              var initial = value ?? initialPickerDate ?? DateTime.now();
              if (initial.isBefore(firstDate)) initial = firstDate;
              if (initial.isAfter(lastDate)) initial = lastDate;
              final ok = selectable;
              if (ok != null) {
                DateTime? found;
                var d = DateTime(initial.year, initial.month, initial.day);
                for (; !d.isBefore(firstDate); d = DateTime(d.year, d.month, d.day - 1)) {
                  if (ok(d)) {
                    found = d;
                    break;
                  }
                }
                if (found == null) {
                  for (d = DateTime(initial.year, initial.month, initial.day + 1); !d.isAfter(lastDate); d = DateTime(d.year, d.month, d.day + 1)) {
                    if (ok(d)) {
                      found = d;
                      break;
                    }
                  }
                }
                if (found == null) return;
                initial = found;
              }
              final d = await showDatePicker(
                context: context,
                initialDate: initial,
                firstDate: firstDate,
                lastDate: lastDate,
                selectableDayPredicate: ok,
              );
              if (d != null) onChanged(d);
            },
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          helperText: helperText,
          helperMaxLines: 3,
          errorMaxLines: 3,
          prefixIcon: const Icon(Icons.calendar_month_rounded, size: 21),
          suffixIcon: locked ? Icon(Icons.lock_rounded, size: 18, color: context.pal.textMuted) : null,
        ),
        child: Text(value == null ? '' : Fmt.date(value), style: context.tt.bodyLarge),
      ),
    );
  }
}

/// Date then time picker, combined.
class DateTimeField extends StatelessWidget {
  const DateTimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    this.errorText,
    this.helperText,
    this.initialPickerDate,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;
  final String? errorText;
  final String? helperText;
  final DateTime? initialPickerDate;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        var initial = value ?? initialPickerDate ?? DateTime.now();
        if (initial.isBefore(firstDate)) initial = firstDate;
        if (initial.isAfter(lastDate)) initial = lastDate;
        final oneDay = DateUtils.isSameDay(firstDate, lastDate);
        // Only one day allowed: go straight to the time.
        final d = oneDay
            ? DateUtils.dateOnly(firstDate)
            : await showDatePicker(
                context: context,
                initialDate: initial,
                firstDate: firstDate,
                lastDate: lastDate,
              );
        if (d == null || !context.mounted) return;
        final t = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.fromDateTime(value ?? DateTime(d.year, d.month, d.day, 9)),
        );
        if (t == null) return;
        onChanged(DateTime(d.year, d.month, d.day, t.hour, t.minute));
      },
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          helperText: helperText,
          helperMaxLines: 3,
          errorMaxLines: 3,
          prefixIcon: const Icon(Icons.schedule_rounded, size: 21),
        ),
        child: Text(value == null ? '' : Fmt.dateTime(value), style: context.tt.bodyLarge),
      ),
    );
  }
}

// =============================================================================
// Display components
// =============================================================================

enum StatusKind { success, warning, orange, danger, info, accent, neutral }

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, this.label, this.kind, this.dense = false});

  final String status;
  final String? label;
  final StatusKind? kind;
  final bool dense;

  static (String, StatusKind) resolve(String status) {
    switch (status.toUpperCase()) {
      case 'INCOMPLETE':
        return ('In progress', StatusKind.warning);
      case 'PRESENT':
        return ('Present', StatusKind.success);
      case 'HALF_DAY':
        return ('Half Day', StatusKind.orange);
      case 'ABSENT':
        return ('Absent', StatusKind.danger);
      case 'ON_LEAVE':
        return ('On Leave', StatusKind.info);
      case 'WEEKLY_OFF':
        return ('Weekly Off', StatusKind.neutral);
      case 'HOLIDAY':
        return ('Holiday', StatusKind.accent);
      case 'PENDING_REVIEW':
        return ('Needs correction', StatusKind.danger);
      case 'PENDING':
        return ('Pending', StatusKind.warning);
      case 'APPROVED':
        return ('Approved', StatusKind.success);
      case 'APPLIED':
        return ('Applied', StatusKind.success);
      case 'REJECTED':
        return ('Rejected', StatusKind.danger);
      case 'CANCELLED':
        return ('Cancelled', StatusKind.neutral);
      case 'PAID':
        return ('Paid', StatusKind.success);
      case 'PARTIALLY_PAID':
        return ('Partially paid', StatusKind.warning);
      case 'UNPAID':
        return ('Unpaid', StatusKind.danger);
      case 'TODO':
        return ('To do', StatusKind.neutral);
      case 'IN_PROGRESS':
        return ('In progress', StatusKind.info);
      case 'IN_REVIEW':
        return ('In review', StatusKind.accent);
      case 'DONE':
      case 'COMPLETED':
      case 'ACTIVE':
        return (Fmt.humanize(status), StatusKind.success);
      case 'TESTING':
        return ('Testing', StatusKind.accent);
      case 'ON_HOLD':
        return ('On hold', StatusKind.warning);
      case 'HIGH':
      case 'CRITICAL':
      case 'URGENT':
        return (Fmt.humanize(status), StatusKind.danger);
      case 'MEDIUM':
        return ('Medium', StatusKind.warning);
      case 'LOW':
        return ('Low', StatusKind.info);
      case 'NO_SHIFT_ASSIGNED':
        return ('No shift', StatusKind.warning);
      case 'WORKING_DAY':
        return ('Working day', StatusKind.neutral);
      default:
        return (Fmt.humanize(status), StatusKind.neutral);
    }
  }

  static Color colorOf(AppPalette p, StatusKind k) {
    switch (k) {
      case StatusKind.success:
        return p.success;
      case StatusKind.warning:
        return p.warning;
      case StatusKind.orange:
        return p.orange;
      case StatusKind.danger:
        return p.danger;
      case StatusKind.info:
        return p.info;
      case StatusKind.accent:
        return p.accent;
      case StatusKind.neutral:
        return p.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (autoLabel, autoKind) = resolve(status);
    final color = colorOf(p, kind ?? autoKind);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 3 : 5),
      decoration: BoxDecoration(
        color: p.soft(color),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        tr(label ?? autoLabel),
        style: context.tt.labelSmall!.copyWith(color: color, fontSize: dense ? 11 : 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
      child: Row(
        children: [
          Expanded(child: Text(tr(title), style: context.tt.titleMedium)),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Text(tr(action!), style: context.tt.labelMedium!.copyWith(color: context.pal.primary, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.caption,
    this.color,
    this.onTap,
  });

  /// Fixed height so every tile in a grid is the same size.
  static const double height = 144;

  final IconData icon;
  final String label;
  final String value;
  final String? caption;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = color ?? p.primary;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: c.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: c),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value, style: context.tt.headlineSmall),
                ),
                const SizedBox(height: 2),
                FitText(label, style: context.tt.labelMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                FitText(caption ?? ' ', style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value, this.icon, this.trailing, this.valueColor});
  final String label;
  final String? value;
  final IconData? icon;
  final Widget? trailing;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final empty = value == null || value!.trim().isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: p.textMuted),
            const SizedBox(width: 10),
          ],
          Expanded(
            flex: 4,
            child: Text(tr(label), style: context.tt.bodyMedium!.copyWith(color: p.textMuted)),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              empty ? 'Not provided' : value!,
              textAlign: TextAlign.end,
              style: context.tt.titleSmall!.copyWith(
                color: empty ? p.textMuted : (valueColor ?? p.textPrimary),
                fontWeight: empty ? FontWeight.w500 : FontWeight.w600,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 6), trailing!],
        ],
      ),
    );
  }
}

class AppAvatar extends StatelessWidget {
  const AppAvatar({super.key, required this.name, this.imageUrl, this.size = 48});
  final String name;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(gradient: p.header, shape: BoxShape.circle),
      child: Text(
        Fmt.initials(name),
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.36),
      ),
    );
    if (imageUrl == null) return fallback;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: p.glassBorder, width: 1.5)),
      child: ClipOval(
        child: Image.network(
          imageUrl!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
          loadingBuilder: (c, child, prog) => prog == null ? child : fallback,
        ),
      ),
    );
  }
}

class AppProgress extends StatelessWidget {
  const AppProgress({super.key, required this.value, this.color, this.height = 8});
  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = color ?? p.primary;
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: p.hairline,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: v),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => FractionallySizedBox(
            widthFactor: t,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(height),
                color: c,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// Charts
// =============================================================================

class ChartSegment {
  const ChartSegment(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;
}

class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.segments, this.size = 130, this.center});
  final List<ChartSegment> segments;
  final double size;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    final track = context.pal.textMuted.withValues(alpha: 0.18);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => CustomPaint(
          painter: _DonutPainter(segments, t, track),
          child: child,
        ),
        child: Center(child: center),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments, this.progress, this.track);
  final List<ChartSegment> segments;
  final double progress;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(rect, 0, 6.2832, false, base);
    final total = segments.fold<double>(0, (s, e) => s + e.value);
    if (total <= 0) return;
    var start = -1.5708;
    for (final s in segments) {
      if (s.value <= 0) continue;
      final sweep = (s.value / total) * 6.2832 * progress;
      final gap = segments.where((e) => e.value > 0).length > 1 ? 0.06 : 0.0;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = s.color;
      final drawn = sweep - gap;
      if (drawn > 0.01) canvas.drawArc(rect, start + gap / 2, drawn, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.progress != progress || old.segments != segments || old.track != track;
}

class MiniBarChart extends StatelessWidget {
  const MiniBarChart({super.key, required this.values, required this.labels, this.height = 110, this.color, this.highlightIndex});
  final List<double> values;
  final List<String> labels;
  final double height;
  final Color? color;
  final int? highlightIndex;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = color ?? p.primary;
    final maxV = values.fold<double>(0, (m, v) => v > m ? v : m);
    return SizedBox(
      height: height + 24,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: maxV <= 0 ? 0.0 : values[i] / maxV),
                      duration: Duration(milliseconds: 500 + i * 60),
                      curve: Curves.easeOutCubic,
                      builder: (context, t, _) => Container(
                        height: (height - 6) * t + 6,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: values[i] <= 0
                                ? [c.withValues(alpha: 0.16), c.withValues(alpha: 0.16)]
                                : [
                              c.withValues(alpha: i == highlightIndex ? 1 : 0.85),
                              c.withValues(alpha: i == highlightIndex ? 0.7 : 0.4),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      labels[i],
                      style: context.tt.labelSmall!.copyWith(
                        color: i == highlightIndex ? p.textPrimary : p.textMuted,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// =============================================================================
// Loading / empty / error / API feedback
// =============================================================================

/// Shimmering placeholder block.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.height = 16, this.width, this.radius = 10});
  final double height;
  final double? width;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final x = _c.value * 3 - 1;
        return Container(
          height: widget.height,
          width: widget.width,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(x - 1, 0),
              end: Alignment(x + 1, 0),
              colors: [p.hairline, p.ground, p.hairline],
            ),
          ),
        );
      },
    );
  }
}

class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 4});
  final int count;

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      offset: 0,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    SkeletonBox(height: 16, width: 150),
                    SizedBox(height: 12),
                    SkeletonBox(height: 12),
                    SizedBox(height: 8),
                    SkeletonBox(height: 12, width: 220),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(22)),
              child: Icon(icon, size: 32, color: p.primary),
            ),
            const SizedBox(height: 16),
            Text(tr(title), style: context.tt.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(tr(message!), style: context.tt.bodyMedium!.copyWith(color: p.textMuted), textAlign: TextAlign.center),
            ],
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

/// Shows the backend message exactly as received, with a retry button.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.cloud_off_rounded,
      title: message,
      action: onRetry == null
          ? null
          : SoftButton(label: tr('Try again'), icon: Icons.refresh_rounded, expanded: false, onPressed: onRetry),
    );
  }
}

/// Inline panel that shows a backend message (and field errors) as received.
class ApiBanner extends StatelessWidget {
  const ApiBanner({super.key, required this.message, this.errors = const [], this.success = false});

  factory ApiBanner.result(ApiResult<dynamic> r, {Key? key}) =>
      ApiBanner(key: key, message: r.message, errors: r.errorLines, success: r.ok);

  final String message;
  final List<String> errors;
  final bool success;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = success ? p.success : p.danger;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: c.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(success ? Icons.check_circle_rounded : Icons.error_rounded, color: c, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(message, style: context.tt.titleSmall!.copyWith(color: p.textPrimary)),
                for (final e in errors)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('•  $e', style: context.tt.bodyMedium),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _lastSnack = '';
DateTime _lastSnackAt = DateTime.fromMillisecondsSinceEpoch(0);

/// Floating notification. The same message is not shown twice within 2 seconds.
void showAppSnack(BuildContext context, String message, {bool error = false}) {
  message = tr(message);
  final now = DateTime.now();
  if (message == _lastSnack && now.difference(_lastSnackAt) < const Duration(seconds: 2)) return;
  _lastSnack = message;
  _lastSnackAt = now;
  final p = context.pal;
  final messenger = appMessengerKey.currentState ?? ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.isDark ? p.surface : p.textPrimary,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        duration: Duration(seconds: error ? 5 : 3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: p.isDark ? BorderSide(color: p.hairline) : BorderSide.none,
        ),
        content: Row(
          children: [
            Icon(error ? Icons.error_rounded : Icons.check_circle_rounded, color: error ? const Color(0xFFF87171) : const Color(0xFF4ADE80), size: 22),
            const SizedBox(width: 12),
            Expanded(child: Text(message, style: context.tt.titleSmall!.copyWith(color: p.isDark ? p.textPrimary : Colors.white))),
          ],
        ),
      ),
    );
}

/// A snack bar with an Undo button. Completes with true when Undo was tapped,
/// false when it timed out or was replaced. Do the real work only on false.
Future<bool> showUndoSnack(BuildContext context, String message, {Duration duration = const Duration(seconds: 4)}) async {
  message = tr(message);
  final p = context.pal;
  final messenger = appMessengerKey.currentState ?? ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return false;
  messenger.hideCurrentSnackBar();
  final ctrl = messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.isDark ? p.surface : p.textPrimary,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      duration: duration,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: p.isDark ? BorderSide(color: p.hairline) : BorderSide.none,
      ),
      content: Row(
        children: [
          const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171), size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: context.tt.titleSmall!.copyWith(color: p.isDark ? p.textPrimary : Colors.white))),
        ],
      ),
      action: SnackBarAction(label: tr('Undo'), textColor: const Color(0xFF93C5FD), onPressed: () {}),
    ),
  );
  // Flutter keeps a snack bar that has an action on screen for as long as
  // accessibility navigation is on (on the web that is often on), so close it
  // ourselves once the time is up.
  var done = false;
  final timer = Timer(duration + const Duration(milliseconds: 300), () {
    if (!done) ctrl.close();
  });
  final reason = await ctrl.closed;
  done = true;
  timer.cancel();
  return reason == SnackBarClosedReason.action;
}

/// Loads data from the API and shows skeleton / error / content.
///
/// [builder] should return a scrollable (ListView) when [refreshable] is true.
class ApiLoader<T> extends StatefulWidget {
  const ApiLoader({
    super.key,
    required this.loader,
    required this.builder,
    this.reloadKey,
    this.refreshable = true,
    this.skeleton,
    this.errorBuilder,
  });

  final Future<ApiResult<T>> Function() loader;
  final Widget Function(BuildContext context, T data, Future<void> Function() refresh) builder;

  /// When this value changes the data is loaded again.
  final Object? reloadKey;
  final bool refreshable;
  final Widget? skeleton;
  final Widget Function(BuildContext context, String message, VoidCallback retry)? errorBuilder;

  @override
  State<ApiLoader<T>> createState() => _ApiLoaderState<T>();
}

class _ApiLoaderState<T> extends State<ApiLoader<T>> {
  ApiResult<T>? _result;
  bool _loading = true;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(covariant ApiLoader<T> old) {
    super.didUpdateWidget(old);
    if (old.reloadKey != widget.reloadKey) {
      _loading = true;
      _fetch();
    }
  }

  Future<void> _fetch() async {
    final gen = ++_gen;
    final r = await widget.loader();
    if (!mounted || gen != _gen) return;
    setState(() {
      _result = r;
      _loading = false;
    });
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    await _fetch();
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    Widget body;
    if (_loading || r == null) {
      body = widget.skeleton ?? const SkeletonList();
    } else if (!r.ok || r.data == null) {
      body = widget.errorBuilder != null
          ? widget.errorBuilder!(context, r.message, _reload)
          : ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.5,
            child: ErrorView(message: r.message, onRetry: _reload),
          ),
        ],
      );
    } else {
      body = widget.builder(context, r.data as T, _fetch);
    }
    final shown = AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      // The default layout loosens constraints, which lets cards shrink to
      // their content (uneven tiles). Pass the parent's constraints through.
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        fit: StackFit.passthrough,
        children: [...previous, if (current != null) current],
      ),
      child: KeyedSubtree(
        key: ValueKey(_loading || r == null ? 'loading' : (r.ok && r.data != null ? 'content' : 'error')),
        child: body,
      ),
    );
    if (!widget.refreshable) return shown;
    final p = context.pal;
    return RefreshIndicator(
      onRefresh: _fetch,
      color: p.primary,
      backgroundColor: p.surface,
      displacement: 24,
      child: shown,
    );
  }
}

// =============================================================================
// Layout helpers
// =============================================================================

/// Segmented control: tinted selected segment that slides.
class SegmentTabs extends StatelessWidget {
  const SegmentTabs({super.key, required this.labels, required this.index, required this.onChanged});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: p.hairline),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth / labels.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                left: w * index,
                width: w,
                top: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: p.primarySoft,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: p.primary.withValues(alpha: 0.35)),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onChanged(i),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 200),
                            style: context.tt.labelMedium!.copyWith(
                              color: i == index ? p.primary : p.textMuted,
                              fontWeight: FontWeight.w700,
                            ),
                            child: FitText(tr(labels[i]), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Horizontally scrolling filter chips.
/// Filter row: plain words with the active one underlined, so it never looks
/// like the view switch above it. A count written as "Label (12)" shows in
/// lighter text. [trailing] holds a second filter (see [FilterDropdown]) at
/// the right end of the same row.
class FilterChipsRow<T> extends StatelessWidget {
  const FilterChipsRow({super.key, required this.options, required this.selected, required this.onSelected, this.trailing});
  final List<PickerOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final Widget? trailing;

  static final _count = RegExp(r'^(.*?)\s*\((\d+\+?)\)$');

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final base = context.tt.labelLarge!.copyWith(fontWeight: FontWeight.w700);
    final list = ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.only(left: 16, right: trailing == null ? 16 : 8),
      itemCount: options.length,
      separatorBuilder: (_, __) => const SizedBox(width: 20),
      itemBuilder: (context, i) {
        final o = options[i];
        final on = o.value == selected;
        final label = tr(o.label);
        final m = _count.firstMatch(label);
        final color = on ? p.textPrimary : p.textMuted;
        return Semantics(
          selected: on,
          button: true,
          child: GestureDetector(
            key: ValueKey('filter-${o.value}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelected(o.value),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: m == null ? label : m.group(1)),
                    if (m != null)
                      TextSpan(
                        text: '  ${m.group(2)}',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: on ? p.textPrimary : p.textMuted.withValues(alpha: 0.75)),
                      ),
                  ]),
                  style: base.copyWith(color: color),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 2.5,
                    decoration: BoxDecoration(color: on ? p.textPrimary : Colors.transparent, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    return Container(
      height: 40,
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.hairline))),
      child: Row(
        children: [
          Expanded(
            child: ShaderMask(
              shaderCallback: (r) => const LinearGradient(
                colors: [Colors.black, Colors.black, Colors.transparent],
                stops: [0, 0.88, 1],
              ).createShader(r),
              blendMode: BlendMode.dstIn,
              child: list,
            ),
          ),
          if (trailing != null) Padding(padding: const EdgeInsets.only(right: 16, bottom: 6, top: 2), child: trailing),
        ],
      ),
    );
  }
}

/// A second filter: a small box with the chosen value and a ▾ that opens a
/// bottom list. It gets a dark border when set to anything but [allValue].
class FilterDropdown<T> extends StatelessWidget {
  const FilterDropdown({
    super.key,
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.allValue,
  });
  final String title;
  final List<PickerOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final T? allValue;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final current = options.where((o) => o.value == selected).firstOrNull ?? (options.isEmpty ? null : options.first);
    final set = allValue != null && selected != allValue;
    return Pressable(
      key: const ValueKey('filter-dropdown'),
      onTap: () async {
        final v = await showAppSheet<T>(
          context,
          title: title,
          builder: (ctx) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final o in options)
                InkWell(
                  key: ValueKey('filter-option-${o.value}'),
                  onTap: () => Navigator.of(ctx).pop(o.value),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.hairline))),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr(o.label),
                            style: ctx.tt.bodyLarge!.copyWith(
                              fontWeight: o.value == selected ? FontWeight.w700 : FontWeight.w500,
                              color: o.value == selected ? p.primary : p.textPrimary,
                            ),
                          ),
                        ),
                        if (o.value == selected) Icon(Icons.check_rounded, color: p.primary, size: 20),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
        if (v != null) onSelected(v);
      },
      child: Container(
        height: 30,
        padding: const EdgeInsets.only(left: 10, right: 6),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: set ? p.textPrimary : p.hairline, width: set ? 1.4 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: Text(
                current == null ? '' : tr(current.label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tt.labelMedium!.copyWith(fontWeight: FontWeight.w700, color: p.textPrimary),
              ),
            ),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: p.textSecondary),
          ],
        ),
      ),
    );
  }
}



/// Marks a page opened from the sidebar, so it shows the menu icon (and the
/// sidebar) instead of a back arrow.
class TopLevelScope extends InheritedWidget {
  const TopLevelScope({super.key, this.menuId, required super.child});

  /// The sidebar entry that opened this page, so the sidebar can highlight it.
  final String? menuId;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TopLevelScope>() != null;

  static String? idOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TopLevelScope>()?.menuId;

  @override
  bool updateShouldNotify(covariant TopLevelScope oldWidget) => false;
}

/// Tells header buttons whether they sit on the brand gradient.
class HeaderScope extends InheritedWidget {
  const HeaderScope({super.key, required this.onBrand, required super.child});
  final bool onBrand;

  static HeaderScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<HeaderScope>();

  @override
  bool updateShouldNotify(covariant HeaderScope oldWidget) => oldWidget.onBrand != onBrand;
}

/// The app header: brand gradient with the logo ribbon, or transparent,
/// as chosen in Settings. Top-level screens show the menu icon, search and
/// the bell; inner screens show a back chevron.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.topLevel = false,
    this.onMenu,
    this.bottom,
    this.large = false,
    this.showBell = true,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final bool topLevel;

  /// Shows the notification bell (on every page by default).
  final bool showBell;
  final VoidCallback? onMenu;
  final Widget? bottom;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final brand = ThemeManager.instance.headerStyle == HeaderStyle.brand;
    final top = MediaQuery.paddingOf(context).top;
    final canPop = Navigator.of(context).canPop();
    final fg = brand ? Colors.white : p.textPrimary;
    final lead = topLevel
        ? HeaderIconButton(onBrand: brand, tooltip: tr('Menu'), onTap: onMenu, child: const BurgerIcon(color: Colors.white))
        : (canPop
            ? HeaderIconButton(onBrand: brand, icon: Icons.chevron_left_rounded, tooltip: tr('Back'), onTap: () => Navigator.of(context).maybePop())
            : null);
    final row = Row(
      children: [
        if (lead != null) ...[lead, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              FitText(
                tr(title),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tt.titleLarge!.copyWith(
                  color: fg,
                  fontSize: topLevel ? (brand ? 19 : 22) : 17,
                  fontWeight: topLevel ? FontWeight.w800 : FontWeight.w700,
                ),
              ),
              if (subtitle != null)
                FitText(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall!.copyWith(color: brand ? Colors.white.withValues(alpha: 0.82) : p.textMuted)),
            ],
          ),
        ),
        for (final a in actions) ...[const SizedBox(width: 8), a],
        if (topLevel) ...[
          const SizedBox(width: 8),
          HeaderIconButton(
            onBrand: brand,
            icon: Icons.search_rounded,
            tooltip: tr('Search'),
            onTap: PageScaffold.searchPage == null
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PageScaffold.searchPage!())),
          ),
          if (showBell && PageScaffold.bell != null) ...[const SizedBox(width: 8), PageScaffold.bell!(brand)],
        ],
      ],
    );
    return HeaderScope(
      onBrand: brand,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: (brand || p.isDark) ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(gradient: brand ? p.header : null),
          clipBehavior: Clip.hardEdge,
          child: Stack(
            children: [
              HeaderRibbon(color: brand ? Colors.white.withValues(alpha: 0.14) : p.primary.withValues(alpha: 0.07), top: top - 30),
              Padding(
                padding: EdgeInsets.fromLTRB(16, top + 8, 16, brand ? 34 : 10),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [row, if (bottom != null) bottom!]),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Screen frame: header, then the body on a rounded sheet.
class PageScaffold extends StatelessWidget {
  const PageScaffold({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
    this.isTab = false,
    this.floatingActionButton,
    this.bottom,
    this.tabs,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;

  /// Optional row under the title (segments, filters).
  final Widget? bottom;

  /// Segment tabs shown at the top of the page body (not in the header), the
  /// same way on every page.
  final Widget? tabs;

  /// Tab pages sit inside the shell (which owns the sidebar and bottom bar).
  final bool isTab;
  final Widget? floatingActionButton;

  /// Set by the shell: opens the sidebar from tab pages.
  static VoidCallback? menuHandler;

  /// Set by the app: the sidebar used by top-level pages opened from it.
  static Widget Function(String? activeId)? drawer;

  /// Set by the app: the search page and the notification bell.
  static Widget Function()? searchPage;
  static Widget Function(bool onBrand)? bell;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fromMenu = !isTab && TopLevelScope.of(context);
    final topLevel = isTab || fromMenu;
    final brand = ThemeManager.instance.headerStyle == HeaderStyle.brand;
    final overlap = brand ? 20.0 : 0.0;
    return Scaffold(
      backgroundColor: isTab ? Colors.transparent : p.ground,
      floatingActionButton: floatingActionButton,
      drawer: fromMenu && drawer != null ? drawer!(TopLevelScope.idOf(context)) : null,
      body: Builder(
        builder: (inner) => Column(
          children: [
            AppHeader(
              title: title,
              subtitle: subtitle,
              actions: actions,
              topLevel: topLevel,
              bottom: bottom,
              onMenu: isTab ? menuHandler : () => Scaffold.of(inner).openDrawer(),
            ),
            Expanded(
              child: Transform.translate(
                offset: Offset(0, -overlap),
                child: Container(
                  decoration: BoxDecoration(
                    color: p.ground,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(overlap > 0 ? 22 : 0)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  padding: EdgeInsets.only(top: overlap > 0 ? 6 : 0),
                  child: SafeArea(
                    top: false,
                    bottom: !isTab,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: tabs == null
                            ? child
                            : Column(
                                children: [
                                  Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 12), child: tabs),
                                  Expanded(child: child),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Sheets and dialogs
// =============================================================================

/// Keyboard-aware bottom sheet.
Future<T?> showAppSheet<T>(
    BuildContext context, {
      required String title,
      String? subtitle,
      required WidgetBuilder builder,
    }) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (ctx) => _SheetFrame(title: title, subtitle: subtitle, child: builder(ctx)),
  );
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.child, this.subtitle});
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(color: p.textMuted.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(4)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr(title), style: context.tt.titleLarge),
                        if (subtitle != null) Text(tr(subtitle!), style: context.tt.bodySmall),
                      ],
                    ),
                  ),
                  AppIconButton(icon: Icons.close_rounded, size: 36, onTap: () => Navigator.of(context).maybePop()),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + safeBottom),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact confirmation card: a round icon on top, a short title, one line
/// of detail and two equal buttons. [destructive] makes the icon and the
/// confirm button red (a bin icon by default); [warning] makes them amber.
Future<bool> showConfirmDialog(
    BuildContext context, {
      required String title,
      required String message,
      String? confirmLabel,
      String? cancelLabel,
      bool destructive = false,
      bool warning = false,
      IconData? icon,
    }) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    barrierColor: Colors.black.withValues(alpha: 0.5),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, __) {
      final p = ctx.pal;
      final verb = (confirmLabel ?? '').toLowerCase();
      final approve = !destructive && !warning && verb.startsWith('approve');
      final tone = destructive ? p.danger : (warning ? p.warning : (approve ? p.success : p.primary));
      final glyph = icon ?? _confirmIcon(verb, destructive: destructive, warning: warning);
      return Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            key: const ValueKey('confirm-dialog'),
            margin: const EdgeInsets.symmetric(horizontal: 32),
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 16),
            constraints: const BoxConstraints(maxWidth: 320),
            decoration: BoxDecoration(
              color: p.sheet,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.glassBorder),
              boxShadow: p.cardShadows,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: tone.withValues(alpha: 0.13),
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: tone.withValues(alpha: 0.08), spreadRadius: 6)],
                    ),
                    child: Icon(glyph, size: 27, color: tone),
                  ),
                  const SizedBox(height: 14),
                  Text(tr(title), textAlign: TextAlign.center, style: ctx.tt.titleMedium!.copyWith(fontWeight: FontWeight.w800)),
                  if (message.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(tr(message), textAlign: TextAlign.center, style: ctx.tt.bodySmall!.copyWith(color: p.textSecondary)),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _DialogButton(
                          label: cancelLabel ?? tr('Cancel'),
                          fill: p.textMuted.withValues(alpha: 0.12),
                          ink: p.textPrimary,
                          onTap: () => Navigator.of(ctx).pop(false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DialogButton(
                          label: confirmLabel ?? tr('Confirm'),
                          fill: tone,
                          ink: Colors.white,
                          onTap: () => Navigator.of(ctx).pop(true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween<double>(begin: 0.9, end: 1).animate(curved), child: child),
      );
    },
  );
  return result ?? false;
}

/// Picks the confirmation icon from the action's (English) label.
IconData _confirmIcon(String verb, {required bool destructive, required bool warning}) {
  if (verb.contains('delete') || verb.contains('remove')) return Icons.delete_outline_rounded;
  if (verb.contains('sign out')) return Icons.logout_rounded;
  if (verb.contains('withdraw')) return Icons.undo_rounded;
  if (verb.contains('cancel')) return Icons.event_busy_rounded;
  if (verb.contains('deactivate')) return Icons.block_rounded;
  if (verb.startsWith('approve')) return Icons.check_circle_outline_rounded;
  if (verb.startsWith('submit')) return Icons.send_rounded;
  if (verb.startsWith('switch')) return Icons.swap_horiz_rounded;
  if (destructive) return Icons.delete_outline_rounded;
  if (warning) return Icons.warning_amber_rounded;
  return Icons.help_outline_rounded;
}

class _DialogButton extends StatelessWidget {
  const _DialogButton({required this.label, required this.fill, required this.ink, required this.onTap});
  final String label;
  final Color fill;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: context.tt.labelLarge!.copyWith(color: ink, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
