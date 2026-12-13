import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Spacing tokens shared by every page.
class AppSpace {
  AppSpace._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Corner radius tokens: 12 controls, 16 cards, 28 sheets.
class AppRadius {
  AppRadius._();
  static const double sm = 12;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 28;
}

/// Every colour the UI uses. Pages read it with `context.pal`.
///
/// Some names (glassFill, orbA...) are kept from the first version of the app
/// so older screens keep compiling; they now hold flat, professional values.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
    required this.ground,
    required this.surface,
    required this.hairline,
    required this.primary,
    required this.primarySoft,
    required this.onPrimary,
    required this.secondary,
    required this.accent,
    required this.accentSoft,
    required this.violet,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.gradient,
  });

  final Brightness brightness;

  /// Page background.
  final Color ground;

  /// Cards, sheets, bars.
  final Color surface;

  /// 1 px borders and dividers.
  final Color hairline;

  /// Brand colour and its light tint (selected chips, icon tiles).
  final Color primary;
  final Color primarySoft;
  final Color onPrimary;
  final Color secondary;

  /// Orange accent from the logo: badges, "new", today.
  final Color accent;
  final Color accentSoft;
  final Color violet;

  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;

  /// Brand gradient: header, punch card, sidebar header, login.
  final List<Color> gradient;

  bool get isDark => brightness == Brightness.dark;

  // ---- names kept for older screens -------------------------------------
  Color get bgTop => ground;
  Color get bgBottom => ground;
  Color get orbA => primary;
  Color get orbB => violet;
  Color get glassFill => surface;
  Color get glassHighlight => surface;
  Color get glassBorder => hairline;
  Color get sheet => surface;
  Color get orange => accent;
  Color get shadowDark => isDark ? const Color(0x66000000) : const Color(0x140A2A5E);
  Color get shadowLight => Colors.transparent;

  /// Tinted background for a status colour.
  Color soft(Color c) => Color.alphaBlend(c.withValues(alpha: isDark ? 0.18 : 0.10), surface);

  LinearGradient get brand => LinearGradient(colors: [primary, primary]);

  LinearGradient get header => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradient,
      );

  LinearGradient get background => LinearGradient(colors: [ground, ground]);

  /// Soft card elevation: almost flat at rest.
  List<BoxShadow> get cardShadows => [
        BoxShadow(color: isDark ? const Color(0x33000000) : const Color(0x0A101828), blurRadius: 2, offset: const Offset(0, 1)),
        BoxShadow(color: isDark ? const Color(0x22000000) : const Color(0x0F101828), blurRadius: 8, offset: const Offset(0, 2)),
      ];

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      ground: l(ground, other.ground),
      surface: l(surface, other.surface),
      hairline: l(hairline, other.hairline),
      primary: l(primary, other.primary),
      primarySoft: l(primarySoft, other.primarySoft),
      onPrimary: l(onPrimary, other.onPrimary),
      secondary: l(secondary, other.secondary),
      accent: l(accent, other.accent),
      accentSoft: l(accentSoft, other.accentSoft),
      violet: l(violet, other.violet),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textMuted: l(textMuted, other.textMuted),
      success: l(success, other.success),
      warning: l(warning, other.warning),
      danger: l(danger, other.danger),
      info: l(info, other.info),
      gradient: t < 0.5 ? gradient : other.gradient,
    );
  }
}

/// A colour preset. Each has a light and a dark version.
class AppThemePreset {
  const AppThemePreset({
    required this.id,
    required this.name,
    required this.primary,
    required this.primaryDark,
    required this.gradient,
    required this.gradientDark,
    this.accent = const Color(0xFFF97316),
  });

  final String id;
  final String name;
  final Color primary;
  final Color primaryDark;
  final List<Color> gradient;
  final List<Color> gradientDark;
  final Color accent;

