import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Spacing and radius tokens shared by every page.
class AppSpace {
  AppSpace._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

class AppRadius {
  AppRadius._();
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
}

/// Every colour the UI uses. Pages read it with `context.pal`.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
    required this.bgTop,
    required this.bgBottom,
    required this.orbA,
    required this.orbB,
    required this.surface,
    required this.glassFill,
    required this.glassHighlight,
    required this.glassBorder,
    required this.sheet,
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.onPrimary,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.shadowDark,
    required this.shadowLight,
    this.headerColors,
    this.brandColors,
  });

  /// Optional header gradient (screen headers). Falls back to primary -> secondary.
  final List<Color>? headerColors;

  /// Optional button gradient. Falls back to primary -> secondary.
  final List<Color>? brandColors;

  final Brightness brightness;
  final Color bgTop;
  final Color bgBottom;
  final Color orbA;
  final Color orbB;
  final Color surface;
  final Color glassFill;
  final Color glassHighlight;
  final Color glassBorder;
  final Color sheet;
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color onPrimary;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color shadowDark;
  final Color shadowLight;

  bool get isDark => brightness == Brightness.dark;

  Color get orange => Color.lerp(warning, danger, 0.45)!;

  LinearGradient get brand => LinearGradient(
        begin: brandColors == null ? Alignment.topLeft : Alignment.centerLeft,
        end: brandColors == null ? Alignment.bottomRight : Alignment.centerRight,
        colors: brandColors ?? [primary, secondary],
      );

  /// Gradient painted behind every screen header.
  LinearGradient get header => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: headerColors ?? [primary, secondary],
      );

  LinearGradient get background => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [bgTop, bgBottom],
      );

  List<BoxShadow> get cardShadows => [
        BoxShadow(color: shadowDark, blurRadius: 26, offset: const Offset(0, 12)),
        BoxShadow(color: shadowLight, blurRadius: 10, offset: const Offset(-3, -3)),
      ];

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      bgTop: l(bgTop, other.bgTop),
      bgBottom: l(bgBottom, other.bgBottom),
      orbA: l(orbA, other.orbA),
      orbB: l(orbB, other.orbB),
      surface: l(surface, other.surface),
      glassFill: l(glassFill, other.glassFill),
      glassHighlight: l(glassHighlight, other.glassHighlight),
      glassBorder: l(glassBorder, other.glassBorder),
      sheet: l(sheet, other.sheet),
      primary: l(primary, other.primary),
      secondary: l(secondary, other.secondary),
      accent: l(accent, other.accent),
      onPrimary: l(onPrimary, other.onPrimary),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textMuted: l(textMuted, other.textMuted),
      success: l(success, other.success),
      warning: l(warning, other.warning),
      danger: l(danger, other.danger),
      info: l(info, other.info),
      shadowDark: l(shadowDark, other.shadowDark),
      shadowLight: l(shadowLight, other.shadowLight),
      headerColors: t < 0.5 ? headerColors : other.headerColors,
      brandColors: t < 0.5 ? brandColors : other.brandColors,
    );
  }
}

/// The theme presets. Each one is designed separately, not a recolour.
class AppPalettes {
  AppPalettes._();

