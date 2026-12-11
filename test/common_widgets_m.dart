import 'dart:async';

import 'package:flutter/material.dart';

import '../config/api_service.dart';
import 'theme_manager.dart';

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

  static String humanize(String s) => Json.humanize(s);

  static String monthName(int m) => _months[(m - 1) % 12];
  static String monthShort(int m) => _short[(m - 1) % 12];
  static String weekdayShort(DateTime d) => _weekdays[d.weekday - 1];
  static List<String> get weekdayLabels => _weekdays;

  /// 14 Nov 2026
  static String date(DateTime? d) =>
      d == null ? '—' : '${d.day} ${_short[d.month - 1]} ${d.year}';

  /// 14 Nov
  static String dayMonth(DateTime? d) => d == null ? '—' : '${d.day} ${_short[d.month - 1]}';

  /// November 2026
  static String monthYear(DateTime d) => '${_months[d.month - 1]} ${d.year}';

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

/// Soft ambient lighting behind every screen. Static (no battery use).
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final size = MediaQuery.sizeOf(context);
    final strength = p.isDark ? 0.34 : 0.26;
    return SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: p.background),
        child: Stack(
          children: [
            Positioned(top: -size.width * 0.35, right: -size.width * 0.3, child: _orb(p.orbA, size.width * 0.95, strength)),
            Positioned(bottom: -size.width * 0.4, left: -size.width * 0.35, child: _orb(p.orbB, size.width * 1.05, strength * 0.85)),
            Positioned(top: size.height * 0.38, left: -size.width * 0.3, child: _orb(p.primary, size.width * 0.6, strength * 0.4)),
          ],
        ),
      ),
    );
  }

  Widget _orb(Color color, double size, double alpha) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

/// Glass + subtle neumorphic surface.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.onTap,
    this.radius = AppRadius.lg,
    this.margin,
    this.gradient,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;
  final EdgeInsetsGeometry? margin;
  final Gradient? gradient;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget card = Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: gradient ??
            LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p.glassHighlight, p.glassFill],
            ),
        border: Border.all(color: borderColor ?? p.glassBorder),
        boxShadow: p.cardShadows,
      ),
      child: Padding(padding: padding, child: child),
    );
    if (onTap != null) card = Pressable(onTap: onTap, child: card);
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

