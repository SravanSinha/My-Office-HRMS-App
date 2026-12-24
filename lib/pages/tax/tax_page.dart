import 'package:flutter/material.dart';

import '../../widgets/attachments.dart';
import '../../widgets/common_widgets.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../models/tax_model.dart';
import '../../services/tax_service.dart';
import 'tax_declaration_page.dart';
import 'tax_worksheet_page.dart';

/// Financial year a date falls in, by its starting year (April to March).
int currentTaxYearStart() {
  final n = DateTime.now();
  return n.month >= 4 ? n.year : n.year - 1;
}

String taxYearLabel(int start) => '$start-${((start + 1) % 100).toString().padLeft(2, '0')}';

StatusKind windowKind(TaxWindow w) {
  switch (w.state) {
    case 'OPEN':
      return StatusKind.success;
    case 'NOT_OPEN':
      return StatusKind.info;
    default:
      return StatusKind.neutral;
  }
}

/// Income tax: regime, declarations, worksheet and statement.
class TaxPage extends StatefulWidget {
  const TaxPage({super.key});

  @override
  State<TaxPage> createState() => _TaxPageState();
}

class _TaxPageState extends State<TaxPage> {
  late int _year = currentTaxYearStart();
  int _epoch = 0;
  bool _busy = false;

  Future<void> _chooseRegime(TaxOverview o, String regime) async {
    if (regime == o.regime) return;
    setState(() => _busy = true);
    // Tell the user what each regime means for them before they choose.
    final cmp = await TaxService.instance.worksheet(taxYear: _year);
    if (!mounted) return;
    setState(() => _busy = false);
    String hint = '';
    if (cmp.ok && cmp.data != null) {
      final c = cmp.data!;
      if (c.recommendedRegime.isNotEmpty && c.savingWithRecommended > 0) {
        hint = '\n\n${Fmt.humanize(c.recommendedRegime)} regime saves ${Fmt.money(c.savingWithRecommended)} this year.';
      }
    }
    final ok = await showConfirmDialog(
      context,
      title: tr('Switch to the {0} regime?', [Fmt.humanize(regime)]),
      message: tr('Your TDS for {0} will be worked out under the {1} regime.{2}', [_yearLabel, Fmt.humanize(regime), hint]),
      confirmLabel: tr('Switch'),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final r = await TaxService.instance.chooseRegime(regime, taxYear: _year);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok) _epoch++;
    });
    showAppSnack(context, r.message, error: !r.ok);
  }

  String get _yearLabel => taxYearLabel(_year);

  Future<void> _statement() async {
    setState(() => _busy = true);
    final r = await TaxService.instance.statement(taxYear: _year);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok || r.data == null) {
      showAppSnack(context, r.message, error: true);
      return;
    }
    await saveDownloadedFile(context, r.data!);
  }

  @override
  Widget build(BuildContext context) {
    final now = currentTaxYearStart();
    return PageScaffold(
      title: tr('Income tax'),
      child: Column(
        children: [
          FilterChipsRow<int>(
            options: [for (final y in [now - 1, now]) PickerOption(value: y, label: taxYearLabel(y))],
            selected: _year,
            onSelected: (y) => setState(() => _year = y),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ApiLoader<TaxOverview>(
              reloadKey: '$_year-$_epoch',
              loader: () => TaxService.instance.overview(taxYear: _year),
              builder: (context, o, refresh) {
                final p = context.pal;
                final canSwitch = !o.regimeLocked && o.regimeWindow.isOpen;
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                  children: [
                    GlassCard(
                      radius: AppRadius.xl,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(tr('Tax regime · {0}', [o.taxYear.isEmpty ? _yearLabel : o.taxYear]), style: context.tt.titleMedium)),
                              if (o.regimeLocked) StatusChip(status: 'LOCKED', label: tr('Locked'), kind: StatusKind.neutral, dense: true),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(child: _RegimeTile(label: tr('New regime'), sub: 'Lower rates, few deductions', selected: o.regime == 'NEW', enabled: canSwitch && !_busy, onTap: () => _chooseRegime(o, 'NEW'))),
                              const SizedBox(width: 10),
                              Expanded(child: _RegimeTile(label: tr('Old regime'), sub: 'Higher rates, deductions', selected: o.regime == 'OLD', enabled: canSwitch && !_busy, onTap: () => _chooseRegime(o, 'OLD'))),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Icon(Icons.event_rounded, size: 16, color: p.textMuted),
                              const SizedBox(width: 6),
                              Expanded(child: Text(tr('Regime choice: {0}', [o.regimeWindow.label]), style: context.tt.bodySmall)),
                            ],
                          ),
                          if (o.tdsMode == 'AUTO')
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(tr('TDS is worked out automatically every month.'), style: context.tt.bodySmall),
                            ),
                        ],
                      ),
                    ),
                    SectionHeader(title: tr('Windows')),
                    GlassCard(
                      child: Column(
                        children: [
                          _WindowRow(label: tr('Regime choice'), window: o.regimeWindow),
                          _WindowRow(label: tr('Declarations'), window: o.declarationWindow),
                          _WindowRow(label: tr('Proof upload'), window: o.proofWindow, last: true),
                        ],
                      ),
                    ),
                    SectionHeader(title: tr('Your tax')),
                    _LinkCard(
                      icon: Icons.fact_check_rounded,
                      color: p.primary,
                      title: tr('Declarations & proofs'),
                      subtitle: o.submitted
                          ? 'Submitted${o.submittedAt == null ? '' : ' on ${Fmt.date(o.submittedAt)}'} · ${o.items.length} item(s)'
                          : (o.items.isEmpty ? 'Nothing declared yet' : 'Draft · ${o.items.length} item(s)'),
                      onTap: () async {
                        await pushPage<void>(context, TaxDeclarationPage(taxYear: _year));
                        if (mounted) setState(() => _epoch++);
                      },
                    ),
                    _LinkCard(
                      icon: Icons.calculate_rounded,
                      color: p.accent,
                      title: tr('Tax worksheet'),
                      subtitle: tr('How your TDS is worked out, old vs new'),
                      onTap: () => pushPage<void>(context, TaxWorksheetPage(taxYear: _year)),
                    ),
                    const SizedBox(height: 6),
                    SoftButton(label: tr('Download tax statement (PDF)'), icon: Icons.download_rounded, onPressed: _busy ? null : _statement),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RegimeTile extends StatelessWidget {
  const _RegimeTile({required this.label, required this.sub, required this.selected, required this.enabled, required this.onTap});
  final String label;
  final String sub;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Pressable(
      onTap: enabled && !selected ? onTap : null,
      child: Opacity(
        opacity: enabled || selected ? 1 : 0.55,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? p.primary.withValues(alpha: 0.14) : p.glassFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? p.primary : p.glassBorder, width: selected ? 1.6 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(label, style: context.tt.titleSmall)),
                  if (selected) Icon(Icons.check_circle_rounded, size: 18, color: p.primary),
                ],
              ),
              const SizedBox(height: 4),
              Text(sub, style: context.tt.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _WindowRow extends StatelessWidget {
  const _WindowRow({required this.label, required this.window, this.last = false});
  final String label;
  final TaxWindow window;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: context.tt.bodyMedium),
                Text(window.label, style: context.tt.bodySmall),
              ],
            ),
          ),
          StatusChip(status: window.state, label: Fmt.humanize(window.state), kind: windowKind(window), dense: true),
        ],
      ),
    );
  }
}

class _LinkCard extends StatelessWidget {
  const _LinkCard({required this.icon, required this.color, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(15)),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.tt.titleSmall),
                  Text(subtitle, style: context.tt.bodySmall),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: context.pal.textMuted),
          ],
        ),
      ),
    );
  }
}
