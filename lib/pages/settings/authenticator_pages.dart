import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/rating_widgets.dart';

/// Batch 61: set up an authenticator app (Google Authenticator, Microsoft
/// Authenticator ...). Scan the QR or type the key, enter the 6-digit code,
/// then save the 10 recovery codes. Pops true when the app is on.
class AuthenticatorSetupPage extends StatefulWidget {
  const AuthenticatorSetupPage({super.key, required this.setup});
  final AppSetup setup;

  @override
  State<AuthenticatorSetupPage> createState() => _AuthenticatorSetupPageState();
}

class _AuthenticatorSetupPageState extends State<AuthenticatorSetupPage> {
  final _code = TextEditingController();
  bool _busy = false;
  ApiResult<dynamic>? _error;
  List<String>? _codes;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _openApp() async {
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(widget.setup.otpauthUri), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) {
      showAppSnack(context, 'No authenticator app found on this phone. Install one, or type the key by hand.', error: true);
    }
  }

  Future<void> _confirm() async {
    final code = _code.text.replaceAll(' ', '').trim();
    if (code.length != 6) {
      setState(() => _error = ApiResult<dynamic>.failure(tr('Enter the 6-digit code from the app.')));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await AuthService.instance.confirmAppSetup(code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok) {
        _codes = r.data ?? const [];
      } else {
        _error = r;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final codes = _codes;
    if (codes != null) {
      return RecoveryCodesPage(codes: codes, onDone: () => Navigator.of(context).pop(true));
    }
    final p = context.pal;
    final s = widget.setup;
    return PageScaffold(
      title: tr('Authenticator app'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _Step(n: 1, text: tr('Scan this QR code with your authenticator app, or open it on this phone.')),
          const SizedBox(height: 12),
          Center(
            child: Container(
              key: const ValueKey('authenticator-qr'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.hairline)),
              child: QrImageView(data: s.otpauthUri, size: 188, backgroundColor: Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          SoftButton(label: tr('Open in authenticator app'), icon: Icons.open_in_new_rounded, onPressed: _openApp),
          const SizedBox(height: 12),
          GlassCard(
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Or type this key'), style: context.tt.bodySmall),
                      const SizedBox(height: 2),
                      SelectableText(
                        _group(s.secret),
                        key: const ValueKey('authenticator-secret'),
                        style: context.tt.titleSmall!.copyWith(fontFamily: 'monospace', letterSpacing: 1),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: tr('Copy'),
                  icon: Icon(Icons.copy_rounded, color: p.primary),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: s.secret));
                    showAppSnack(context, 'Key copied');
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _Step(n: 2, text: tr('Enter the 6-digit code the app shows.')),
          const SizedBox(height: 10),
          AppTextField(
            key: const ValueKey('authenticator-code'),
            controller: _code,
            label: tr('6-digit code'),
            icon: Icons.pin_outlined,
            keyboardType: TextInputType.number,
            maxLength: 7,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _confirm(),
          ),
          if (_error != null) ...[const SizedBox(height: 8), ApiBanner.result(_error!)],
          const SizedBox(height: 12),
          GradientButton(
            key: const ValueKey('authenticator-confirm'),
            label: tr('Turn on'),
            loading: _busy,
            onPressed: _confirm,
          ),
          const SizedBox(height: 10),
          Text(tr('This setup is valid for {0} minutes.', [s.expiresInMinutes]),
              textAlign: TextAlign.center, style: context.tt.bodySmall!.copyWith(color: p.textMuted)),
        ],
      ),
    );
  }

  static String _group(String s) {
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && i % 4 == 0) b.write(' ');
      b.write(s[i]);
    }
    return b.toString();
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.text});
  final int n;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: p.primarySoft,
          child: Text('$n', style: context.tt.labelMedium!.copyWith(color: p.primary, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: context.tt.bodyMedium)),
      ],
    );
  }
}

/// The 10 recovery codes, shown once: Copy, Download, then "I saved them".
class RecoveryCodesPage extends StatelessWidget {
  const RecoveryCodesPage({super.key, required this.codes, required this.onDone});
  final List<String> codes;
  final VoidCallback onDone;

  String get _text => '${tr('Recovery codes')} (My Office HRMS)\n${tr('Each recovery code works once.')}\n\n${codes.join('\n')}\n';

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onDone();
      },
      child: PageScaffold(
        title: tr('Recovery codes'),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            GlassCard(
              color: p.warning.withValues(alpha: 0.10),
              borderColor: p.warning.withValues(alpha: 0.35),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TintIcon(icon: Icons.key_rounded, color: p.warning, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      tr('Save these codes somewhere safe. If you lose your phone, each one lets you sign in once. They will not be shown again.'),
                      style: context.tt.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              key: const ValueKey('recovery-codes'),
              child: Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  for (final c in codes)
                    SizedBox(
                      width: 130,
                      child: SelectableText(c, style: context.tt.titleSmall!.copyWith(fontFamily: 'monospace', letterSpacing: 0.5)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SoftButton(
                    label: tr('Copy'),
                    icon: Icons.copy_rounded,
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: codes.join('\n')));
                      showAppSnack(context, 'Codes copied');
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SoftButton(
                    key: const ValueKey('recovery-download'),
                    label: tr('Download'),
                    icon: Icons.download_rounded,
                    onPressed: () => Share.shareXFiles(
                      [XFile.fromData(Uint8List.fromList(utf8.encode(_text)), name: 'recovery-codes.txt', mimeType: 'text/plain')],
                      subject: tr('Recovery codes'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            GradientButton(key: const ValueKey('recovery-saved'), label: tr('I saved them'), onPressed: onDone),
          ],
        ),
      ),
    );
  }
}