  /// Reference design: soft mint/lavender canvas, white cards and a
  /// blue -> purple header. Colours: #9B5CF6 #3B82F6 #14B8A6 #A5F3D0 #E9D5FF.
  static const lumina = AppPalette(
    brightness: Brightness.light,
    bgTop: Color(0xFFD9F8EE),
    bgBottom: Color(0xFFE9E0FB),
    orbA: Color(0xFFA5F3D0),
    orbB: Color(0xFFE9D5FF),
    surface: Color(0xFFFFFFFF),
    glassFill: Color(0xFFFFFFFF),
    glassHighlight: Color(0xFFFFFFFF),
    glassBorder: Color(0xFFEFEAFB),
    sheet: Color(0xFFFAF8FF),
    primary: Color(0xFF9B5CF6),
    secondary: Color(0xFF3B82F6),
    accent: Color(0xFF14B8A6),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF1E2340),
    textSecondary: Color(0xFF555C7A),
    textMuted: Color(0xFF8B91AA),
    success: Color(0xFF16A34A),
    warning: Color(0xFFF59E0B),
    danger: Color(0xFFEF4444),
    info: Color(0xFF3B82F6),
    shadowDark: Color(0x1F7C4DFF),
    shadowLight: Color(0x00FFFFFF),
    headerColors: [Color(0xFF14B8A6), Color(0xFF3B82F6), Color(0xFF9B5CF6)],
    brandColors: [Color(0xFF14B8A6), Color(0xFF9B5CF6)],
  );

  static const midnight = AppPalette(
    brightness: Brightness.dark,
    bgTop: Color(0xFF0A0F1F),
    bgBottom: Color(0xFF141C3A),
    orbA: Color(0xFF4F6BFF),
    orbB: Color(0xFF9B5CFF),
    surface: Color(0xFF161E3A),
    glassFill: Color(0x12FFFFFF),
    glassHighlight: Color(0x1FFFFFFF),
    glassBorder: Color(0x22FFFFFF),
    sheet: Color(0xFF131A34),
    primary: Color(0xFF7C93FF),
    secondary: Color(0xFFA06CFF),
    accent: Color(0xFF3DD6F5),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFF2F5FF),
    textSecondary: Color(0xFFAEB8D9),
    textMuted: Color(0xFF7683AA),
    success: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFFB7185),
    info: Color(0xFF60A5FA),
    shadowDark: Color(0x66000000),
    shadowLight: Color(0x0AFFFFFF),
  );

  static const obsidian = AppPalette(
    brightness: Brightness.dark,
    bgTop: Color(0xFF08080A),
    bgBottom: Color(0xFF18161B),
    orbA: Color(0xFFF5B544),
    orbB: Color(0xFFE8795B),
    surface: Color(0xFF1C1A20),
    glassFill: Color(0x10FFFFFF),
    glassHighlight: Color(0x1CFFF3D6),
    glassBorder: Color(0x26FFE6B0),
    sheet: Color(0xFF19171C),
    primary: Color(0xFFF5B544),
    secondary: Color(0xFFE8895B),
    accent: Color(0xFFFFD98A),
    onPrimary: Color(0xFF1E1405),
    textPrimary: Color(0xFFF7F3EA),
    textSecondary: Color(0xFFC4BCAA),
    textMuted: Color(0xFF8B8576),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    info: Color(0xFF7DB4FF),
    shadowDark: Color(0x80000000),
    shadowLight: Color(0x08FFFFFF),
  );

  static const aurora = AppPalette(
    brightness: Brightness.dark,
    bgTop: Color(0xFF031316),
    bgBottom: Color(0xFF0B2C2F),
    orbA: Color(0xFF14B8A6),
    orbB: Color(0xFF3B82F6),
    surface: Color(0xFF0F2A2D),
    glassFill: Color(0x12FFFFFF),
    glassHighlight: Color(0x1FCCFFF5),
    glassBorder: Color(0x28B8FFF0),
    sheet: Color(0xFF0C2427),
    primary: Color(0xFF2DD4BF),
    secondary: Color(0xFF38BDF8),
    accent: Color(0xFFA7F3D0),
    onPrimary: Color(0xFF03211F),
    textPrimary: Color(0xFFEAFBF8),
    textSecondary: Color(0xFFA5CFCB),
    textMuted: Color(0xFF6E9996),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFACC15),
    danger: Color(0xFFFB7185),
    info: Color(0xFF67E8F9),
    shadowDark: Color(0x73000000),
    shadowLight: Color(0x08FFFFFF),
  );

  static const pearl = AppPalette(
    brightness: Brightness.light,
    bgTop: Color(0xFFF7F9FE),
    bgBottom: Color(0xFFE4ECFA),
    orbA: Color(0xFF7BA0FF),
    orbB: Color(0xFFB79CFF),
    surface: Color(0xFFFFFFFF),
    glassFill: Color(0xB8FFFFFF),
    glassHighlight: Color(0xF0FFFFFF),
    glassBorder: Color(0xCCFFFFFF),
    sheet: Color(0xFFF8FAFF),
    primary: Color(0xFF3B66F5),
    secondary: Color(0xFF7048F0),
    accent: Color(0xFF0EA5E9),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF8492A6),
    success: Color(0xFF16A34A),
    warning: Color(0xFFD97706),
    danger: Color(0xFFDC2626),
    info: Color(0xFF2563EB),
    shadowDark: Color(0x221E2A5A),
    shadowLight: Color(0xCCFFFFFF),
  );

  static const sandstone = AppPalette(
    brightness: Brightness.light,
    bgTop: Color(0xFFFCF7EF),
    bgBottom: Color(0xFFF1E4D0),
    orbA: Color(0xFFF0A860),
    orbB: Color(0xFFE98A6C),
    surface: Color(0xFFFFFBF4),
    glassFill: Color(0xB8FFFDF8),
    glassHighlight: Color(0xF0FFFFFF),
    glassBorder: Color(0xCCFFFFFF),
    sheet: Color(0xFFFFF8EE),
    primary: Color(0xFFC2581E),
    secondary: Color(0xFFE0963A),
    accent: Color(0xFF7C5A3A),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF2B2118),
    textSecondary: Color(0xFF6B5A48),
    textMuted: Color(0xFF9A8873),
    success: Color(0xFF2E8B57),
    warning: Color(0xFFC27A06),
    danger: Color(0xFFC0392B),
    info: Color(0xFF2F6FB0),
    shadowDark: Color(0x264A2E14),
    shadowLight: Color(0xCCFFFFFF),
  );

  static const ocean = AppPalette(
    brightness: Brightness.dark,
    bgTop: Color(0xFF0B5CAD),
    bgBottom: Color(0xFF06284F),
    orbA: Color(0xFF4FC3FF),
    orbB: Color(0xFF2DD4BF),
    surface: Color(0xFF0B3A70),
    glassFill: Color(0x24FFFFFF),
    glassHighlight: Color(0x33FFFFFF),
    glassBorder: Color(0x3DFFFFFF),
    sheet: Color(0xFF08305E),
    primary: Color(0xFF7DD3FC),
    secondary: Color(0xFF60A5FA),
    accent: Color(0xFF5EEAD4),
    onPrimary: Color(0xFF04223F),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFCFE6FA),
    textMuted: Color(0xFF93B9DE),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFCD34D),
    danger: Color(0xFFFDA4AF),
    info: Color(0xFFBAE6FD),
    shadowDark: Color(0x59001B3A),
    shadowLight: Color(0x14FFFFFF),
  );

  static const sunset = AppPalette(
    brightness: Brightness.dark,
    bgTop: Color(0xFF7B2C86),
    bgBottom: Color(0xFF2A0E45),
    orbA: Color(0xFFFF7AA8),
    orbB: Color(0xFFFFA45C),
    surface: Color(0xFF3A1457),
    glassFill: Color(0x22FFFFFF),
    glassHighlight: Color(0x33FFFFFF),
    glassBorder: Color(0x3DFFFFFF),
    sheet: Color(0xFF33124F),
    primary: Color(0xFFFF8FB5),
    secondary: Color(0xFFFFA860),
    accent: Color(0xFFFFD6A5),
    onPrimary: Color(0xFF3A0F2A),
    textPrimary: Color(0xFFFFF4F8),
    textSecondary: Color(0xFFEBC6DC),
    textMuted: Color(0xFFB98CAA),
    success: Color(0xFF6EE7B7),
    warning: Color(0xFFFDE68A),
    danger: Color(0xFFFF9AA2),
    info: Color(0xFF93C5FD),
    shadowDark: Color(0x59140320),
    shadowLight: Color(0x12FFFFFF),
  );
}