  AppPalette palette(Brightness b) {
    final dark = b == Brightness.dark;
    if (!dark) {
      return AppPalette(
        brightness: b,
        ground: const Color(0xFFF4F7FB),
        surface: Colors.white,
        hairline: const Color(0xFFE6EBF2),
        primary: primary,
        primarySoft: Color.alphaBlend(primary.withValues(alpha: 0.10), Colors.white),
        onPrimary: Colors.white,
        secondary: gradient.last,
        accent: accent,
        accentSoft: Color.alphaBlend(accent.withValues(alpha: 0.12), Colors.white),
        violet: const Color(0xFF6D3FE0),
        textPrimary: const Color(0xFF0B1B33),
        textSecondary: const Color(0xFF3C4A60),
        textMuted: const Color(0xFF5B6B82),
        success: const Color(0xFF13804A),
        warning: const Color(0xFFB45309),
        danger: const Color(0xFFC81E1E),
        info: const Color(0xFF1D5FD1),
        gradient: gradient,
      );
    }
    const surface = Color(0xFF111A2B);
    return AppPalette(
      brightness: b,
      ground: const Color(0xFF0A111E),
      surface: surface,
      hairline: const Color(0xFF22304A),
      primary: primaryDark,
      primarySoft: Color.alphaBlend(primaryDark.withValues(alpha: 0.16), surface),
      onPrimary: const Color(0xFF0A111E),
      secondary: gradientDark.last,
      accent: const Color(0xFFFB923C),
      accentSoft: Color.alphaBlend(const Color(0xFFFB923C).withValues(alpha: 0.16), surface),
      violet: const Color(0xFFA78BFA),
      textPrimary: const Color(0xFFE7EDF7),
      textSecondary: const Color(0xFFC0CCDD),
      textMuted: const Color(0xFF93A3BD),
      success: const Color(0xFF4ADE80),
      warning: const Color(0xFFFBBF24),
      danger: const Color(0xFFF87171),
      info: const Color(0xFF7DB4FF),
      gradient: gradientDark,
    );
  }
}

enum AppThemeMode { light, dark, system }

enum HeaderStyle { brand, transparent }

/// Theme presets, mode, header style and text size, saved on the device.
class ThemeManager extends ChangeNotifier with WidgetsBindingObserver {
  ThemeManager._();
  static final ThemeManager instance = ThemeManager._();

  /// Tests switch this off so no font is fetched.
  static bool useBrandFont = true;

  static const List<AppThemePreset> presets = [
    AppThemePreset(
      id: 'cobalt',
      name: 'Cobalt',
      primary: Color(0xFF0A66E8),
      primaryDark: Color(0xFF6AA8FF),
      gradient: [Color(0xFF00B8F5), Color(0xFF0A66E8), Color(0xFF3B3FD8)],
      gradientDark: [Color(0xFF0B4FB0), Color(0xFF1B2F7A), Color(0xFF1A1F4D)],
    ),
    AppThemePreset(
      id: 'indigo',
      name: 'Indigo',
      primary: Color(0xFF4F46E5),
      primaryDark: Color(0xFF8B87FF),
      gradient: [Color(0xFF6366F1), Color(0xFF4338CA)],
      gradientDark: [Color(0xFF312E81), Color(0xFF1E1B4B)],
    ),
    AppThemePreset(
      id: 'teal',
      name: 'Teal',
      primary: Color(0xFF0F8A7E),
      primaryDark: Color(0xFF2DD4BF),
      gradient: [Color(0xFF14B8A6), Color(0xFF0F766E)],
      gradientDark: [Color(0xFF115E59), Color(0xFF0B2E2C)],
    ),
    AppThemePreset(
      id: 'sunrise',
      name: 'Sunrise',
      primary: Color(0xFFEA580C),
      primaryDark: Color(0xFFFB923C),
      gradient: [Color(0xFFFB923C), Color(0xFFEA580C), Color(0xFFC2410C)],
      gradientDark: [Color(0xFF9A3412), Color(0xFF431407)],
      accent: Color(0xFF0A66E8),
    ),
    AppThemePreset(
      id: 'graphite',
      name: 'Graphite',
      primary: Color(0xFF334155),
      primaryDark: Color(0xFFA5B4CB),
      gradient: [Color(0xFF475569), Color(0xFF0F172A)],
      gradientDark: [Color(0xFF334155), Color(0xFF0F172A)],
    ),
    AppThemePreset(
      id: 'midnight',
      name: 'Midnight',
      primary: Color(0xFF1E3A8A),
      primaryDark: Color(0xFF6AA8FF),
      gradient: [Color(0xFF1E3A8A), Color(0xFF0B1220)],
      gradientDark: [Color(0xFF1E3A8A), Color(0xFF0B1220)],
    ),
  ];

  static const _kPreset = 'theme_preset';
  static const _kMode = 'theme_mode';
  static const _kHeader = 'theme_header';
  static const _kScale = 'text_scale';

  AppThemePreset _preset = presets.first;
  AppThemeMode _mode = AppThemeMode.light;
  HeaderStyle _header = HeaderStyle.brand;
  double _textScale = 1.0;
  ThemeData? _data;

  AppThemePreset get current => _preset;
  AppThemeMode get mode => _mode;
  HeaderStyle get headerStyle => _header;
  double get textScale => _textScale;

  Brightness get brightness {
    switch (_mode) {
      case AppThemeMode.light:
        return Brightness.light;
      case AppThemeMode.dark:
        return Brightness.dark;
      case AppThemeMode.system:
        return WidgetsBinding.instance.platformDispatcher.platformBrightness;
    }
  }

