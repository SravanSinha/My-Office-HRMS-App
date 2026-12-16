import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/navigation.dart';
import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/growth_model.dart';
import '../../models/location_model.dart';
import '../../services/employee_service.dart';
import '../../services/growth_service.dart';
import '../../widgets/attachments.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/rating_widgets.dart';
import 'address_editor.dart';

// =============================================================================
// My documents
// =============================================================================

class MyDocumentsPage extends StatefulWidget {
  const MyDocumentsPage({super.key});

  @override
  State<MyDocumentsPage> createState() => _MyDocumentsPageState();
}

class _MyDocumentsPageState extends State<MyDocumentsPage> {
  int _epoch = 0;
  final Set<int> _busy = {};

  Future<void> _ack(MyDocument d) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Acknowledge document',
      message: 'This tells HR you have read "${d.title}".',
      confirmLabel: 'Acknowledge',
      icon: Icons.task_alt_rounded,
    );
    if (!ok || !mounted) return;
    setState(() => _busy.add(d.id));
    final r = await ProfileExtrasService.instance.acknowledge(d.id);
    if (!mounted) return;
    setState(() => _busy.remove(d.id));
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) {
      DataRefresh.instance.bump();
      setState(() => _epoch++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'My documents',
      subtitle: 'From HR, for you',
      child: ApiLoader<MyDocuments>(
        reloadKey: _epoch,
        loader: ProfileExtrasService.instance.documents,
        builder: (context, data, refresh) {
          if (data.documents.isEmpty) {
            return const EmptyState(
              icon: Icons.folder_open_rounded,
              title: 'No documents yet',
              message: 'Letters, policies and certificates HR shares with you will show here.',
            );
          }
          final docs = [...data.documents]..sort((a, b) => (b.needsAck ? 1 : 0) - (a.needsAck ? 1 : 0));
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              if (data.toAcknowledge > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ApiBanner(
                    message: data.toAcknowledge == 1
                        ? tr('1 document needs your acknowledgement')
                        : '${data.toAcknowledge} ${tr('documents need your acknowledgement')}',
                  ),
                ),
              for (var i = 0; i < docs.length; i++)
                FadeSlideIn(
                  delay: Duration(milliseconds: 40 * (i > 5 ? 5 : i)),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _DocumentCard(doc: docs[i], busy: _busy.contains(docs[i].id), onAck: () => _ack(docs[i])),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({required this.doc, required this.busy, required this.onAck});
  final MyDocument doc;
  final bool busy;
  final VoidCallback onAck;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final d = doc;
    final Color tone = d.needsAck
        ? p.warning
        : d.isExpired
            ? p.danger
            : p.info;
    final String line;
    Color? lineColor;
    if (d.isExpired) {
      line = '${tr('Expired')} ${Fmt.date(d.expiryDate)}';
      lineColor = p.danger;
    } else if (d.needsAck) {
      line = '${tr('Added')} ${Fmt.date(d.createdAt)} · ${tr('please read and acknowledge')}';
    } else if (d.acknowledgedAt != null) {
      line = '${tr('Acknowledged')} ${Fmt.date(d.acknowledgedAt)} ✓';
      lineColor = p.success;
    } else if (d.expiryDate != null) {
      line = '${tr('Valid till')} ${Fmt.date(d.expiryDate)}';
      if (d.expiresSoon) lineColor = p.warning;
    } else {
      line = Fmt.date(d.createdAt);
    }
    return GlassCard(
      padding: const EdgeInsets.all(14),
      borderColor: d.needsAck ? p.warning.withValues(alpha: 0.45) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TintIcon(icon: d.isExpired ? Icons.event_busy_rounded : Icons.description_rounded, color: tone),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.title, style: context.tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(line, style: context.tt.bodySmall!.copyWith(color: lineColor), maxLines: 2),
                    if (d.description != null && d.description!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(d.description!, style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                ),
              ),
              if (d.typeLabel != null) ...[
                const SizedBox(width: 8),
                StatusChip(status: d.type ?? 'DOC', label: d.typeLabel, kind: StatusKind.neutral, dense: true),
              ],
            ],
          ),
          if (d.fileRemoved)
            const Padding(padding: EdgeInsets.only(top: 10), child: Align(alignment: Alignment.centerLeft, child: RemovedFileChip()))
          else if (d.needsAck)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  Expanded(
                    child: SoftButton(
                      label: 'Open',
                      icon: Icons.open_in_new_rounded,
                      height: 40,
                      onPressed: () => openRemoteFile(context, d.fileUrl),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GradientButton(
                      key: ValueKey('ack-${d.id}'),
                      label: 'Acknowledge',
                      icon: Icons.task_alt_rounded,
                      height: 40,
                      fontSize: 13,
                      loading: busy,
                      onPressed: onAck,
                    ),
                  ),
                ],
              ),
            )
          else
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => openRemoteFile(context, d.fileUrl),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(tr('Open')),
              ),
            ),
        ],
      ),
    );
  }
}