class AppThemePreset {
  const AppThemePreset({
    required this.id,
    required this.name,
    required this.group,
    required this.tagline,
    required this.palette,
  });

  final String id;
  final String name;

  /// "Dark", "Light" or "Colored".
  final String group;
  final String tagline;
  final AppPalette palette;
}

/// Theme definitions, selection and persistence.
class ThemeManager extends ChangeNotifier {
  ThemeManager._();
  static final ThemeManager instance = ThemeManager._();

  static const String _prefKey = 'theme_preset';

  static const List<AppThemePreset> presets = [
    AppThemePreset(id: 'lumina', name: 'Lumina', group: 'Light', tagline: 'Purple, blue and teal on soft mint', palette: AppPalettes.lumina),
    AppThemePreset(id: 'midnight', name: 'Midnight', group: 'Dark', tagline: 'Indigo glass on deep navy', palette: AppPalettes.midnight),
    AppThemePreset(id: 'obsidian', name: 'Obsidian', group: 'Dark', tagline: 'Black with warm gold light', palette: AppPalettes.obsidian),
    AppThemePreset(id: 'aurora', name: 'Aurora', group: 'Dark', tagline: 'Teal and sky glow', palette: AppPalettes.aurora),
    AppThemePreset(id: 'pearl', name: 'Pearl', group: 'Light', tagline: 'Clean, cool and bright', palette: AppPalettes.pearl),
    AppThemePreset(id: 'sandstone', name: 'Sandstone', group: 'Light', tagline: 'Warm paper and terracotta', palette: AppPalettes.sandstone),
    AppThemePreset(id: 'ocean', name: 'Ocean', group: 'Colored', tagline: 'Vivid blue depths', palette: AppPalettes.ocean),
    AppThemePreset(id: 'sunset', name: 'Sunset', group: 'Colored', tagline: 'Plum dusk with coral', palette: AppPalettes.sunset),
  ];