  AppPalette get palette => _preset.palette(brightness);
  ThemeData get themeData => _data ??= AppTheme.build(palette);

  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getString(_kPreset);
      _preset = presets.firstWhere((p) => p.id == id, orElse: () => presets.first);
      _mode = AppThemeMode.values.firstWhere((m) => m.name == prefs.getString(_kMode), orElse: () => AppThemeMode.light);
      _header = HeaderStyle.values.firstWhere((m) => m.name == prefs.getString(_kHeader), orElse: () => HeaderStyle.brand);
      _textScale = prefs.getDouble(_kScale) ?? 1.0;
    } catch (_) {}
    _data = null;
  }

  @override
  void didChangePlatformBrightness() {
    if (_mode == AppThemeMode.system) {
      _data = null;
      notifyListeners();
    }
  }

  Future<void> _save(void Function(SharedPreferences) w) async {
    _data = null;
    notifyListeners();
    try {
      w(await SharedPreferences.getInstance());
    } catch (_) {}
  }

  Future<void> select(AppThemePreset preset) async {
    if (preset.id == _preset.id) return;
    _preset = preset;
    await _save((p) => p.setString(_kPreset, preset.id));
  }

  Future<void> setMode(AppThemeMode m) async {
    _mode = m;
    await _save((p) => p.setString(_kMode, m.name));
  }

  Future<void> setHeaderStyle(HeaderStyle h) async {
    _header = h;
    await _save((p) => p.setString(_kHeader, h.name));
  }

  /// 0.9 small, 1.0 default, 1.15 large.
  Future<void> setTextScale(double s) async {
    _textScale = s;
    await _save((p) => p.setDouble(_kScale, s));
  }
}

/// Builds Material [ThemeData] from a palette.
class AppTheme {
  AppTheme._();

  static TextTheme _text(AppPalette p) {
    final t = TextTheme(
      displaySmall: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.6, height: 1.15, color: p.textPrimary),
      headlineSmall: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.3, color: p.textPrimary),
      titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: p.textPrimary),
      titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.textPrimary),
      titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: p.textPrimary),
      bodyLarge: TextStyle(fontSize: 15, height: 1.45, color: p.textPrimary),
      bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: p.textSecondary),
      bodySmall: TextStyle(fontSize: 12, height: 1.4, color: p.textMuted),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.textPrimary),
      labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.textSecondary),
      labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: p.textMuted),
    );
    if (!ThemeManager.useBrandFont) return t;
    return GoogleFonts.plusJakartaSansTextTheme(t);
  }

  static ThemeData build(AppPalette p) {
    final text = _text(p);
    final scheme = ColorScheme(
      brightness: p.brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      secondary: p.secondary,
      onSecondary: p.onPrimary,
      error: p.danger,
      onError: Colors.white,
      surface: p.surface,
      onSurface: p.textPrimary,
      outline: p.hairline,
    );

    OutlineInputBorder border(Color c, [double w = 1.2]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: c, width: w),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.ground,
      canvasColor: p.surface,
      textTheme: text,
      primaryTextTheme: text,
      fontFamily: ThemeManager.useBrandFont ? GoogleFonts.plusJakartaSans().fontFamily : null,
      dividerColor: p.hairline,
      dividerTheme: DividerThemeData(color: p.hairline, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: p.textSecondary, size: 22),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.primary,
        selectionColor: p.primary.withValues(alpha: 0.25),
        selectionHandleColor: p.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: border(p.hairline),
        enabledBorder: border(p.hairline),
        focusedBorder: border(p.primary, 1.6),
        errorBorder: border(p.danger),
        focusedErrorBorder: border(p.danger, 1.6),
        disabledBorder: border(p.hairline),
        labelStyle: TextStyle(color: p.textMuted, fontSize: 14),
        floatingLabelStyle: TextStyle(color: p.primary, fontWeight: FontWeight.w600),
        hintStyle: TextStyle(color: p.textMuted, fontSize: 14),
        errorStyle: TextStyle(color: p.danger),
        prefixIconColor: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.focused) ? p.primary : p.textMuted),
        suffixIconColor: p.textMuted,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: p.primary, textStyle: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.onPrimary : p.textMuted),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.primary : p.hairline),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.transparent, surfaceTintColor: Colors.transparent, elevation: 0),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.isDark ? p.surface : p.textPrimary,
        contentTextStyle: TextStyle(color: p.isDark ? p.textPrimary : Colors.white, fontSize: 14),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: p.primary,
        headerForegroundColor: p.onPrimary,
      ),
      timePickerTheme: TimePickerThemeData(backgroundColor: p.surface),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md), side: BorderSide(color: p.hairline)),
      ),
      extensions: [p],
    );
  }
}

extension AppContext on BuildContext {
  AppPalette get pal => Theme.of(this).extension<AppPalette>()!;
  TextTheme get tt => Theme.of(this).textTheme;
}
