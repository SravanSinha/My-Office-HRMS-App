import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../widgets/attachments.dart';
import '../../widgets/common_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/tax_model.dart';
import '../../services/tax_service.dart';

/// One editable declaration line.
class _Draft {
  _Draft({this.item, required this.section, String amount = '', String description = '', this.senior = false})
      : amount = TextEditingController(text: amount),
        description = TextEditingController(text: description);

  factory _Draft.from(TaxItem i) => _Draft(
        item: i,
        section: i.section,
        amount: i.declared == i.declared.roundToDouble() ? i.declared.toStringAsFixed(0) : i.declared.toStringAsFixed(2),
        description: i.description,
        senior: i.isSenior,
      );

  final TaxItem? item;
  String section;
  final TextEditingController amount;
  final TextEditingController description;
  bool senior;
  bool dirty = false;

  int? get id => item?.id;
  bool get locked => item?.locked ?? false;

  void dispose() {
    amount.dispose();
    description.dispose();
  }
}

/// Declaration lines, rent and previous employer, with proof upload.
class TaxDeclarationPage extends StatefulWidget {
  const TaxDeclarationPage({super.key, required this.taxYear});
  final int taxYear;

  @override
  State<TaxDeclarationPage> createState() => _TaxDeclarationPageState();
}

class _TaxDeclarationPageState extends State<TaxDeclarationPage> {
  TaxOverview? _o;
  ApiResult<TaxOverview>? _loadResult;
  bool _loading = true;
  bool _saving = false;
  int? _uploadingId;
  ApiResult<dynamic>? _saveResult;
  String? _localError;