class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expanded = true,
    this.height = 54,
    this.trailingIcon,
    this.fontSize = 16,
    this.horizontalPadding = 24,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Icon drawn after the label (e.g. an arrow).
  final IconData? trailingIcon;
  final double fontSize;
  final double horizontalPadding;
  final bool loading;
  final bool expanded;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final enabled = onPressed != null && !loading;
    return Pressable(
      onTap: enabled ? onPressed : null,
      child: AnimatedOpacity(
        opacity: enabled || loading ? 1 : 0.5,
        duration: const Duration(milliseconds: 150),
        child: Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          decoration: BoxDecoration(
            gradient: p.brand,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(color: p.primary.withValues(alpha: 0.34), blurRadius: 18, offset: const Offset(0, 8)),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0)],
              stops: const [0, 0.55],
            ),
          ),
          child: Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading)
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: p.onPrimary),
                )
              else if (icon != null)
                Icon(icon, size: 20, color: p.onPrimary),
              if (loading || icon != null) const SizedBox(width: 10),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.labelLarge!.copyWith(color: p.onPrimary, fontSize: fontSize),
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 8),
                Icon(trailingIcon, size: 20, color: p.onPrimary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Secondary glass button.
class SoftButton extends StatelessWidget {
  const SoftButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.danger = false,
    this.expanded = true,
    this.height = 48,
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
    final color = danger ? p.danger : p.primary;
    return Pressable(
      onTap: onPressed,
      child: Opacity(
        opacity: onPressed == null ? 0.5 : 1,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 19, color: color), const SizedBox(width: 8)],
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.labelLarge!.copyWith(color: color, fontSize: 14.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({super.key, required this.icon, required this.onTap, this.size = 44, this.tooltip, this.color});
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final String? tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final btn = Pressable(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: p.glassFill,
          border: Border.all(color: p.glassBorder),
        ),
        child: Icon(icon, size: size * 0.45, color: color ?? p.textPrimary),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

/// Gradient floating action button.
class GradientFab extends StatelessWidget {
  const GradientFab({super.key, required this.label, required this.icon, required this.onPressed});
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    // Compact pill so it does not cover the content behind it.
    return GradientButton(
      label: label,
      icon: icon,
      onPressed: onPressed,
      expanded: false,
      height: 42,
      fontSize: 14,
      horizontalPadding: 16,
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
        labelText: label,
        hintText: hint,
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
        child: Text(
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
          color: selected ? p.primary.withValues(alpha: 0.14) : p.glassFill,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: selected ? p.primary.withValues(alpha: 0.6) : p.glassBorder),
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
    this.initialPickerDate,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;
  final String? errorText;
  final DateTime? initialPickerDate;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        var initial = value ?? initialPickerDate ?? DateTime.now();
        if (initial.isBefore(firstDate)) initial = firstDate;
        if (initial.isAfter(lastDate)) initial = lastDate;
        final d = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: firstDate,
          lastDate: lastDate,
        );
        if (d != null) onChanged(d);
      },
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          prefixIcon: const Icon(Icons.calendar_month_rounded, size: 21),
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
    this.initialPickerDate,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;
  final String? errorText;
  final DateTime? initialPickerDate;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        var initial = value ?? initialPickerDate ?? DateTime.now();
        if (initial.isBefore(firstDate)) initial = firstDate;
        if (initial.isAfter(lastDate)) initial = lastDate;
        final d = await showDatePicker(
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
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label ?? autoLabel,
        style: context.tt.labelSmall!.copyWith(color: color, fontSize: dense ? 10.5 : 11.5, letterSpacing: 0.2),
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
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
      child: Row(
        children: [
          Expanded(child: Text(title, style: context.tt.titleMedium)),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Text(action!, style: context.tt.labelMedium!.copyWith(color: context.pal.primary)),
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
                Text(label, style: context.tt.labelMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(caption ?? ' ', style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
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
            child: Text(label, style: context.tt.bodyMedium!.copyWith(color: p.textMuted)),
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
      decoration: BoxDecoration(gradient: p.brand, shape: BoxShape.circle),
      child: Text(
        Fmt.initials(name),
        style: TextStyle(color: p.onPrimary, fontWeight: FontWeight.w800, fontSize: size * 0.36),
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
        color: c.withValues(alpha: 0.16),
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: v),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => FractionallySizedBox(
            widthFactor: t,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(height),
                gradient: LinearGradient(colors: [c, Color.lerp(c, Colors.white, 0.25)!]),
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

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.height = 16, this.width, this.radius = 10});
  final double height;
  final double? width;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: context.pal.textMuted.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(radius),
      ),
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
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.primary.withValues(alpha: 0.12),
                border: Border.all(color: p.primary.withValues(alpha: 0.25)),
              ),
              child: Icon(icon, size: 34, color: p.primary),
            ),
            const SizedBox(height: 16),
            Text(title, style: context.tt.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, style: context.tt.bodyMedium, textAlign: TextAlign.center),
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
          : SoftButton(label: 'Try again', icon: Icons.refresh_rounded, expanded: false, onPressed: onRetry),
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
  final now = DateTime.now();
  if (message == _lastSnack && now.difference(_lastSnackAt) < const Duration(seconds: 2)) return;
  _lastSnack = message;
  _lastSnackAt = now;
  final p = context.pal;
  final c = error ? p.danger : p.success;
  final messenger = appMessengerKey.currentState ?? ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.sheet,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        duration: Duration(seconds: error ? 5 : 3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: c.withValues(alpha: 0.5)),
        ),
        content: Row(
          children: [
            Icon(error ? Icons.error_rounded : Icons.check_circle_rounded, color: c, size: 22),
            const SizedBox(width: 12),
            Expanded(child: Text(message, style: context.tt.titleSmall)),
          ],
        ),
      ),
    );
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
      backgroundColor: p.sheet,
      child: shown,
    );
  }
}

