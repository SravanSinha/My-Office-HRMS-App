import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/navigation.dart';
import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../services/app_gate.dart';
import '../../services/auth_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/rating_widgets.dart';

Future<void> _openStore(BuildContext context, String? url) async {
  final uri = url == null ? null : Uri.tryParse(url);
  if (uri == null) {
    showAppSnack(context, 'Open the app store and update My Office HRMS.');
    return;
  }
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) showAppSnack(context, 'Could not open the store.', error: true);
}

/// Batch 62: "Update available" (Later / Update). Shown once per start.
Future<void> showOptionalUpdate(BuildContext context, AppUpdate u) async {
  AppGate.instance.clearOptional();
  final go = await showConfirmDialog(context,
      title: 'Update available',
      message: u.message.isEmpty ? 'A new version of the app is available.' : u.message,
      confirmLabel: tr('Update'),
      cancelLabel: tr('Later'),
      icon: Icons.system_update_rounded);
  if (go && context.mounted) await _openStore(context, u.storeUrl);
}

/// Batch 62: this app version is no longer supported. Covers everything; the
/// only way on is the store.
class UpdateRequiredPage extends StatelessWidget {
  const UpdateRequiredPage({super.key, required this.update});
  final AppUpdate update;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Material(
      key: const ValueKey('update-required'),
      color: p.ground,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
          child: Column(
            children: [
              const Spacer(),
              TintIcon(icon: Icons.system_update_rounded, color: p.primary, size: 84),
              const SizedBox(height: 22),
              Text(tr('Update required'), style: context.tt.headlineSmall, textAlign: TextAlign.center),
              const SizedBox(height: 10),
              Text(
                update.message.isEmpty
                    ? tr('A new version is required. Please update the app to continue.')
                    : update.message,
                style: context.tt.bodyMedium!.copyWith(color: p.textMuted),
                textAlign: TextAlign.center,
              ),
              const Spacer(flex: 2),
              GradientButton(
                key: const ValueKey('update-now'),
                label: tr('Update'),
                icon: Icons.open_in_new_rounded,
                onPressed: () => _openStore(context, update.storeUrl),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Updated terms — Review" on Home while acceptance is not yet required.
class LegalBanner extends StatelessWidget {
  const LegalBanner({super.key});

  static bool get shouldShow {
    final g = AppGate.instance;
    return g.legalPending.isNotEmpty && !g.legalBlocking && !g.bannerHidden;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppGate.instance,
      builder: (context, _) {
        if (!shouldShow) return const SizedBox.shrink();
        final p = context.pal;
        final docs = AppGate.instance.legalPending;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: GlassCard(
            key: const ValueKey('legal-banner'),
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            borderColor: p.primary.withValues(alpha: 0.35),
            gradient: LinearGradient(colors: [
              Color.alphaBlend(p.primary.withValues(alpha: 0.10), p.surface),
              Color.alphaBlend(p.primary.withValues(alpha: 0.03), p.surface),
            ]),
            onTap: () => pushPage<void>(context, const LegalAcceptPage()),
            child: Row(
              children: [
                TintIcon(icon: Icons.gavel_rounded, color: p.primary, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Updated terms'), style: context.tt.titleSmall),
                      Text(docs.map((d) => d.title).join(', '),
                          style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Text('${tr('Review')} →',
                          style: context.tt.labelMedium!
                              .copyWith(color: p.primary, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                AppIconButton(
                  icon: Icons.close_rounded,
                  size: 32,
                  tooltip: tr('Close'),
                  onTap: AppGate.instance.hideBanner,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Documents to accept, with "I agree". Shown over the app when required
/// ([blocking]), or opened from the banner.
class LegalAcceptPage extends StatefulWidget {
  const LegalAcceptPage({super.key, this.blocking = false});
  final bool blocking;

  @override
  State<LegalAcceptPage> createState() => _LegalAcceptPageState();
}

class _LegalAcceptPageState extends State<LegalAcceptPage> {
  bool _busy = false;
  ApiResult<dynamic>? _error;

  Future<void> _agree(List<LegalDoc> docs) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await AppGate.instance.accept([for (final d in docs) d.kind]);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      setState(() => _error = r);
      return;
    }
    if (!widget.blocking) {
      showAppSnack(context, 'Thank you');
      Navigator.of(context).maybePop();
    }
  }

  Widget _doc(BuildContext context, LegalDoc d) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        key: ValueKey('legal-${d.kind}'),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                TintIcon(icon: Icons.description_outlined, color: p.primary, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.title, style: context.tt.titleSmall),
                      Text(
                          [d.kindLabel, if (d.version != null) '${tr('Version')} ${d.version}']
                              .join(' · '),
                          style: context.tt.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            if (d.changeSummary != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.primary.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('${tr('What changed')}: ${d.changeSummary}', style: context.tt.bodySmall),
              ),
            ],
            if (d.content.isNotEmpty) ...[
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: Scrollbar(
                  child: SingleChildScrollView(
                    child: Text(d.content, style: context.tt.bodySmall!.copyWith(height: 1.45)),
                  ),
                ),
              ),
            ],
            if (d.url != null) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () {
                    final u = Uri.tryParse(d.url!);
                    if (u != null) launchUrl(u, mode: LaunchMode.externalApplication);
                  },
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text(tr('Read the full document')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = ApiLoader<List<LegalDoc>>(
      loader: AppGate.instance.loadDocuments,
      builder: (context, docs, refresh) {
        if (docs.isEmpty) {
          return EmptyState(
            icon: Icons.verified_outlined,
            title: 'All accepted',
            message: tr('There is nothing waiting for you.'),
          );
        }
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  Text(
                    widget.blocking
                        ? tr('Please review and accept the updated documents to continue.')
                        : tr('Please review the updated documents.'),
                    style: context.tt.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  for (final d in docs) _doc(context, d),
                  if (_error != null) ApiBanner.result(_error!),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                children: [
                  GradientButton(
                    key: const ValueKey('legal-agree'),
                    label: tr('I agree'),
                    loading: _busy,
                    onPressed: () => _agree(docs),
                  ),
                  if (widget.blocking)
                    TextButton(
                      onPressed: _busy ? null : () => AuthService.instance.logout(),
                      child: Text(tr('Sign out')),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
    if (widget.blocking) {
      return Material(
        key: const ValueKey('legal-blocking'),
        color: context.pal.ground,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
                child: Text(tr('Updated terms'), style: context.tt.headlineSmall),
              ),
              Expanded(child: body),
            ],
          ),
        ),
      );
    }
    return PageScaffold(title: tr('Updated terms'), child: body);
  }
}