  final List<_Draft> _drafts = [];
  final List<int> _deleted = [];
  bool _metro = false;
  final _landlord = TextEditingController();
  final _pan = TextEditingController();
  final _prevName = TextEditingController();
  final _prevSalary = TextEditingController();
  final _prevTds = TextEditingController();
  final _prevPt = TextEditingController();
  final _prevPf = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final d in _drafts) {
      d.dispose();
    }
    for (final c in [_landlord, _pan, _prevName, _prevSalary, _prevTds, _prevPt, _prevPf]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await TaxService.instance.overview(taxYear: widget.taxYear);
    if (!mounted) return;
    setState(() {
      _loadResult = r;
      _loading = false;
      if (r.ok) _apply(r.data!);
    });
  }

  String _money(double v) => v == 0 ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2));

  void _apply(TaxOverview o) {
    _o = o;
    for (final d in _drafts) {
      d.dispose();
    }
    _drafts
      ..clear()
      ..addAll(o.items.map(_Draft.from));
    _deleted.clear();
    _metro = o.metroCity;
    _landlord.text = o.landlordName;
    _pan.text = o.landlordPan;
    _prevName.text = o.prevEmployerName;
    _prevSalary.text = _money(o.prevTaxableSalary);
    _prevTds.text = _money(o.prevTds);
    _prevPt.text = _money(o.prevProfessionalTax);
    _prevPf.text = _money(o.prevPf);
  }

  bool get _canEdit => _o?.declarationWindow.isOpen ?? false;

  void _add() {
    final o = _o;
    if (o == null || o.sections.isEmpty) return;
    setState(() => _drafts.add(_Draft(section: o.sections.first.code)..dirty = true));
  }

  void _remove(_Draft d) {
    setState(() {
      if (d.id != null) _deleted.add(d.id!);
      _drafts.remove(d);
      d.dispose();
    });
  }

  /// Errors the backend sends per row (`items: {"0": {...}}`) as readable lines.
  List<String> _lines(ApiResult<dynamic> r) {
    final out = <String>[];
    r.errors.forEach((key, value) {
      if (key == 'items' && value is Map) {
        value.forEach((row, fields) {
          final n = (int.tryParse('$row') ?? 0) + 1;
          if (fields is Map) {
            fields.forEach((f, msgs) => out.add('Item $n · ${Json.humanize('$f')}: ${msgs is List ? msgs.join(' ') : msgs}'));
          } else {
            out.add('Item $n: $fields');
          }
        });
      } else {
        out.add('${Json.humanize(key)}: ${value is List ? value.join(' ') : value}');
      }
    });
    return out;
  }

  Future<void> _save({required bool submit}) async {
    final o = _o;
    if (o == null) return;
    // Local checks: a new or changed line needs a section and an amount.
    final rows = <Map<String, dynamic>>[];
    for (final d in _drafts) {
      if (d.locked) continue;
      if (d.id != null && !d.dirty) continue;
      final amount = d.amount.text.trim();
      if (amount.isEmpty || double.tryParse(amount) == null) {
        setState(() => _localError = 'Enter an amount for every item (numbers only).');
        return;
      }
      rows.add({
        if (d.id != null) 'id': d.id,
        'section': d.section,
        'declared_amount': amount,
        'description': d.description.text.trim(),
        'is_senior_citizen': d.senior,
      });
    }
    if (submit) {
      final ok = await showConfirmDialog(
        context,
        title: tr('Submit your declaration?'),
        message: tr('HR will use it to work out your TDS. You can still add proofs afterwards.'),
        confirmLabel: tr('Submit'),
      );
      if (!ok || !mounted) return;
    }
    setState(() {
      _saving = true;
      _saveResult = null;
      _localError = null;
    });
    final r = await TaxService.instance.saveDeclaration(
      taxYear: widget.taxYear,
      items: rows,
      deleteItemIds: List.of(_deleted),
      metroCity: _metro,
      landlordName: _landlord.text,
      landlordPan: _pan.text,
      prevEmployerName: _prevName.text,
      prevTaxableSalary: _prevSalary.text,
      prevTds: _prevTds.text,
      prevProfessionalTax: _prevPt.text,
      prevPf: _prevPf.text,
      submit: submit,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (r.ok) {
        _apply(r.data!);
      } else {
        _saveResult = r;
      }
    });
    if (r.ok) showAppSnack(context, r.message);
  }

  Future<void> _upload(_Draft d) async {
    final id = d.id;
    if (id == null) return;
    final paths = await chooseAttachments(context);
    if (paths.isEmpty || !mounted) return;
    setState(() => _uploadingId = id);
    final r = await TaxService.instance.uploadProof(itemId: id, filePath: paths.first);
    if (!mounted) return;
    setState(() => _uploadingId = null);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    return PageScaffold(
      title: tr('Declarations'),
      subtitle: o == null ? 'Tax year ${taxYearName(widget.taxYear)}' : 'Tax year ${o.taxYear}',
      child: _loading
          ? const Padding(padding: EdgeInsets.all(16), child: SkeletonList())
          : (_loadResult != null && !_loadResult!.ok)
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ApiBanner.result(_loadResult!),
                    const SizedBox(height: 12),
                    SoftButton(label: tr('Try again'), icon: Icons.refresh_rounded, onPressed: _load),
                  ],
                )
              : _form(o!),
    );
  }

  static String taxYearName(int start) => '$start-${((start + 1) % 100).toString().padLeft(2, '0')}';

  Widget _form(TaxOverview o) {
    final p = context.pal;
    final edit = _canEdit;
    final proofOpen = o.proofWindow.isOpen;
    final sections = o.sections;
    String labelOf(String code) => sections.where((s) => s.code == code).firstOrNull?.label ?? Fmt.humanize(code);
    final old = o.regime == 'OLD';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
      children: [
        if (!edit)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ApiBanner(message: 'Declarations are ${o.declarationWindow.state == 'NOT_OPEN' ? 'not open yet' : 'closed'}. ${o.declarationWindow.label}.'),
          ),
        if (!old)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.info.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.info.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: p.info, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(tr('Deductions below are used only under the Old regime. You are on the New regime.'), style: context.tt.bodySmall),
                  ),
                ],
              ),
            ),
          ),
        Row(
          children: [
            Expanded(child: Text(tr('Declared items'), style: context.tt.titleMedium)),
            if (o.submitted) StatusChip(status: 'SUBMITTED', label: tr('Submitted'), kind: StatusKind.success, dense: true),
          ],
        ),
        const SizedBox(height: 10),
        if (_drafts.isEmpty)
          GlassCard(child: Text(tr('Nothing declared yet. Add rent, PPF, insurance and similar items.'), style: context.tt.bodyMedium)),
        for (final d in _drafts)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ItemCard(
              draft: d,
              sections: sections,
              labelOf: labelOf,
              canEdit: edit && !d.locked,
              proofOpen: proofOpen,
              uploading: _uploadingId == d.id,
              onChanged: () => setState(() => d.dirty = true),
              onRemove: edit && !d.locked ? () => _remove(d) : null,
              onUpload: () => _upload(d),
            ),
          ),
        if (edit)
          SoftButton(label: tr('Add item'), icon: Icons.add_rounded, onPressed: sections.isEmpty ? null : _add),
        SectionHeader(title: tr('Rent (for HRA)')),
        GlassCard(
          child: Column(
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _metro,
                onChanged: edit ? (v) => setState(() => _metro = v) : null,
                title: Text(tr('I live in a metro city'), style: context.tt.bodyMedium),
              ),
              AppTextField(controller: _landlord, label: tr('Landlord name'), icon: Icons.person_outline_rounded, enabled: edit, textCapitalization: TextCapitalization.words),
              const SizedBox(height: 12),
              AppTextField(
                controller: _pan,
                label: tr('Landlord PAN (if rent is above ₹1 lakh a year)'),
                icon: Icons.badge_outlined,
                enabled: edit,
                maxLength: 10,
                textCapitalization: TextCapitalization.characters,
              ),
            ],
          ),
        ),
        SectionHeader(title: tr('Previous employer (this year)')),
        GlassCard(
          child: Column(
            children: [
              AppTextField(controller: _prevName, label: tr('Employer name'), icon: Icons.business_outlined, enabled: edit, textCapitalization: TextCapitalization.words),
              const SizedBox(height: 12),
              _money2(_prevSalary, 'Taxable salary paid', edit),
              const SizedBox(height: 12),
              _money2(_prevTds, 'TDS deducted', edit),
              const SizedBox(height: 12),
              _money2(_prevPt, 'Professional tax paid', edit),
              const SizedBox(height: 12),
              _money2(_prevPf, 'PF contribution', edit),
            ],
          ),
        ),
        if (_localError != null) ...[
          const SizedBox(height: 14),
          ApiBanner(message: _localError!),
        ],
        if (_saveResult != null) ...[
          const SizedBox(height: 14),
          ApiBanner(message: _saveResult!.message, errors: _lines(_saveResult!)),
        ],
        if (edit) ...[
          const SizedBox(height: 18),
          GradientButton(label: o.submitted ? 'Save and submit again' : 'Submit declaration', icon: Icons.send_rounded, loading: _saving, onPressed: _saving ? null : () => _save(submit: true)),
          const SizedBox(height: 10),
          SoftButton(label: tr('Save as draft'), icon: Icons.save_outlined, onPressed: _saving ? null : () => _save(submit: false)),
        ],
      ],
    );
  }

  Widget _money2(TextEditingController c, String label, bool enabled) => AppTextField(
        controller: c,
        label: label,
        icon: Icons.currency_rupee_rounded,
        enabled: enabled,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      );
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.draft,
    required this.sections,
    required this.labelOf,
    required this.canEdit,
    required this.proofOpen,
    required this.uploading,
    required this.onChanged,
    required this.onRemove,
    required this.onUpload,
  });

  final _Draft draft;
  final List<TaxSection> sections;
  final String Function(String) labelOf;
  final bool canEdit;
  final bool proofOpen;
  final bool uploading;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;
  final VoidCallback onUpload;

  StatusKind _kind(String s) {
    switch (s) {
      case 'APPROVED':
        return StatusKind.success;
      case 'PENDING':
        return StatusKind.warning;
      case 'REJECTED':
        return StatusKind.danger;
      default:
        return StatusKind.neutral;
    }
  }

  String _proofLabel(String s) {
    switch (s) {
      case 'NOT_SUBMITTED':
        return 'No proof';
      case 'PENDING':
        return 'Under review';
      default:
        return Fmt.humanize(s);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final item = draft.item;
    final isHealth = draft.section.startsWith('SEC_126');
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: canEdit
                    ? PickerField<String>(
                        label: tr('Section'),
                        icon: Icons.folder_open_rounded,
                        options: [for (final s in sections) PickerOption(value: s.code, label: s.label)],
                        value: draft.section,
                        onChanged: (v) {
                          draft.section = v;
                          onChanged();
                        },
                      )
                    : Text(labelOf(draft.section), style: context.tt.titleSmall),
              ),
              if (onRemove != null) ...[
                const SizedBox(width: 6),
                IconButton(onPressed: onRemove, icon: Icon(Icons.delete_outline_rounded, color: p.danger)),
              ],
            ],
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: draft.amount,
            label: tr('Yearly amount'),
            icon: Icons.currency_rupee_rounded,
            enabled: canEdit,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => onChanged(),
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: draft.description,
            label: tr('Description (optional)'),
            icon: Icons.notes_rounded,
            enabled: canEdit,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => onChanged(),
          ),
          if (isHealth)
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: draft.senior,
              onChanged: canEdit
                  ? (v) {
                      draft.senior = v;
                      onChanged();
                    }
                  : null,
              title: Text(tr('Senior citizen'), style: context.tt.bodyMedium),
            ),
          if (item != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.attach_file_rounded, size: 18, color: p.textMuted),
                const SizedBox(width: 6),
                Text(tr('Proof'), style: context.tt.labelMedium),
                const SizedBox(width: 8),
                StatusChip(status: item.proofStatus, label: _proofLabel(item.proofStatus), kind: _kind(item.proofStatus), dense: true),
                const Spacer(),
                if (item.proofUrl != null)
                  TextButton(onPressed: () => openRemoteFile(context, item.proofUrl), child: Text(tr('View'))),
              ],
            ),
            if (item.proofStatus == 'APPROVED' && item.approvedAmount != null)
              Text(tr('Approved amount {0}', [Fmt.money(item.approvedAmount)]), style: context.tt.bodySmall!.copyWith(color: p.success)),
            if (item.proofStatus == 'REJECTED' && item.reviewNote.isNotEmpty)
              Text(tr('Rejected: {0}', [item.reviewNote]), style: context.tt.bodySmall!.copyWith(color: p.danger)),
            if (proofOpen && item.proofStatus != 'APPROVED' && !draft.dirty) ...[
              const SizedBox(height: 8),
              SoftButton(
                label: item.proofStatus == 'NOT_SUBMITTED' ? 'Upload proof' : 'Upload a new proof',
                icon: Icons.upload_file_rounded,
                height: 44,
                onPressed: uploading ? null : onUpload,
              ),
              if (uploading)
                const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
            ],
            if (draft.dirty && proofOpen && item.proofStatus != 'APPROVED')
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(tr('Save your changes before uploading a proof.'), style: context.tt.bodySmall),
              ),
          ] else if (draft.id == null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(tr('Save first, then you can upload a proof.'), style: context.tt.bodySmall),
            ),
        ],
      ),
    );
  }
}