  AppThemePreset _current = presets.first;
  ThemeData? _data;

  AppThemePreset get current => _current;
  ThemeData get themeData => _data ??= AppTheme.build(_current.palette);

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getString(_prefKey);
      _current = presets.firstWhere((p) => p.id == id, orElse: () => presets.first);
      _data = null;
    } catch (_) {}
  }

  Future<void> select(AppThemePreset preset) async {
    if (preset.id == _current.id) return;
    _current = preset;
    _data = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, preset.id);
    } catch (_) {}
  }
}

/// Builds Material [ThemeData] from a palette.
class AppTheme {
  AppTheme._();

  static ThemeData build(AppPalette p) {
    final text = TextTheme(
      displaySmall: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.8, height: 1.15, color: p.textPrimary),
      headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: p.textPrimary),
      titleLarge: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: p.textPrimary),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.1, color: p.textPrimary),
      titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: p.textPrimary),
      bodyLarge: TextStyle(fontSize: 16, height: 1.45, color: p.textPrimary),
      bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: p.textSecondary),
      bodySmall: TextStyle(fontSize: 12, height: 1.4, color: p.textMuted),
      labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.1, color: p.textPrimary),
      labelMedium: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.textSecondary),
      labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.4, color: p.textMuted),
    );

    final scheme = ColorScheme(
      brightness: p.brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      secondary: p.secondary,
      onSecondary: p.onPrimary,
      error: p.danger,
      onError: Colors.white,
      surface: p.sheet,
      onSurface: p.textPrimary,
      outline: p.glassBorder,
    );

    final fieldFill = p.isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.78);
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: c, width: w),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.bgBottom,
      canvasColor: p.sheet,
      textTheme: text,
      primaryTextTheme: text,
      dividerColor: p.glassBorder,
      iconTheme: IconThemeData(color: p.textSecondary),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.primary,
        selectionColor: p.primary.withValues(alpha: 0.3),
        selectionHandleColor: p.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: border(p.glassBorder),
        enabledBorder: border(p.isDark ? p.glassBorder : p.textMuted.withValues(alpha: 0.18)),
        focusedBorder: border(p.primary, 1.6),
        errorBorder: border(p.danger),
        focusedErrorBorder: border(p.danger, 1.6),
        disabledBorder: border(p.glassBorder),
        labelStyle: TextStyle(color: p.textMuted),
        floatingLabelStyle: TextStyle(color: p.primary, fontWeight: FontWeight.w600),
        hintStyle: TextStyle(color: p.textMuted),
        errorStyle: TextStyle(color: p.danger),
        prefixIconColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.focused) ? p.primary : p.textMuted,
        ),
        suffixIconColor: p.textMuted,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.sheet,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.sheet,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: p.sheet,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: p.primary,
        headerForegroundColor: p.onPrimary,
      ),
      timePickerTheme: TimePickerThemeData(backgroundColor: p.sheet),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      extensions: [p],
    );
  }
}

extension AppContext on BuildContext {
  AppPalette get pal => Theme.of(this).extension<AppPalette>()!;
  TextTheme get tt => Theme.of(this).textTheme;
}