// =============================================================================
// Layout helpers
// =============================================================================

/// Pill segmented control with a sliding indicator.
class SegmentTabs extends StatelessWidget {
  const SegmentTabs({super.key, required this.labels, required this.index, required this.onChanged});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.glassFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.glassBorder),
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
                    gradient: p.brand,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [BoxShadow(color: p.primary.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))],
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
                              color: i == index ? p.onPrimary : p.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                            child: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis),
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
class FilterChipsRow<T> extends StatelessWidget {
  const FilterChipsRow({super.key, required this.options, required this.selected, required this.onSelected});
  final List<PickerOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final o = options[i];
          final on = o.value == selected;
          return Pressable(
            onTap: () => onSelected(o.value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? p.primary.withValues(alpha: 0.2) : p.glassFill,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: on ? p.primary : p.glassBorder, width: on ? 1.4 : 1),
              ),
              child: Text(
                o.label,
                style: context.tt.labelMedium!.copyWith(color: on ? p.textPrimary : p.textSecondary),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Soft wave along the bottom edge of a gradient header.
class AppWaveClipper extends CustomClipper<Path> {
  const AppWaveClipper();

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..lineTo(0, h - 26)
      ..cubicTo(w * 0.22, h + 2, w * 0.45, h - 40, w * 0.68, h - 14)
      ..cubicTo(w * 0.82, h, w * 0.93, h - 20, w, h - 34)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Screen frame: ambient background, safe areas, header and constrained body.
/// Page title style.
/// true  = coloured gradient banner with a wavy bottom edge (login-style).
/// false = compact flat title row on the plain background (the original look).
const bool kGradientPageHeader = false;

/// App-wide top bar (flat, Naukri-style): plain leading icon (menu or back),
/// a single title, optional subtitle and trailing actions, with a hairline
/// divider underneath. Used by every page so the header looks the same
/// everywhere, including the dashboard.
class AppTopBar extends StatelessWidget {
  const AppTopBar({
    super.key,
    this.title,
    this.titleWidget,
    this.subtitle,
    this.onMenu,
    this.onBack,
    this.actions = const [],
    this.onTitleTap,
  });

  final String? title;
  final Widget? titleWidget;
  final String? subtitle;
  final VoidCallback? onMenu;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final VoidCallback? onTitleTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final leadingIcon = onBack != null ? Icons.arrow_back_rounded : (onMenu != null ? Icons.menu_rounded : null);
    final titleBlock = titleWidget ??
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title ?? '', style: context.tt.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (subtitle != null)
              Text(subtitle!, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        );
    return Container(
      height: 58,
      padding: const EdgeInsets.fromLTRB(0, 0, 12, 0),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.glassBorder))),
      child: Row(
        children: [
          if (leadingIcon != null)
            Padding(
              padding: const EdgeInsets.only(left: 8, right: 4),
              child: AppIconButton(
                icon: leadingIcon,
                size: 42,
                tooltip: onBack != null ? 'Back' : 'Menu',
                onTap: onBack ?? onMenu,
              ),
            )
          else
            const SizedBox(width: 16),
          Expanded(
            child: onTitleTap == null
                ? Align(alignment: Alignment.centerLeft, child: titleBlock)
                : Pressable(onTap: onTitleTap, child: Align(alignment: Alignment.centerLeft, child: titleBlock)),
          ),
          for (final a in actions) ...[const SizedBox(width: 8), a],
        ],
      ),
    );
  }
}