// =============================================================================
// My history
// =============================================================================

class MyHistoryPage extends StatelessWidget {
  const MyHistoryPage({super.key});

  static (IconData, Color Function(AppPalette)) _style(String type) {
    if (type.contains('JOIN')) return (Icons.login_rounded, (p) => p.success);
    if (type.contains('PROMOT')) return (Icons.trending_up_rounded, (p) => p.violet);
    if (type.contains('TRANSFER')) return (Icons.swap_horiz_rounded, (p) => p.info);
    if (type.contains('CONVER') || type.contains('CONFIRM')) return (Icons.verified_rounded, (p) => p.primary);
    if (type.contains('SALARY') || type.contains('INCREMENT')) return (Icons.payments_rounded, (p) => p.success);
    if (type.contains('EXIT') || type.contains('END')) return (Icons.logout_rounded, (p) => p.danger);
    return (Icons.history_rounded, (p) => p.accent);
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'My history',
      subtitle: 'Your journey here',
      child: ApiLoader<List<JobEvent>>(
        loader: ProfileExtrasService.instance.history,
        builder: (context, events, refresh) {
          if (events.isEmpty) {
            return const EmptyState(icon: Icons.timeline_rounded, title: 'Nothing here yet', message: 'Joining, promotions and transfers will show here.');
          }
          final p = context.pal;
          final now = DateTime.now();
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            itemCount: events.length,
            itemBuilder: (context, i) {
              final e = events[i];
              final (icon, colorOf) = _style(e.type);
              final c = colorOf(p);
              final upcoming = e.effectiveDate != null && e.effectiveDate!.isAfter(now);
              final details = [
                for (final ch in e.changes)
                  if (ch.newValue != null) '${ch.label}: ${ch.oldValue == null ? '' : '${ch.oldValue} → '}${ch.newValue}',
              ];
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 34,
                      child: Column(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: upcoming ? p.surface : c.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                              border: Border.all(color: c, width: upcoming ? 1.5 : 0),
                            ),
                            child: Icon(icon, size: 16, color: c),
                          ),
                          if (i < events.length - 1)
                            Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 2), color: p.hairline)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 18, top: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.label, style: context.tt.titleSmall),
                            Text(
                              [Fmt.date(e.effectiveDate), if (upcoming) tr('upcoming')].join(' · '),
                              style: context.tt.bodySmall!.copyWith(color: upcoming ? p.primary : null),
                            ),
                            for (final d in details)
                              Padding(padding: const EdgeInsets.only(top: 2), child: Text(d, style: context.tt.bodySmall)),
                            if (e.note != null && e.note!.isNotEmpty)
                              Padding(padding: const EdgeInsets.only(top: 2), child: Text(e.note!, style: context.tt.bodySmall)),
                            if (e.raw['letter'] != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: e.letterUrl == null
                                    ? const RemovedFileChip(title: 'Letter')
                                    : Pressable(
                                        onTap: () => openRemoteFile(context, e.letterUrl),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.description_outlined, size: 16, color: p.primary),
                                            const SizedBox(width: 4),
                                            Text(tr('View letter'), style: context.tt.labelMedium!.copyWith(color: p.primary)),
                                          ],
                                        ),
                                      ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// =============================================================================
// Request a correction
// =============================================================================

const _addressFields = ['address', 'state', 'district', 'taluka', 'pincode'];

