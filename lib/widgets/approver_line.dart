import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../core/network/api_service.dart';
import '../core/theme/app_theme.dart';
import 'common_widgets.dart';

/// approvals/flows/preview/ answer: who acts on my request.
class FlowPreview extends JsonModel {
  const FlowPreview(super.raw);

  int get levels => Json.intOf(raw['levels']) ?? 0;
  List<Map<String, dynamic>> get steps => Json.list(raw['steps']).map(Json.map).toList();

  List<String> namesAt(int i) => i < steps.length
      ? Json.list(steps[i]['people']).map((p) => Json.str(Json.map(p)['name']) ?? '').where((n) => n.isNotEmpty).toList()
      : const [];

  String? get message => str('message');
}

/// Batch 62: a small "Goes to: <name>" line on request forms. Quiet when the
/// preview cannot be read.
class ApproverLine extends StatefulWidget {
  const ApproverLine({super.key, required this.module});

  /// LEAVE, ATTENDANCE_REQUEST, COMP_OFF, GATEPASS, EXIT, REIMBURSEMENT, LOAN,
  /// SHIFT_SWAP, OPTIONAL_HOLIDAY, PROFILE_CHANGE ...
  final String module;

  static final Map<String, FlowPreview> _cache = {};

  @visibleForTesting
  static void clearCache() => _cache.clear();

  static String _names(List<String> n) => n.isEmpty
      ? ''
      : n.length <= 2
          ? n.join(', ')
          : '${n.take(2).join(', ')} ${tr('+{0} more', [n.length - 2])}';

  @override
  State<ApproverLine> createState() => _ApproverLineState();
}

class _ApproverLineState extends State<ApproverLine> {
  FlowPreview? _p;

  @override
  void initState() {
    super.initState();
    _p = ApproverLine._cache[widget.module];
    if (_p == null) _load();
  }

  Future<void> _load() async {
    final r = await ApiService.instance.post(ApiConfig.flowPreview, body: {'module': widget.module});
    if (!r.ok || !mounted) return;
    final p = FlowPreview(Json.map(r.data));
    ApproverLine._cache[widget.module] = p;
    setState(() => _p = p);
  }

  @override
  Widget build(BuildContext context) {
    final f = _p;
    if (f == null) return const SizedBox.shrink();
    final pal = context.pal;
    final String text;
    if (f.levels == 0) {
      text = tr('Approved as soon as it is raised.');
    } else {
      final first = ApproverLine._names(f.namesAt(0));
      final second = ApproverLine._names(f.namesAt(1));
      text = [
        if (first.isNotEmpty) tr('Goes to: {0}', [first]),
        if (second.isNotEmpty) tr('then {0}', [second]),
      ].join(', ');
      if (text.isEmpty && f.message == null) return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        key: ValueKey('approver-${widget.module}'),
        children: [
          Icon(Icons.how_to_reg_outlined, size: 16, color: pal.textMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text.isEmpty ? (f.message ?? '') : text,
                style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}