class PageScaffold extends StatelessWidget {
  const PageScaffold({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
    this.isTab = false,
    this.floatingActionButton,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;

  /// Tab pages sit inside the shell (which paints the background and nav bar).
  final bool isTab;
  final Widget? floatingActionButton;

  /// Set by the app shell: opens the side menu. Tab pages show a burger icon
  /// while this is set.
  static VoidCallback? menuHandler;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final canPop = !isTab && Navigator.of(context).canPop();
    final menu = isTab ? menuHandler : null;
    final top = MediaQuery.paddingOf(context).top;
    final Color? onHeader = kGradientPageHeader ? Colors.white : null;
    final header = Padding(
      padding: EdgeInsets.fromLTRB(16, kGradientPageHeader ? 8 : 10, 16, kGradientPageHeader ? 0 : 10),
      child: Row(
        children: [
          if (canPop) ...[
            AppIconButton(
                icon: Icons.arrow_back_ios_new_rounded,
                color: kGradientPageHeader ? p.primary : null,
                onTap: () => Navigator.of(context).maybePop()),
            const SizedBox(width: 12),
          ] else if (menu != null) ...[
            AppIconButton(icon: Icons.menu_rounded, color: kGradientPageHeader ? p.primary : null, tooltip: 'Menu', onTap: menu),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: onHeader == null ? context.tt.headlineSmall : context.tt.headlineSmall!.copyWith(color: onHeader),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                if (subtitle != null)
                  Text(subtitle!,
                      style: onHeader == null ? context.tt.bodySmall : context.tt.bodySmall!.copyWith(color: onHeader.withValues(alpha: 0.82)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          for (final a in actions) ...[const SizedBox(width: 8), a],
        ],
      ),
    );

    final Widget content;
    if (kGradientPageHeader) {
      // Gradient banner (same colours and wavy bottom edge as the login screen).
      final banner = ClipPath(
        clipper: const AppWaveClipper(),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.only(top: top, bottom: 36),
          decoration: BoxDecoration(gradient: p.header),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: header),
          ),
        ),
      );
      content = Column(
        children: [
          banner,
          const SizedBox(height: 12),
          Expanded(
            child: SafeArea(
              top: false,
              bottom: !isTab,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: child),
              ),
            ),
          ),
        ],
      );
    } else {
      content = SafeArea(
        bottom: !isTab,
        child: Column(
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: AppTopBar(
                  title: title,
                  subtitle: subtitle,
                  onBack: canPop ? () => Navigator.of(context).maybePop() : null,
                  onMenu: menu,
                  actions: actions,
                ),
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: child),
              ),
            ),
          ],
        ),
      );
    }

    if (isTab) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: floatingActionButton,
        body: content,
      );
    }
    return Scaffold(
      backgroundColor: context.pal.bgBottom,
      floatingActionButton: floatingActionButton,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientBackground()),
          content,
        ],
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
          color: p.sheet,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          border: Border.all(color: p.glassBorder),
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
                        Text(title, style: context.tt.titleLarge),
                        if (subtitle != null) Text(subtitle!, style: context.tt.bodySmall),
                      ],
                    ),
                  ),
                  AppIconButton(icon: Icons.close_rounded, size: 38, onTap: () => Navigator.of(context).maybePop()),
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

Future<bool> showConfirmDialog(
    BuildContext context, {
      required String title,
      required String message,
      String confirmLabel = 'Confirm',
      String cancelLabel = 'Cancel',
      bool destructive = false,
    }) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    barrierColor: Colors.black.withValues(alpha: 0.55),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (ctx, _, __) {
      final p = ctx.pal;
      return Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 28),
            padding: const EdgeInsets.all(22),
            constraints: const BoxConstraints(maxWidth: 420),
            decoration: BoxDecoration(
              color: p.sheet,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: p.glassBorder),
              boxShadow: p.cardShadows,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ctx.tt.titleLarge),
                const SizedBox(height: 8),
                Text(message, style: ctx.tt.bodyMedium),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(child: SoftButton(label: cancelLabel, onPressed: () => Navigator.of(ctx).pop(false))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: destructive
                          ? SoftButton(label: confirmLabel, danger: true, onPressed: () => Navigator.of(ctx).pop(true))
                          : GradientButton(label: confirmLabel, height: 48, onPressed: () => Navigator.of(ctx).pop(true)),
                    ),
                  ],
                ),
              ],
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