const _groups = <(String, IconData, List<String>)>[
  ('Personal', Icons.person_outline_rounded, ['first_name', 'middle_name', 'last_name', 'date_of_birth', 'gender']),
  ('Contact', Icons.call_outlined, ['email', 'mobile', 'alternate_mobile', 'personal_email']),
  ('Address', Icons.home_outlined, _addressFields),
  ('Emergency contact', Icons.health_and_safety_outlined, ['emergency_contact_name', 'emergency_contact_number', 'emergency_contact_relation']),
  ('Bank and IDs', Icons.account_balance_outlined,
      ['pan_number', 'pf_uan', 'esi_ip_number', 'bank_account_number', 'bank_ifsc', 'bank_name', 'bank_branch', 'upi_id']),
];

/// Today's value as people read it.
String _shown(ChangeField f, String? v) {
  if (v == null || v.trim().isEmpty) return tr('empty');
  if (f.isDate) {
    final d = DateTime.tryParse(v);
    return d == null ? v : Fmt.date(d);
  }
  if (f.isGender) return tr(Fmt.humanize(v));
  return v;
}

class CorrectionRequestPage extends StatefulWidget {
  const CorrectionRequestPage({super.key});

  @override
  State<CorrectionRequestPage> createState() => _CorrectionRequestPageState();
}

class _CorrectionRequestPageState extends State<CorrectionRequestPage> {
  final Map<String, TextEditingController> _edits = {};
  final Map<String, DateTime> _dates = {};
  final Map<String, String> _choices = {};

  /// New address parts (only set after the address editor said Done).
  Map<String, String>? _address;
  final _reason = TextEditingController();
  String? _proof;
  bool _reviewing = false;
  bool _busy = false;
  ApiResult<dynamic>? _result;
  String? _localError;
  late Future<ApiResult<List<ChangeField>>> _load = ProfileExtrasService.instance.fields();

  @override
  void dispose() {
    for (final c in _edits.values) {
      c.dispose();
    }
    _reason.dispose();
    super.dispose();
  }

  bool _isOpen(ChangeField f) => _edits.containsKey(f.field) || _dates.containsKey(f.field) || _choices.containsKey(f.field);

  void _open(ChangeField f) {
    setState(() {
      _localError = null;
      if (f.isDate) {
        _dates[f.field] = DateTime.tryParse(f.current ?? '') ?? DateTime(1995);
      } else if (f.isGender) {
        _choices[f.field] = (f.current ?? 'MALE').toUpperCase();
      } else {
        _edits[f.field] = TextEditingController(text: f.current ?? '');
      }
    });
  }

  void _undo(ChangeField f) {
    setState(() {
      _edits.remove(f.field)?.dispose();
      _dates.remove(f.field);
      _choices.remove(f.field);
    });
  }

  /// field -> new value, only what really differs from today.
  Map<String, String> _changes(List<ChangeField> fields) {
    final byField = {for (final f in fields) f.field: f};
    String cur(String k) => (byField[k]?.current ?? '').trim();
    final out = <String, String>{};
    for (final e in _edits.entries) {
      final v = e.value.text.trim();
      if (v != cur(e.key)) out[e.key] = v;
    }
    for (final e in _dates.entries) {
      final v = Fmt.ymd(e.value);
      if (v != cur(e.key)) out[e.key] = v;
    }
    for (final e in _choices.entries) {
      if (e.value != cur(e.key).toUpperCase()) out[e.key] = e.value;
    }
    for (final e in (_address ?? const <String, String>{}).entries) {
      if (e.value.trim().toLowerCase() != cur(e.key).toLowerCase() && byField.containsKey(e.key)) out[e.key] = e.value.trim();
    }
    return out;
  }

  Future<void> _editAddress(List<ChangeField> fields) async {
    final byField = {for (final f in fields) f.field: f};
    String cur(String k) => _address?[k] ?? byField[k]?.current ?? '';
    Place? place(String k) => cur(k).trim().isEmpty ? null : Place(cur(k).trim());
    final v = await pushPage<AddressValue>(
      context,
      AddressEditorPage(
        initial: AddressValue(
          address: cur('address'),
          state: place('state'),
          district: place('district'),
          taluka: place('taluka'),
          pincode: cur('pincode'),
        ),
      ),
    );
    if (v != null && mounted) {
      setState(() {
        _address = v.asFields;
        _localError = null;
      });
    }
  }

