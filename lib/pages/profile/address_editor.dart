import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/location_model.dart';
import '../../services/location_service.dart';
import '../../widgets/common_widgets.dart';

final _pinRe = RegExp(r'^[1-9][0-9]{5}$');

/// The address parts of a correction request. Names go to HR as text, so a
/// name the employee typed (not in the master) works too.
class AddressValue {
  const AddressValue({this.address = '', this.state, this.district, this.taluka, this.pincode = ''});

  final String address;
  final Place? state;
  final Place? district;
  final Place? taluka;
  final String pincode;

  /// field -> text, the way the correction request names them.
  Map<String, String> get asFields => {
        'address': address.trim(),
        'state': state?.name ?? '',
        'district': district?.name ?? '',
        'taluka': taluka?.name ?? '',
        'pincode': pincode.trim(),
      };

  /// "Flat 12, Kothrud · Haveli · Pune · Maharashtra · 411038"
  static String compose(Map<String, String?> f) => [f['address'], f['taluka'], f['district'], f['state'], f['pincode']]
      .map((e) => e?.trim() ?? '')
      .where((e) => e.isNotEmpty)
      .join(' · ');
}

/// Change address: search by pincode or area name, then State -> District ->
/// Taluka (each unlocks after the one above), then house / street.
class AddressEditorPage extends StatefulWidget {
  const AddressEditorPage({super.key, required this.initial});
  final AddressValue initial;

  @override
  State<AddressEditorPage> createState() => _AddressEditorPageState();
}

class _AddressEditorPageState extends State<AddressEditorPage> {
  late final _pin = TextEditingController(text: widget.initial.pincode);
  final _pinFocus = FocusNode();
  late final _address = TextEditingController(text: widget.initial.address);
  Place? _state, _district, _taluka;

  /// The pincode that goes in the request: today's, a picked row's, or six
  /// digits typed in the box. The box itself also takes area names.
  late String _pincode = widget.initial.pincode;

  /// Talukas of the picked row (used when the district has no id).
  List<Place> _pinTalukas = const [];

  Timer? _debounce;
  bool _searching = false;
  List<PincodeHit>? _hits;

  /// Last answer, shown again when the box is tapped with the same digits.
  String? _lastQuery;
  List<PincodeHit>? _lastHits;
  String? _searchError;
  PincodeHit? _picked;
  int _searchSeq = 0;
  String? _localError;

  @override
  void initState() {
    super.initState();
    _state = widget.initial.state;
    _district = widget.initial.district;
    _taluka = widget.initial.taluka;
    _resolveIds();
    _pinFocus.addListener(_onFocus);
  }

