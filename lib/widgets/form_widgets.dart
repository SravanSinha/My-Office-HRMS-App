import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'common_widgets.dart';
import '../core/theme/app_theme.dart';

/// Tap-to-choose time field.
class TimeField extends StatelessWidget {
  const TimeField({super.key, required this.label, required this.value, required this.onChanged, this.errorText});
  final String label;
  final TimeOfDay? value;
  final ValueChanged<TimeOfDay> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        final t = await showTimePicker(context: context, initialTime: value ?? TimeOfDay.now());
        if (t != null) onChanged(t);
      },
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          prefixIcon: const Icon(Icons.access_time_rounded, size: 21),
        ),
        child: Text(value == null ? '' : value!.format(context), style: context.tt.bodyLarge),
      ),
    );
  }
}

/// `HH:MM` for the API.
String hhmm(TimeOfDay t) => '${Fmt.two(t.hour)}:${Fmt.two(t.minute)}';

/// Asks for permission and returns the current position. [error] is set when
/// it could not be read.
Future<({Position? position, String? error})> readPosition() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return (position: null, error: 'Location services are turned off.');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      return (position: null, error: 'Location permission was denied.');
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
    );
    return (position: pos, error: null);
  } catch (_) {
    return (position: null, error: 'Could not get your location. Please try again.');
  }
}

/// Bottom sheet with one optional note field. Returns the text, or null when
/// the user backs out.
Future<String?> askNote(
  BuildContext context, {
  required String title,
  String? subtitle,
  required String label,
  required String confirm,
  bool destructive = false,
  bool mustFill = false,
}) {
  return showAppSheet<String>(
    context,
    title: title,
    subtitle: subtitle,
    builder: (_) => _NoteSheet(label: label, confirm: confirm, destructive: destructive, mustFill: mustFill),
  );
}

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.label, required this.confirm, required this.destructive, required this.mustFill});
  final String label;
  final String confirm;
  final bool destructive;
  final bool mustFill;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _done() {
    final t = _ctrl.text.trim();
    if (widget.mustFill && t.isEmpty) {
      setState(() => _error = 'Please write a short note.');
      return;
    }
    Navigator.of(context).pop(t);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          controller: _ctrl,
          label: widget.label,
          icon: Icons.notes_rounded,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(_error!, style: context.tt.bodySmall!.copyWith(color: context.pal.danger)),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: SoftButton(label: tr('Back'), onPressed: () => Navigator.of(context).pop())),
            const SizedBox(width: 12),
            Expanded(
              child: widget.destructive
                  ? SoftButton(label: widget.confirm, danger: true, onPressed: _done)
                  : GradientButton(label: widget.confirm, height: 48, onPressed: _done),
            ),
          ],
        ),
      ],
    );
  }
}

/// Small coloured label + value used on cards.
class MiniFact extends StatelessWidget {
  const MiniFact({super.key, required this.icon, required this.text, this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.pal.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: c),
        const SizedBox(width: 5),
        Flexible(child: Text(text, style: context.tt.bodySmall!.copyWith(color: c), maxLines: 2, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}