  Future<void> _pickProof() async {
    final files = await chooseAttachments(context);
    if (files.isNotEmpty && mounted) setState(() => _proof = files.first);
  }

  void _review(List<ChangeField> fields) {
    final changes = _changes(fields);
    String? err;
    if (changes.isEmpty) {
      err = 'Change at least one field first.';
    } else {
      final byField = {for (final f in fields) f.field: f};
      for (final k in changes.keys) {
        final f = byField[k];
        if (f != null && changes[k]!.isEmpty && const ['first_name', 'last_name', 'email', 'mobile'].contains(k)) {
          err = '${f.label}: ${tr('this cannot be empty.')}';
          break;
        }
      }
    }
    if (err != null) {
      setState(() => _localError = tr(err!));
      return;
    }
    setState(() {
      _localError = null;
      _result = null;
      _reviewing = true;
    });
  }

  Future<void> _send(List<ChangeField> fields) async {
    final changes = _changes(fields);
    String? err;
    if (_reason.text.trim().length < 3) {
      err = 'Tell HR why (a few words).';
    } else if (_proof == null && fields.any((f) => f.needsProof && changes.containsKey(f.field))) {
      err = 'Attach a proof for the fields marked "Proof needed".';
    }
    if (err != null) {
      setState(() {
        _localError = tr(err!);
        _result = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _localError = null;
      _result = null;
    });
    final r = await ProfileExtrasService.instance.create(changes: changes, reason: _reason.text, proofPath: _proof);
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(r.message);
      return;
    }
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_reviewing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _reviewing) setState(() => _reviewing = false);
      },
      child: PageScaffold(
        title: _reviewing ? 'Check and send' : 'Request a correction',
        subtitle: _reviewing ? 'Step 2 of 2' : "Change what's wrong. HR checks it first",
        child: FutureBuilder<ApiResult<List<ChangeField>>>(
          future: _load,
          builder: (context, snap) {
            final r = snap.data;
            if (r == null) return const Center(child: CircularProgressIndicator());
            if (!r.ok) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ApiBanner.result(r),
                    const SizedBox(height: 10),
                    SoftButton(
                      label: tr('Try again'),
                      icon: Icons.refresh_rounded,
                      onPressed: () => setState(() => _load = ProfileExtrasService.instance.fields()),
                    ),
                  ],
                ),
              );
            }
            final fields = r.data!;
            return _reviewing ? _reviewStep(context, fields) : _editStep(context, fields);
          },
        ),
      ),
    );
  }

  // ------------------------------------------------------------ step 1

  Widget _editStep(BuildContext context, List<ChangeField> fields) {
    final byField = {for (final f in fields) f.field: f};
    final used = <String>{};
    final groups = <Widget>[];
    for (final g in _groups) {
      final rows = <Widget>[];
      if (identical(g.$3, _addressFields)) {
        final present = _addressFields.where(byField.containsKey).toList();
        used.addAll(present);
        if (present.isNotEmpty) rows.add(_addressRow(context, fields, present.map((k) => byField[k]!).toList()));
      } else {
        for (final k in g.$3) {
          final f = byField[k];
          if (f == null) continue;
          used.add(k);
          rows.add(_fieldRow(context, f));
        }
      }
      if (rows.isNotEmpty) groups.add(_Group(title: g.$1, icon: g.$2, children: rows));
    }
    final rest = fields.where((f) => !used.contains(f.field)).toList();
    if (rest.isNotEmpty) {
      groups.add(_Group(title: 'Other', icon: Icons.more_horiz_rounded, children: [for (final f in rest) _fieldRow(context, f)]));
    }

    final changes = _changes(fields);
    final proof = fields.any((f) => f.needsProof && changes.containsKey(f.field));
    final n = changes.length;
    return Column(
      children: [
        Expanded(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: groups,
          ),
        ),
        if (_localError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: ApiBanner(message: _localError!),
          ),
        CorrectionBottomBar(
          title: n == 0 ? tr('No changes yet') : (n == 1 ? '1 ${tr('change')}' : '$n ${tr('changes')}'),
          note: n == 0 ? tr('Tap Change on what is wrong') : tr(proof ? 'Proof needed' : 'Goes to HR'),
          child: GradientButton(
            key: const ValueKey('review-correction'),
            label: tr('Review'),
            trailingIcon: Icons.chevron_right_rounded,
            expanded: false,
            height: 44,
            onPressed: () => _review(fields),
          ),
        ),
      ],
    );
  }

  Widget _fieldRow(BuildContext context, ChangeField f) {
    final open = _isOpen(f);
    Widget? editor;
    if (open) {
      if (f.isDate) {
        editor = DateField(
          label: tr('New value'),
          value: _dates[f.field],
          onChanged: (d) => setState(() => _dates[f.field] = d),
          firstDate: DateTime(1940),
          lastDate: DateTime.now().subtract(const Duration(days: 1)),
        );
      } else if (f.isGender) {
        editor = PickerField<String>(
          label: tr('New value'),
          value: _choices[f.field],
          onChanged: (v) => setState(() => _choices[f.field] = v),
          options: const [
            PickerOption(value: 'MALE', label: 'Male'),
            PickerOption(value: 'FEMALE', label: 'Female'),
            PickerOption(value: 'OTHER', label: 'Other'),
          ],
        );
      } else {
        editor = AppTextField(
          key: ValueKey('edit-${f.field}'),
          controller: _edits[f.field],
          label: tr('New value'),
          onChanged: (_) => setState(() {}),
          keyboardType: f.isPhone
              ? TextInputType.phone
              : f.isEmail
                  ? TextInputType.emailAddress
                  : TextInputType.text,
          textCapitalization: f.field.contains('name') && !f.field.contains('bank')
              ? TextCapitalization.words
              : (const ['pan_number', 'bank_ifsc'].contains(f.field) ? TextCapitalization.characters : TextCapitalization.none),
        );
      }
    }
    final newValue = _edits[f.field]?.text.trim() ??
        (_dates[f.field] != null ? Fmt.ymd(_dates[f.field]!) : _choices[f.field]);
    final changed = open && newValue != null && newValue != (f.current ?? '').trim() &&
        !(f.isGender && newValue == (f.current ?? '').toUpperCase());
    return _Row(
      field: f,
      value: _shown(f, f.current),
      open: open,
      changed: changed,
      onChange: () => _open(f),
      onUndo: () => _undo(f),
      editor: editor,
      newText: changed ? _shown(f, newValue) : null,
    );
  }

  Widget _addressRow(BuildContext context, List<ChangeField> fields, List<ChangeField> parts) {
    final now = {for (final f in parts) f.field: f.current};
    final pending = parts.any((f) => f.pending);
    final changed = _address != null && _changes(fields).keys.any(_addressFields.contains);
    final fake = ChangeField({
      'field': 'address_block',
      'label': tr('Address'),
      'pending': pending,
      'needs_proof': parts.any((f) => f.needsProof),
    });
    final current = AddressValue.compose(now);
    return _Row(
      field: fake,
      value: current.isEmpty ? tr('empty') : current,
      open: false,
      changed: changed,
      onChange: () => _editAddress(fields),
      onUndo: () => setState(() => _address = null),
      editor: null,
      newText: changed ? AddressValue.compose(_address!) : null,
      tapToEdit: true,
    );
  }

  // ------------------------------------------------------------ step 2

  Widget _reviewStep(BuildContext context, List<ChangeField> fields) {
    final p = context.pal;
    final byField = {for (final f in fields) f.field: f};
    final changes = _changes(fields);
    final proofFor = [for (final k in changes.keys) if (byField[k]?.needsProof ?? false) byField[k]!.label];
    final proofNeeded = proofFor.isNotEmpty;
    return Column(
      children: [
        Expanded(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
              const SectionHeader(title: 'What changes'),
              const SizedBox(height: 6),
              for (final e in changes.entries)
                Container(
                  key: ValueKey('rv-${e.key}'),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(byField[e.key]?.label ?? Fmt.humanize(e.key),
                          style: context.tt.labelMedium!.copyWith(color: p.textMuted, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(
                            text: byField[e.key] == null ? '' : _shown(byField[e.key]!, byField[e.key]!.current),
                            style: TextStyle(color: p.textMuted, decoration: TextDecoration.lineThrough),
                          ),
                          const TextSpan(text: '  →  '),
                          TextSpan(
                            text: byField[e.key] == null ? e.value : _shown(byField[e.key]!, e.value),
                            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700),
                          ),
                        ]),
                        style: context.tt.bodyMedium,
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              AppTextField(
                key: const ValueKey('correction-reason'),
                controller: _reason,
                label: tr('Reason'),
                hint: tr('Spelling mistake in my surname'),
                maxLines: 3,
                minLines: 2,
              ),
              const SizedBox(height: 12),
              Pressable(
                onTap: _pickProof,
                child: Container(
                  key: const ValueKey('correction-proof'),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _proof != null ? p.success : (proofNeeded ? p.warning : p.hairline),
                      width: proofNeeded && _proof == null ? 1.5 : 1,
                    ),
                    color: proofNeeded && _proof == null ? p.warning.withValues(alpha: 0.07) : p.surface,
                  ),
                  child: Row(
                    children: [
                      Icon(_proof == null ? Icons.attach_file_rounded : Icons.check_circle_rounded,
                          size: 20, color: _proof == null ? (proofNeeded ? p.warning : p.primary) : p.success),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _proof == null
                                  ? (proofNeeded ? '${tr('Proof needed for')} ${proofFor.join(', ')}' : tr('Attach proof (optional)'))
                                  : _proof!.split(RegExp(r'[\\/]')).last,
                              style: context.tt.titleSmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (_proof == null && proofNeeded)
                              Text(tr('PAN card, Aadhaar, passport or bank letter'), style: context.tt.bodySmall),
                          ],
                        ),
                      ),
                      if (_proof != null)
                        AppIconButton(icon: Icons.close_rounded, size: 30, tooltip: 'Remove', onTap: () => setState(() => _proof = null))
                      else
                        Text(tr('Attach'), style: context.tt.labelLarge!.copyWith(color: p.primary)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(tr('HR sees old and new side by side. You can cancel while it is pending.'), style: context.tt.bodySmall),
              if (_result != null) ...[
                const SizedBox(height: 12),
                ApiBanner.result(_result!),
              ] else if (_localError != null) ...[
                const SizedBox(height: 12),
                ApiBanner(message: _localError!),
              ],
            ],
          ),
        ),
        CorrectionBottomBar(
          expandChild: true,
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: SoftButton(
                  label: tr('Back'),
                  height: 44,
                  onPressed: _busy ? null : () => setState(() => _reviewing = false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: GradientButton(
                  key: const ValueKey('send-correction'),
                  label: tr('Send to HR'),
                  icon: Icons.send_rounded,
                  height: 44,
                  loading: _busy,
                  onPressed: () => _send(fields),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.icon, required this.children});
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TintIcon(icon: icon, color: p.primary, size: 28),
              const SizedBox(width: 10),
              Text(tr(title), style: context.tt.titleSmall!.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < children.length; i++) ...[
            Divider(height: 1, color: p.hairline),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.field,
    required this.value,
    required this.open,
    required this.changed,
    required this.onChange,
    required this.onUndo,
    required this.editor,
    required this.newText,
    this.tapToEdit = false,
  });
  final ChangeField field;
  final String value;
  final bool open;
  final bool changed;
  final VoidCallback onChange;
  final VoidCallback onUndo;
  final Widget? editor;
  final String? newText;

  /// The address row opens its editor again on tap (no inline editor).
  final bool tapToEdit;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final f = field;
    Widget chip(String label, Color fg, Color bg, VoidCallback? onTap, {Key? key, IconData? icon}) => Pressable(
          key: key,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
                Text(tr(label), style: context.tt.labelMedium!.copyWith(color: fg, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        );

    final Widget trailing;
    if (f.pending) {
      trailing = chip('With HR', p.warning, p.warning.withValues(alpha: 0.12), null, icon: Icons.hourglass_top_rounded);
    } else if (changed && tapToEdit) {
      trailing = chip('Changed', p.success, p.success.withValues(alpha: 0.12), onChange, key: ValueKey('field-${f.field}'), icon: Icons.check_rounded);
    } else if (open) {
      trailing = chip('Undo', p.danger, p.danger.withValues(alpha: 0.1), onUndo, key: ValueKey('field-${f.field}'));
    } else {
      trailing = chip('Change', p.primary, p.primarySoft, onChange, key: ValueKey('field-${f.field}'));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.label, style: context.tt.titleSmall),
                    const SizedBox(height: 1),
                    Text(
                      f.pending ? tr('A request for this is with HR') : value,
                      style: context.tt.bodySmall,
                      maxLines: tapToEdit ? 3 : 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (f.needsProof && !f.pending) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: p.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                  child: Text(tr('Proof'), style: context.tt.labelSmall!.copyWith(color: p.warning, fontWeight: FontWeight.w800)),
                ),
              ],
              const SizedBox(width: 8),
              trailing,
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: editor != null ? Padding(padding: const EdgeInsets.only(bottom: 8), child: editor) : const SizedBox(width: double.infinity),
        ),
        if (newText != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: p.success.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.success.withValues(alpha: 0.28)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${tr('New')}: ', style: TextStyle(color: p.textMuted)),
                      TextSpan(text: newText, style: TextStyle(color: p.success, fontWeight: FontWeight.w700)),
                    ]),
                    style: context.tt.bodySmall,
                  ),
                ),
                if (tapToEdit)
                  InkWell(
                    key: ValueKey('undo-${f.field}'),
                    onTap: onUndo,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(tr('Undo'), style: context.tt.labelMedium!.copyWith(color: p.danger, fontWeight: FontWeight.w800)),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

// =============================================================================
// My requests
// =============================================================================

class MyCorrectionsPage extends StatefulWidget {
  const MyCorrectionsPage({super.key});

  @override
  State<MyCorrectionsPage> createState() => _MyCorrectionsPageState();
}

class _MyCorrectionsPageState extends State<MyCorrectionsPage> {
  int _epoch = 0;

  Future<void> _new() async {
    final msg = await pushPage<String>(context, const CorrectionRequestPage());
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      setState(() => _epoch++);
    }
  }

  Future<void> _cancel(ChangeRequest r) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Cancel this request?',
      message: 'HR will not see it any more. You can send a new one later.',
      confirmLabel: 'Cancel request',
      cancelLabel: 'Keep',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final res = await ProfileExtrasService.instance.cancel(r.id);
    if (!mounted) return;
    showAppSnack(context, res.message, error: !res.ok);
    if (res.ok) setState(() => _epoch++);
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'My requests',
      subtitle: 'Profile corrections',
      floatingActionButton: GradientFab(label: 'New request', icon: Icons.edit_rounded, onPressed: _new),
      child: ApiLoader<List<ChangeRequest>>(
        reloadKey: _epoch,
        loader: ProfileExtrasService.instance.myRequests,
        builder: (context, rows, refresh) {
          if (rows.isEmpty) {
            return const EmptyState(
              icon: Icons.fact_check_outlined,
              title: 'No requests yet',
              message: 'If something in your profile is wrong, send a correction to HR.',
            );
          }
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              for (final r in rows)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: _RequestCard(request: r, onCancel: () => _cancel(r))),
            ],
          );
        },
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, required this.onCancel});
  final ChangeRequest request;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final r = request;
    final kind = switch (r.status) {
      'APPROVED' || 'APPLIED' => StatusKind.success,
      'REJECTED' => StatusKind.danger,
      'CANCELLED' => StatusKind.neutral,
      _ => StatusKind.warning,
    };
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('${tr('Sent')} ${Fmt.date(r.createdAt)}', style: context.tt.bodySmall)),
              StatusChip(status: r.status, label: Fmt.humanize(r.status), kind: kind, dense: true),
            ],
          ),
          const SizedBox(height: 8),
          for (final c in r.changes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.label, style: context.tt.labelMedium!.copyWith(color: p.textSecondary)),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(
                        text: c.oldValue == null || c.oldValue!.isEmpty ? tr('empty') : c.oldValue,
                        style: TextStyle(color: p.textMuted, decoration: TextDecoration.lineThrough),
                      ),
                      const TextSpan(text: '  →  '),
                      TextSpan(text: c.newValue ?? '', style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700)),
                    ]),
                    style: context.tt.bodyMedium,
                  ),
                ],
              ),
            ),
          if (r.reason.isNotEmpty) Text('${tr('Reason')}: ${r.reason}', style: context.tt.bodySmall),
          if (r.reviewNote != null && r.reviewNote!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${r.reviewedBy ?? tr('HR')}: ${r.reviewNote}', style: context.tt.bodySmall!.copyWith(color: kind == StatusKind.danger ? p.danger : null)),
            ),
          if (r.isPending)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onCancel,
                style: TextButton.styleFrom(foregroundColor: p.danger),
                child: Text(tr('Cancel request')),
              ),
            ),
        ],
      ),
    );
  }
}

