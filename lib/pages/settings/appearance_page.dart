import 'package:flutter/material.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/common_widgets.dart';
import 'settings_page.dart' show showLanguagePicker;

/// Settings > Appearance: colour theme, light / dark / system, header style,
/// text size and language. Every change applies at once.
class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Appearance'),
      child: ListenableBuilder(
        listenable: Listenable.merge([ThemeManager.instance, LanguageManager.instance]),
        builder: (context, _) {
          final tm = ThemeManager.instance;
          final p = context.pal;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              _Title(tr('Colour theme')),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.92,
                children: [
                  for (final preset in ThemeManager.presets)
                    _PresetTile(preset: preset, selected: tm.current.id == preset.id, onTap: () => tm.select(preset)),
                ],
              ),
              _Title(tr('Mode')),
              _Segments<AppThemeMode>(
                values: AppThemeMode.values,
                selected: tm.mode,
                label: (m) => switch (m) {
                  AppThemeMode.light => tr('Light'),
                  AppThemeMode.dark => tr('Dark'),
                  AppThemeMode.system => tr('System'),
                },
                icon: (m) => switch (m) {
                  AppThemeMode.light => Icons.light_mode_outlined,
                  AppThemeMode.dark => Icons.dark_mode_outlined,
                  AppThemeMode.system => Icons.brightness_auto_outlined,
                },
                onChanged: tm.setMode,
              ),
              _Title(tr('Header style')),
              Row(
                children: [
                  Expanded(child: _HeaderPreview(style: HeaderStyle.brand, selected: tm.headerStyle == HeaderStyle.brand, onTap: () => tm.setHeaderStyle(HeaderStyle.brand))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _HeaderPreview(style: HeaderStyle.transparent, selected: tm.headerStyle == HeaderStyle.transparent, onTap: () => tm.setHeaderStyle(HeaderStyle.transparent)),
                  ),
                ],
              ),
              _Title(tr('Text size')),
              _Segments<double>(
                values: const [0.9, 1.0, 1.15],
                selected: tm.textScale < 0.95 ? 0.9 : (tm.textScale > 1.05 ? 1.15 : 1.0),
                label: (v) => v < 0.95 ? tr('Small') : (v > 1.05 ? tr('Large') : tr('Default')),
                icon: (v) => Icons.text_fields_rounded,
                onChanged: tm.setTextScale,
              ),
              _Title(tr('Language')),
              GlassCard(
                onTap: () => showLanguagePicker(context),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Row(
                  children: [
                    IconTile(icon: Icons.translate_rounded, color: p.primary, size: 32),
                    const SizedBox(width: 12),
                    Expanded(child: Text(LanguageManager.instance.current.nativeName, style: context.tt.bodyMedium!.copyWith(fontWeight: FontWeight.w600))),
                    Icon(Icons.chevron_right_rounded, color: p.textMuted),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Text(text, style: context.tt.titleSmall),
      );
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({required this.preset, required this.selected, required this.onTap});
  final AppThemePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final dark = p.isDark;
    return PressScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? p.primarySoft : p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? p.primary : p.hairline, width: selected ? 1.5 : 1),
        ),
        child: Column(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: dark ? preset.gradientDark : preset.gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: RibbonPainter(color: Colors.white.withValues(alpha: 0.18)))),
                    if (selected) const Center(child: Icon(Icons.check_circle_rounded, color: Colors.white)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(preset.name, style: context.tt.labelLarge!.copyWith(color: selected ? p.primary : p.textPrimary, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _HeaderPreview extends StatelessWidget {
  const _HeaderPreview({required this.style, required this.selected, required this.onTap});
  final HeaderStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final brand = style == HeaderStyle.brand;
    Widget tile() => Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: brand ? Colors.white.withValues(alpha: 0.22) : p.primarySoft,
            borderRadius: BorderRadius.circular(5),
          ),
        );
    return PressScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? p.primarySoft : p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? p.primary : p.hairline, width: selected ? 1.5 : 1),
        ),
        child: Column(
          children: [
            Container(
              height: 76,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: p.ground,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.hairline),
              ),
              child: Column(
                children: [
                  Container(
                    height: 40,
                    decoration: BoxDecoration(gradient: brand ? p.header : null),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -10,
                          top: -6,
                          width: 80,
                          height: 50,
                          child: CustomPaint(painter: RibbonPainter(color: brand ? Colors.white.withValues(alpha: 0.18) : p.primary.withValues(alpha: 0.12))),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Row(children: [tile(), const Spacer(), tile(), const SizedBox(width: 4), tile()]),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Container(decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(6))),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              brand ? tr('Brand colour') : tr('Transparent'),
              style: context.tt.labelLarge!.copyWith(color: selected ? p.primary : p.textPrimary, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _Segments<T> extends StatelessWidget {
  const _Segments({required this.values, required this.selected, required this.label, required this.icon, required this.onChanged});
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final IconData Function(T) icon;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      children: [
        for (var i = 0; i < values.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: PressScale(
              onTap: () => onChanged(values[i]),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: values[i] == selected ? p.primarySoft : p.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: values[i] == selected ? p.primary.withValues(alpha: 0.5) : p.hairline),
                ),
                child: Column(
                  children: [
                    Icon(icon(values[i]), size: 20, color: values[i] == selected ? p.primary : p.textSecondary),
                    const SizedBox(height: 4),
                    Text(label(values[i]),
                        style: context.tt.labelLarge!.copyWith(color: values[i] == selected ? p.primary : p.textSecondary, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
