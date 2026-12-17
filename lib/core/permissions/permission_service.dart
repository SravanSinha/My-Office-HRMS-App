import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../widgets/common_widgets.dart';
import '../theme/app_theme.dart';

/// What the app asks for, with the "why" shown before the system popup.
enum AppPermission { location, camera, photos, notifications }

extension on AppPermission {
  Permission get handler => switch (this) {
        AppPermission.location => Permission.locationWhenInUse,
        AppPermission.camera => Permission.camera,
        AppPermission.photos => Permission.photos,
        AppPermission.notifications => Permission.notification,
      };

  IconData get icon => switch (this) {
        AppPermission.location => Icons.location_on_rounded,
        AppPermission.camera => Icons.photo_camera_rounded,
        AppPermission.photos => Icons.photo_library_rounded,
        AppPermission.notifications => Icons.notifications_active_rounded,
      };

  String get title => switch (this) {
        AppPermission.location => 'Allow location',
        AppPermission.camera => 'Allow camera',
        AppPermission.photos => 'Allow photos and files',
        AppPermission.notifications => 'Allow notifications',
      };

  String get why => switch (this) {
        AppPermission.location => 'Your location is checked only when you punch in or out, to confirm you are at an allowed office.',
        AppPermission.camera => 'The camera is used for the selfie at punch time and to scan receipts. Nothing is taken without you pressing the button.',
        AppPermission.photos => 'Used only when you attach a receipt, document or profile photo.',
        AppPermission.notifications => 'Get told when a request is approved, a payslip is ready, or someone needs your approval.',
      };
}

/// Asks for a permission the friendly way: a short "why" sheet first, then
/// the system popup. When it was permanently denied, offers Open settings.
class PermissionService {
  PermissionService._();
  static final PermissionService instance = PermissionService._();

  Future<bool> isGranted(AppPermission p) async {
    if (kIsWeb) return true;
    final s = await p.handler.status;
    return s.isGranted || s.isLimited;
  }

  /// Asks the phone directly (no primer). True when allowed afterwards.
  /// Phones often refuse to ask again once switched off in their settings.
  Future<bool> requestNow(AppPermission p) async {
    if (kIsWeb) return true;
    final status = await p.handler.status;
    if (status.isGranted || status.isLimited) return true;
    final after = await p.handler.request();
    return after.isGranted || after.isLimited;
  }

  Future<bool> ensure(BuildContext context, AppPermission p) async {
    if (kIsWeb) return true;
    var status = await p.handler.status;
    if (status.isGranted || status.isLimited) return true;
    if (!context.mounted) return false;

    if (status.isPermanentlyDenied || status.isRestricted) {
      await _showBlocked(context, p);
      return false;
    }
    final go = await _showPrimer(context, p);
    if (go != true) return false;
    status = await p.handler.request();
    if (status.isGranted || status.isLimited) return true;
    if (status.isPermanentlyDenied && context.mounted) await _showBlocked(context, p);
    return false;
  }

  Future<bool?> _showPrimer(BuildContext context, AppPermission p) {
    return showAppSheet<bool>(
      context,
      title: tr(p.title),
      builder: (ctx) => _PrimerBody(permission: p, blocked: false),
    );
  }

  Future<void> _showBlocked(BuildContext context, AppPermission p) {
    return showAppSheet<bool>(
      context,
      title: tr(p.title),
      builder: (ctx) => _PrimerBody(permission: p, blocked: true),
    );
  }
}

class _PrimerBody extends StatelessWidget {
  const _PrimerBody({required this.permission, required this.blocked});
  final AppPermission permission;
  final bool blocked;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(22)),
            child: Icon(permission.icon, color: p.primary, size: 34),
          ),
        ),
        const SizedBox(height: 16),
        Text(tr(permission.why), textAlign: TextAlign.center, style: context.tt.bodyMedium),
        if (blocked) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: p.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, color: p.warning, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(tr('This was turned off earlier. Turn it on in your phone settings.'), style: context.tt.bodySmall)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        GradientButton(
          label: blocked ? tr('Open settings') : tr('Continue'),
          onPressed: () async {
            if (blocked) await openAppSettings();
            if (context.mounted) Navigator.of(context).pop(true);
          },
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Not now'))),
      ],
    );
  }
}