// =============================================================================
// One-time photo
// =============================================================================

bool _photoAsked = false;

/// After sign-in: when the employee has no face photo and may set it once,
/// ask once per app run. "Later" just closes it.
Future<void> maybeAskForPhoto(BuildContext context) async {
  if (_photoAsked) return;
  _photoAsked = true;
  final res = await EmployeeService.instance.load();
  if (!res.ok || !(res.data?.canSetOwnPhoto ?? false) || !context.mounted) return;
  await pushPage<bool>(context, const OneTimePhotoPage());
}

class OneTimePhotoPage extends StatefulWidget {
  const OneTimePhotoPage({super.key});

  @override
  State<OneTimePhotoPage> createState() => _OneTimePhotoPageState();
}

class _OneTimePhotoPageState extends State<OneTimePhotoPage> {
  String? _photo;
  Uint8List? _bytes;
  bool _busy = false;
  ApiResult<dynamic>? _result;

  Future<void> _take() async {
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1280,
        imageQuality: 88,
      );
      final bytes = x == null ? null : await x.readAsBytes();
      if (x != null && mounted) {
        setState(() {
          _photo = x.path;
          _bytes = bytes;
          _result = null;
        });
      }
    } catch (_) {
      if (mounted) showAppSnack(context, 'Could not open the camera. Check the permission and try again.', error: true);
    }
  }

  Future<void> _save() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Use this photo?',
      message: 'You can set it only once. After this only HR can change it.',
      confirmLabel: 'Save photo',
      warning: true,
      icon: Icons.face_rounded,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    final r = await ProfileExtrasService.instance.setPhoto(_photo!);
    if (!mounted) return;
    if (r.ok) {
      showAppSnack(context, r.message);
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget tick(String t) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_rounded, size: 16, color: p.success),
            const SizedBox(width: 4),
            Text(tr(t), style: context.tt.bodySmall),
          ],
        );
    return PageScaffold(
      title: 'Add your photo',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Center(
            child: Container(
              width: 168,
              height: 168,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: p.primary.withValues(alpha: 0.5), width: 3),
                color: p.primary.withValues(alpha: 0.08),
              ),
              clipBehavior: Clip.antiAlias,
              child: _photo == null
                  ? Icon(Icons.face_retouching_natural_rounded, size: 72, color: p.primary)
                  : (_bytes == null ? Icon(Icons.check_rounded, size: 72, color: p.success) : Image.memory(_bytes!, fit: BoxFit.cover)),
            ),
          ),
          const SizedBox(height: 18),
          Text(tr('One-time upload used for face attendance.'), style: context.tt.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            tr('After this only HR can change it, so take it in good light.'),
            style: context.tt.bodyMedium!.copyWith(color: p.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 6, children: [tick('Good light'), tick('No cap or mask'), tick('Only you')]),
          if (_result != null) ...[
            const SizedBox(height: 14),
            ApiBanner.result(_result!),
          ],
          const SizedBox(height: 20),
          if (_photo == null)
            GradientButton(key: const ValueKey('take-photo'), label: 'Take photo', icon: Icons.camera_front_rounded, onPressed: _take)
          else ...[
            GradientButton(label: 'Save photo', icon: Icons.check_rounded, loading: _busy, onPressed: _save),
            const SizedBox(height: 10),
            SoftButton(label: 'Retake', icon: Icons.refresh_rounded, onPressed: _busy ? null : _take),
          ],
          const SizedBox(height: 6),
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('Later'))),
        ],
      ),
    );
  }
}
