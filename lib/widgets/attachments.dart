import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/network/api_service.dart';
import 'common_widgets.dart';
import '../core/theme/app_theme.dart';

/// File name of a local path.
String fileNameOf(String path) => path.split(RegExp(r'[\\/]')).last;

/// Lets the user add files: camera photo, gallery photos or any file.
/// Returns the chosen local paths (empty when cancelled).
Future<List<String>> chooseAttachments(BuildContext context) async {
  final choice = await showAppSheet<String>(
    context,
    title: tr('Add attachment'),
    builder: (ctx) {
      Widget option(String value, IconData icon, String label, String sub) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              onTap: () => Navigator.of(ctx).pop(value),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(icon, color: ctx.pal.primary),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: ctx.tt.titleSmall),
                        Text(sub, style: ctx.tt.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          option('camera', Icons.camera_alt_rounded, 'Take a photo', 'Use the camera'),
          option('gallery', Icons.photo_library_rounded, 'Photo library', 'Choose one or more photos'),
          option('files', Icons.folder_open_rounded, 'Files', 'PDF, documents and other files'),
        ],
      );
    },
  );
  if (choice == null) return const [];
  try {
    switch (choice) {
      case 'camera':
        final x = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1920, imageQuality: 85);
        return x == null ? const [] : [x.path];
      case 'gallery':
        final xs = await ImagePicker().pickMultiImage(maxWidth: 1920, imageQuality: 85);
        return xs.map((e) => e.path).toList();
      default:
        final r = await FilePicker.platform.pickFiles(allowMultiple: true, type: FileType.any);
        return r == null ? const [] : r.files.map((f) => f.path).whereType<String>().toList();
    }
  } catch (_) {
    if (context.mounted) {
      showAppSnack(context, 'Could not open that. Check the app permission and try again.', error: true);
    }
    return const [];
  }
}

Future<void> openRemoteFile(BuildContext context, String? url) async {
  if (url == null) {
    showAppSnack(context, 'This file has no link.', error: true);
    return;
  }
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) showAppSnack(context, 'Could not open this file.', error: true);
}

/// Local files chosen but not yet uploaded, with a remove button each.
class PickedFilesWrap extends StatelessWidget {
  const PickedFilesWrap({super.key, required this.paths, required this.onRemove});
  final List<String> paths;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final path in paths)
          Container(
            constraints: const BoxConstraints(maxWidth: 240),
            padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
            decoration: BoxDecoration(
              color: p.glassFill,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.glassBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.insert_drive_file_rounded, size: 18, color: p.primary),
                const SizedBox(width: 8),
                Flexible(child: Text(fileNameOf(path), style: context.tt.labelMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: () => onRemove(path),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(Icons.close_rounded, size: 18, color: p.textMuted),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A file that is already on the server: thumbnail for images, otherwise a
/// file chip. Tapping opens it (the URL is a full S3 URL).
class RemoteAttachment extends StatelessWidget {
  const RemoteAttachment({super.key, required this.title, required this.url, required this.isImage});
  final String title;
  final String? url;
  final bool isImage;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (url == null || url!.isEmpty) return RemovedFileChip(title: title);
    final chip = Pressable(
      onTap: () => openRemoteFile(context, url),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 260),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: p.glassFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.glassBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isImage ? Icons.image_rounded : Icons.insert_drive_file_rounded, size: 18, color: p.primary),
            const SizedBox(width: 8),
            Flexible(child: Text(title, style: context.tt.labelMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            Icon(Icons.open_in_new_rounded, size: 16, color: p.textMuted),
          ],
        ),
      ),
    );
    if (!isImage || url == null) return chip;
    return Pressable(
      onTap: () => openRemoteFile(context, url),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.network(
          url!,
          width: 220,
          height: 150,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => chip,
          loadingBuilder: (c, child, prog) =>
              prog == null ? child : const SizedBox(width: 220, height: 150, child: SkeletonBox(height: 150)),
        ),
      ),
    );
  }
}

/// A file the server no longer keeps (storage policy cleared it).
class RemovedFileChip extends StatelessWidget {
  const RemovedFileChip({super.key, this.title});
  final String? title;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      constraints: const BoxConstraints(maxWidth: 260),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: p.textMuted.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.glassBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, size: 17, color: p.textMuted),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null && title!.isNotEmpty)
                  Text(title!, style: context.tt.labelMedium!.copyWith(color: p.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(tr('File removed (storage policy)'), style: context.tt.bodySmall!.copyWith(fontSize: 11), maxLines: 2),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lets the user save a downloaded file (Android: save dialog, iOS: share sheet).
Future<void> saveDownloadedFile(BuildContext context, DownloadedFile file) async {
  try {
    final saved = await FilePicker.platform.saveFile(
      dialogTitle: 'Save file',
      fileName: file.fileName,
      bytes: Uint8List.fromList(file.bytes),
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    if (!context.mounted) return;
    if (saved == null && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      showAppSnack(context, 'Save cancelled.');
    } else {
      showAppSnack(context, 'Saved: ${file.fileName}');
    }
  } catch (_) {
    if (context.mounted) showAppSnack(context, 'Could not save the file.', error: true);
  }
}