  /// Back in the box with the same digits: show the list again.
  void _onFocus() {
    if (!_pinFocus.hasFocus || _hits != null || _searching) return;
    final q = _pin.text.trim();
    if (q.length < 3) return;
    if (q == _lastQuery && _lastHits != null) {
      setState(() => _hits = _lastHits);
    } else {
      setState(() => _searching = true);
      _search(q);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _pin.dispose();
    _pinFocus.dispose();
    _address.dispose();
    super.dispose();
  }

  /// Today's names come as text: match them to the master so the next list can load.
  Future<void> _resolveIds() async {
    Place? match(List<Place>? list, Place? p) {
      if (p == null || !p.typed || list == null) return p;
      final n = p.name.trim().toLowerCase();
      for (final x in list) {
        if (x.name.toLowerCase() == n) return x;
      }
      return p;
    }

    final s0 = _state, d0 = _district, t0 = _taluka;
    final s = match((await LocationService.instance.states()).data, s0);
    // Stop if the employee already picked something else meanwhile.
    if (!mounted || _state != s0) return;
    _state = s;
    if (s?.id != null && d0 != null) {
      final d = match((await LocationService.instance.districts(s!.id!)).data, d0);
      if (!mounted || _district != d0) return;
      _district = d;
      if (d?.id != null && t0 != null) {
        final t = match((await LocationService.instance.talukas(d!.id!)).data, t0);
        if (!mounted || _taluka != t0) return;
        _taluka = t;
      }
    }
    if (mounted) setState(() {});
  }

  // --------------------------------------------------------------- search

  /// pincode/search/ from 3 characters: digits match the start of a
  /// pincode, letters an area or locality name.
  void _onType(String v) {
    final t = v.trim();
    if (RegExp(r'^[0-9]{6}$').hasMatch(t)) _pincode = t;
    _debounce?.cancel();
    _searchSeq++; // drop any answer still on its way
    final q = v.trim();
    setState(() {
      _picked = null;
      _localError = null;
    });
    if (q.length < 3) {
      setState(() {
        _hits = null;
        _searching = false;
        _searchError = null;
      });
      return;
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(q));
  }

  Future<void> _search(String q) async {
    final seq = ++_searchSeq;
    final r = await LocationService.instance.search(q);
    if (!mounted || seq != _searchSeq) return;
    setState(() {
      _searching = false;
      _hits = r.ok ? r.data : null;
      _searchError = r.ok ? null : r.message;
      if (r.ok) {
        _lastQuery = q;
        _lastHits = r.data;
      }
    });
  }

  /// A locality: fills pincode, state, district and taluka, puts the
  /// locality in the house / street / area line (replacing what was there)
  /// and closes the list.
  void _pickHit(PincodeHit h) {
    FocusScope.of(context).unfocus();
    _debounce?.cancel();
    _searchSeq++;
    setState(() {
      _picked = h;
      _hits = null;
      _searching = false;
      _pin.text = h.pincode;
      _pincode = h.pincode;
      _address.text = h.locality;
      _state = h.state ?? _state;
      _district = h.district;
      _taluka = h.taluka;
      _pinTalukas = h.taluka == null ? const [] : [h.taluka!];
    });
  }

  // ------------------------------------------------------------- cascading

  void _setState(Place? s) {
    if (s?.name.toLowerCase() != _state?.name.toLowerCase()) {
      _district = null;
      _taluka = null;
      _pinTalukas = const [];
    }
    _state = s;
  }

  void _setDistrict(Place? d) {
    if (d?.name.toLowerCase() != _district?.name.toLowerCase()) _taluka = null;
    _district = d;
  }

  Future<void> _pick(int level) async {
    FocusScope.of(context).unfocus();
    final Place? picked;
    if (level == 0) {
      picked = await showLocationPicker(context, title: tr('State'), selected: _state, load: LocationService.instance.states);
    } else if (level == 1) {
      final sid = _state?.id;
      picked = await showLocationPicker(
        context,
        title: '${tr('District in')} ${_state!.name}',
        selected: _district,
        load: sid == null ? null : () => LocationService.instance.districts(sid),
      );
    } else {
      final did = _district?.id;
      final fromPin = _pinTalukas;
      picked = await showLocationPicker(
        context,
        title: '${tr('Taluka in')} ${_district!.name}',
        selected: _taluka,
        load: did != null
            ? () => LocationService.instance.talukas(did)
            : fromPin.isNotEmpty
                ? () async => ApiResult(ok: true, statusCode: 200, message: '', data: fromPin)
                : null,
      );
    }
    if (picked == null || !mounted) return;
    setState(() {
      if (level == 0) {
        _setState(picked);
      } else if (level == 1) {
        _setDistrict(picked);
      } else {
        _taluka = picked;
      }
    });
  }

  void _done() {
    final typed = _pin.text.trim();
    // Digits typed but not a full pincode (letters are an area search).
    if (RegExp(r'^[0-9]+$').hasMatch(typed) && !_pinRe.hasMatch(typed)) {
      setState(() => _localError = tr('Enter a valid 6-digit pincode.'));
      return;
    }
    if (typed.isEmpty) _pincode = '';
    final pin = _pincode.trim();
    if (pin.isNotEmpty && !_pinRe.hasMatch(pin)) {
      setState(() => _localError = tr('Enter a valid 6-digit pincode.'));
      return;
    }
    Navigator.of(context).pop(AddressValue(
      address: _address.text.trim(),
      state: _state,
      district: _district,
      taluka: _taluka,
      pincode: pin,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Change address',
      subtitle: 'Search a pincode or area, the rest fills itself',
      child: Column(
        children: [
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                ..._searchBox(context),
                const SizedBox(height: 14),
                _LocationCard(
                  state: _state,
                  district: _district,
                  taluka: _taluka,
                  onTap: _pick,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  key: const ValueKey('addr-line'),
                  controller: _address,
                  label: tr('House, street, area'),
                  icon: Icons.home_outlined,
                  maxLines: 3,
                  minLines: 2,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.words,
                ),
                if (_localError != null) ...[
                  const SizedBox(height: 12),
                  ApiBanner(message: _localError!),
                ],
              ],
            ),
          ),
          CorrectionBottomBar(
            note: tr('Names you type go to HR as you typed them'),
            child: GradientButton(
              key: const ValueKey('addr-done'),
              label: tr('Done'),
              icon: Icons.check_rounded,
              expanded: false,
              height: 44,
              onPressed: _done,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _searchBox(BuildContext context) {
    final p = context.pal;
    final hits = _hits;
    final spinner = _searching
        ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
        : null;
    return [
      AppTextField(
        key: const ValueKey('addr-pin'),
        controller: _pin,
        focusNode: _pinFocus,
        label: tr('Pincode or area'),
        icon: Icons.search_rounded,
        keyboardType: TextInputType.text,
        textCapitalization: TextCapitalization.words,
        onChanged: _onType,
        suffix: spinner,
      ),
      if (_searchError != null)
        _Strip(icon: Icons.error_outline_rounded, color: p.danger, text: _searchError!)
      else if (hits != null && hits.isEmpty)
        _Strip(
          key: const ValueKey('pin-not-found'),
          icon: Icons.info_outline_rounded,
          color: p.warning,
          text: tr('Nothing found. Pick below, or type your own.'),
        )
      else if (hits != null)
        Container(
          key: const ValueKey('pin-areas'),
          margin: const EdgeInsets.only(top: 8),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.hairline),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, 6))],
          ),
          clipBehavior: Clip.antiAlias,
          constraints: const BoxConstraints(maxHeight: 264),
          child: Scrollbar(
            child: ListView.separated(
              key: const ValueKey('pin-areas-list'),
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: hits.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: p.hairline),
              itemBuilder: (context, i) => InkWell(
                key: ValueKey('area-$i'),
                onTap: () => _pickHit(hits[i]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  child: Row(
                    children: [
                      Icon(Icons.place_outlined, size: 16, color: p.textMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(hits[i].locality, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      // Different pincodes can share a locality name.
                      if (!_pinRe.hasMatch(_pin.text.trim())) ...[
                        const SizedBox(width: 8),
                        Text(hits[i].pincode,
                            style: context.tt.bodySmall!.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        )
      else if (_picked != null)
        _Strip(
          key: const ValueKey('pin-found'),
          icon: Icons.check_circle_rounded,
          color: p.success,
          text: '${_picked!.locality} · ${_picked!.pincode}',
        ),
    ];
  }
}

class _Strip extends StatelessWidget {
  const _Strip({super.key, required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: context.tt.bodySmall!.copyWith(color: context.pal.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// State, District, Taluka as three linked steps.
class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.state, required this.district, required this.taluka, required this.onTap});
  final Place? state, district, taluka;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final values = [state, district, taluka];
    final labels = ['State', 'District', 'Taluka'];
    final keys = ['loc-state', 'loc-district', 'loc-taluka'];
    final hints = [
      ['Pick a state', 'Pick a state'],
      ['Pick a district', 'Pick the state first'],
      ['Pick a taluka', 'Pick the district first'],
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.place_outlined, size: 15, color: p.textMuted),
              const SizedBox(width: 6),
              Text(tr('LOCATION'),
                  style: context.tt.labelSmall!.copyWith(color: p.textMuted, letterSpacing: 0.8, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < 3; i++)
            _Step(
              key: ValueKey(keys[i]),
              index: i,
              label: tr(labels[i]),
              value: values[i]?.name,
              locked: i > 0 && values[i - 1] == null,
              hint: tr(hints[i][i > 0 && values[i - 1] == null ? 1 : 0]),
              last: i == 2,
              lineDone: values[i] != null,
              onTap: () => onTap(i),
              divider: i > 0,
            ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    super.key,
    required this.index,
    required this.label,
    required this.value,
    required this.locked,
    required this.hint,
    required this.last,
    required this.lineDone,
    required this.onTap,
    required this.divider,
  });
  final int index;
  final String label;
  final String? value;
  final bool locked;
  final String hint;
  final bool last;
  final bool lineDone;
  final VoidCallback onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final done = value != null;
    final dot = Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? p.primary : (locked ? p.ground : p.surface),
        border: Border.all(color: done ? p.primary : (locked ? p.hairline : p.primary), width: 1.6),
      ),
      child: done
          ? Icon(Icons.check_rounded, size: 15, color: p.onPrimary)
          : Text('${index + 1}',
              style: context.tt.labelSmall!.copyWith(color: locked ? p.textMuted : p.primary, fontWeight: FontWeight.w800)),
    );
    return Opacity(
      opacity: locked ? 0.75 : 1,
      child: InkWell(
        onTap: locked ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 26,
                child: Column(
                  children: [
                    Expanded(child: index == 0 ? const SizedBox() : Container(width: 1.6, color: done ? p.primary : p.hairline)),
                    dot,
                    Expanded(child: last ? const SizedBox() : Container(width: 1.6, color: lineDone ? p.primary : p.hairline)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(border: divider ? Border(top: BorderSide(color: p.hairline)) : null),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: context.tt.bodySmall!.copyWith(color: p.textMuted, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 1),
                            Text(
                              value ?? hint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: done ? context.tt.titleSmall : context.tt.bodyMedium!.copyWith(color: p.textMuted),
                            ),
                          ],
                        ),
                      ),
                      Icon(locked ? Icons.lock_outline_rounded : Icons.chevron_right_rounded, size: locked ? 17 : 22, color: p.textMuted),
                      const SizedBox(width: 4),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// Compact searchable picker
// =============================================================================

/// A compact list with search. [load] null means there is no list (a typed
/// parent): the employee types the name. Returns the pick, or a typed [Place].
Future<Place?> showLocationPicker(
  BuildContext context, {
  required String title,
  required Future<ApiResult<List<Place>>> Function()? load,
  Place? selected,
}) {
  return showModalBottomSheet<Place>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.5),
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => _PickerSheet(title: title, load: load, selected: selected),
  );
}

class _PickerSheet extends StatefulWidget {
  const _PickerSheet({required this.title, required this.load, this.selected});
  final String title;
  final Future<ApiResult<List<Place>>> Function()? load;
  final Place? selected;

  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  final _q = TextEditingController();
  List<Place>? _all;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (widget.load == null) {
      setState(() => _all = const []);
      return;
    }
    setState(() => _error = null);
    final r = await widget.load!();
    if (!mounted) return;
    setState(() {
      _all = r.ok ? r.data! : null;
      _error = r.ok ? null : r.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final mq = MediaQuery.of(context);
    final q = _q.text.trim();
    final ql = q.toLowerCase();
    final all = _all;
    final list = all == null ? const <Place>[] : (ql.isEmpty ? all : all.where((x) => x.name.toLowerCase().contains(ql)).toList());
    final exact = all?.any((x) => x.name.toLowerCase() == ql) ?? false;
    final showTyped = q.isNotEmpty && !exact;
    final count = all == null
        ? ''
        : ql.isEmpty
            ? '${all.length}'
            : '${list.length} ${tr('of')} ${all.length}';

    final rows = <Widget>[];
    String? letter;
    for (var i = 0; i < list.length; i++) {
      final x = list[i];
      final l = x.name.isEmpty ? '' : x.name[0].toUpperCase();
      if (ql.isEmpty && l != letter) {
        letter = l;
        rows.add(Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 2),
          child: Text(l, style: context.tt.labelSmall!.copyWith(color: p.textMuted, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
        ));
      }
      final sel = widget.selected != null && widget.selected!.name.toLowerCase() == x.name.toLowerCase();
      rows.add(InkWell(
        key: ValueKey('pick-${x.name}'),
        onTap: () => Navigator.of(context).pop(x),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(color: sel ? p.primarySoft : null, borderRadius: BorderRadius.circular(10)),
          child: Row(
            children: [
              Expanded(child: _Highlight(text: x.name, query: q, selected: sel)),
              if (sel) Icon(Icons.check_rounded, size: 18, color: p.primary),
            ],
          ),
        ),
      ));
    }

    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        height: (mq.size.height - mq.viewInsets.bottom) * 0.78,
        decoration: BoxDecoration(color: p.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(22))),
        padding: EdgeInsets.fromLTRB(14, 8, 14, 10 + mq.padding.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: p.textMuted.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(4))),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(child: Text(widget.title, style: context.tt.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 8),
                Text(count, style: context.tt.bodySmall),
                const Spacer(),
                AppIconButton(icon: Icons.close_rounded, size: 32, tooltip: 'Close', onTap: () => Navigator.of(context).maybePop()),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(color: p.ground, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 18, color: p.textMuted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('pick-search'),
                      controller: _q,
                      autofocus: widget.load == null,
                      onChanged: (_) => setState(() {}),
                      textCapitalization: TextCapitalization.words,
                      inputFormatters: [LengthLimitingTextInputFormatter(100)],
                      style: context.tt.bodyMedium,
                      decoration: InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        hintText: tr(widget.load == null ? 'Type the name' : 'Search'),
                      ),
                    ),
                  ),
                  if (q.isNotEmpty)
                    InkWell(
                      onTap: () => setState(_q.clear),
                      child: Icon(Icons.close_rounded, size: 17, color: p.textMuted),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ApiBanner(message: _error!),
                          const SizedBox(height: 8),
                          SoftButton(label: tr('Try again'), icon: Icons.refresh_rounded, expanded: false, onPressed: _fetch),
                        ],
                      ),
                    )
                  : all == null
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: EdgeInsets.zero,
                          children: [
                            ...rows,
                            if (all.isEmpty)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(6, 14, 6, 6),
                                child: Text(tr('No list for this one. Type the name above.'), style: context.tt.bodySmall),
                              )
                            else if (list.isEmpty)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(6, 14, 6, 6),
                                child: Text('${tr('No match for')} "$q".', style: context.tt.bodySmall),
                              ),
                          ],
                        ),
            ),
            if (showTyped)
              Container(
                decoration: BoxDecoration(border: Border(top: BorderSide(color: p.hairline))),
                padding: const EdgeInsets.only(top: 4),
                child: InkWell(
                  key: const ValueKey('pick-typed'),
                  onTap: () => Navigator.of(context).pop(Place(q)),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 17, color: p.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('${tr('Use')} "$q" ${tr('as typed')}',
                              style: context.tt.titleSmall!.copyWith(color: p.primary), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  const _Highlight({required this.text, required this.query, required this.selected});
  final String text;
  final String query;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final base = context.tt.bodyMedium!.copyWith(
      color: selected ? p.primary : p.textPrimary,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
    );
    final k = query.isEmpty ? -1 : text.toLowerCase().indexOf(query.toLowerCase());
    if (k < 0) return Text(text, style: base, maxLines: 1, overflow: TextOverflow.ellipsis);
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: text.substring(0, k)),
        TextSpan(
          text: text.substring(k, k + query.length),
          style: TextStyle(backgroundColor: p.warning.withValues(alpha: 0.22), fontWeight: FontWeight.w800),
        ),
        TextSpan(text: text.substring(k + query.length)),
      ]),
      style: base,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Shared bottom bar for the correction page.
class CorrectionBottomBar extends StatelessWidget {
  const CorrectionBottomBar({super.key, required this.child, this.note, this.title, this.expandChild = false});
  final Widget child;

  /// The child takes the whole bar (two buttons side by side).
  final bool expandChild;
  final String? note;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.hairline)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, -4))],
      ),
      child: expandChild
          ? child
          : Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null) Text(title!, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                      if (note != null) Text(note!, style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                child,
              ],
            ),
    );
  }
}
