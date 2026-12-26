import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../models/org_model.dart';
import '../../services/org_service.dart';
import '../../widgets/common_widgets.dart';

/// Colour and words for today's status dot.
(Color, String) orgStatus(BuildContext context, String? today) {
  final p = context.pal;
  return switch (today) {
    'PRESENT' => (p.success, tr('Present')),
    'HALF_DAY' => (p.warning, tr('Half day')),
    'ON_LEAVE' => (p.info, tr('On leave')),
    'ABSENT' => (p.danger, tr('Absent')),
    'NOT_IN' => (p.textMuted, tr('Not in yet')),
    null => (p.textMuted, ''),
    _ => (p.textMuted, Fmt.humanize(today)),
  };
}

/// Photo (or initials) with today's status dot.
class OrgAvatar extends StatelessWidget {
  const OrgAvatar({super.key, required this.node, this.size = 44});
  final OrgNode node;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (color, _) = orgStatus(context, node.today);
    final dot = math.max(10.0, size * 0.26);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AppAvatar(name: node.name, imageUrl: node.photoUrl, size: size),
          if (node.today != null)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.pal.surface, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Batch 62: Team structure — who reports to whom, as a tree you can pan and
/// zoom, or as an indented list. Branches load when opened.
class TeamStructurePage extends StatefulWidget {
  const TeamStructurePage({super.key});

  @override
  State<TeamStructurePage> createState() => _TeamStructurePageState();
}

class _TeamStructurePageState extends State<TeamStructurePage> with SingleTickerProviderStateMixin {
  static const double cardW = 132, cardH = 124, hGap = 14, vGap = 58, pad = 40;
  static const int firstShown = 5;

  OrgChart? _chart;
  String? _error;
  bool _loading = true;
  int _view = 0; // 0 tree, 1 list
  String _query = '';
  List<OrgNode> _remote = const [];
  int _searchSeq = 0;

  final Set<int> _open = {};
  final Set<int> _showAll = {};
  final Set<int> _busy = {};
  final Map<int, OrgNode> _byId = {};
  final Map<int, int> _parentOf = {};

  final TransformationController _tc = TransformationController();
  final ValueNotifier<bool> _compact = ValueNotifier(false);
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));
  Animation<Matrix4>? _move;
  Size _viewport = Size.zero;
  final Map<int, Offset> _pos = {}; // top-left of each visible card
  final ScrollController _listScroll = ScrollController();
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tc.addListener(() => _compact.value = _tc.value.getMaxScaleOnAxis() < 0.5);
    _anim.addListener(() {
      final m = _move;
      if (m != null) _tc.value = m.value;
    });
    _load();
  }

  @override
  void dispose() {
    _anim.dispose();
    _tc.dispose();
    _compact.dispose();
    _listScroll.dispose();
    _search.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------- data

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await OrgService.instance.chart();
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _loading = false;
        _error = r.message;
      });
      return;
    }
    final c = r.data!;
    _open.clear();
    _showAll.clear();
    _chart = c;
    _index();
    // Start with my own line open (and my team), or the top level of the company.
    final me = c.me;
    if (me != null && _byId.containsKey(me)) {
      for (final id in _ancestors(me)) {
        _open.add(id);
      }
      if (!c.isAll) _open.add(me);
    }
    for (final r in c.roots) {
      _open.add(r.id);
    }
    setState(() => _loading = false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reset(animate: false));
  }

  void _index() {
    _byId.clear();
    _parentOf.clear();
    void walk(OrgNode n, int? parent) {
      _byId[n.id] = n;
      if (parent != null) _parentOf[n.id] = parent;
      for (final c in n.children) {
        walk(c, n.id);
      }
    }

    for (final r in _chart?.roots ?? const <OrgNode>[]) {
      walk(r, null);
    }
  }

  List<int> _ancestors(int id) {
    final out = <int>[];
    var cur = _parentOf[id];
    while (cur != null && !out.contains(cur)) {
      out.insert(0, cur);
      cur = _parentOf[cur];
    }
    return out;
  }

  Future<bool> _ensureLoaded(OrgNode n) async {
    if (!n.needsLoad) return true;
    setState(() => _busy.add(n.id));
    final r = await OrgService.instance.children(n.id);
    if (!mounted) return false;
    setState(() => _busy.remove(n.id));
    if (!r.ok) {
      showAppSnack(context, r.message, error: true);
      return false;
    }
    n.children = r.data!;
    n.raw['has_more'] = false;
    _index();
    return true;
  }

  Future<void> _toggle(OrgNode n) async {
    if (_open.contains(n.id)) {
      setState(() => _open.remove(n.id));
      return;
    }
    if (!await _ensureLoaded(n)) return;
    setState(() => _open.add(n.id));
  }

  // ----------------------------------------------------------------- layout

  /// Children drawn under [n] in the tree: the first five of a big team until
  /// "+N more" is tapped. A null entry is the "+N more" card.
  List<OrgNode?> _treeKids(OrgNode n) {
    if (!_open.contains(n.id)) return const [];
    final kids = n.children;
    if (kids.length <= firstShown + 1 || _showAll.contains(n.id)) return kids;
    return [...kids.take(firstShown), null];
  }

  double _width(OrgNode n, Map<int, double> memo) {
    final kids = _treeKids(n);
    double w = 0;
    for (final k in kids) {
      w += (k == null ? cardW : _width(k, memo)) + hGap;
    }
    w = kids.isEmpty ? cardW : w - hGap;
    return memo[n.id] = math.max(cardW, w);
  }

  /// Places every visible card; returns the canvas size, the lines and the
  /// "+N more" cards.
  (Size, List<(Offset, Offset)>, List<(Offset, OrgNode)>) _layout() {
    _pos.clear();
    final memo = <int, double>{};
    final lines = <(Offset, Offset)>[];
    final more = <(Offset, OrgNode)>[];
    double maxDepth = 0;
    void place(OrgNode n, double left, int depth) {
      final w = memo[n.id]!;
      final x = left + w / 2 - cardW / 2;
      final y = pad + depth * (cardH + vGap);
      _pos[n.id] = Offset(x, y);
      maxDepth = math.max(maxDepth, depth.toDouble());
      final kids = _treeKids(n);
      if (kids.isEmpty) return;
      double total = 0;
      for (final k in kids) {
        total += (k == null ? cardW : memo[k.id]!) + hGap;
      }
      total -= hGap;
      var cx = left + w / 2 - total / 2;
      final from = Offset(x + cardW / 2, y + cardH);
      for (final k in kids) {
        final kw = k == null ? cardW : memo[k.id]!;
        final ky = pad + (depth + 1) * (cardH + vGap);
        lines.add((from, Offset(cx + kw / 2, ky)));
        if (k == null) {
          more.add((Offset(cx, ky), n));
          maxDepth = math.max(maxDepth, depth + 1.0);
        } else {
          place(k, cx, depth + 1);
        }
        cx += kw + hGap;
      }
    }

    double left = pad;
    for (final r in _chart!.roots) {
      _width(r, memo);
      place(r, left, 0);
      left += memo[r.id]! + hGap * 3;
    }
    final size = Size(left - hGap * 3 + pad, pad * 2 + (maxDepth + 1) * (cardH + vGap));
    return (size, lines, more);
  }

  // ------------------------------------------------------------ view moves

  void _animateTo(Matrix4 target, {bool animate = true}) {
    if (!animate) {
      _tc.value = target;
      return;
    }
    _move = Matrix4Tween(begin: _tc.value.clone(), end: target)
        .animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _anim.forward(from: 0);
  }

  /// Centres [id] at [scale]; [at] is how far down the screen it sits.
  void _focus(int id, {double scale = 1, double at = 0.38, bool animate = true}) {
    final p = _pos[id];
    if (p == null || _viewport == Size.zero) return;
    final cx = p.dx + cardW / 2, cy = p.dy + cardH / 2;
    final dx = _viewport.width / 2 - cx * scale;
    final dy = _viewport.height * at - cy * scale;
    _animateTo(
        Matrix4.identity()
          ..translate(dx, dy)
          ..scale(scale),
        animate: animate);
  }

  /// Back to where the page started: me (with the people above in view), or
  /// the top person.
  void _reset({bool animate = true}) {
    final me = _chart?.me;
    if (me != null && _pos.containsKey(me)) {
      final above = _ancestors(me).length;
      _focus(me, scale: above > 0 ? 0.85 : 1, at: above > 0 ? 0.6 : 0.38, animate: animate);
      return;
    }
    final id = _chart?.roots.firstOrNull?.id;
    if (id != null) _focus(id, animate: animate);
  }

  void _fit(Size canvas) {
    if (_viewport == Size.zero) return;
    final s = math.min(1.0, math.min(_viewport.width / canvas.width, _viewport.height / canvas.height));
    final dx = (_viewport.width - canvas.width * s) / 2;
    final dy = math.max(0.0, (_viewport.height - canvas.height * s) / 2);
    _animateTo(Matrix4.identity()
      ..translate(dx, dy)
      ..scale(s));
  }

  void _zoom(double by) {
    final s = _tc.value.getMaxScaleOnAxis();
    final next = (s * by).clamp(0.2, 2.0);
    final f = next / s;
    final c = Offset(_viewport.width / 2, _viewport.height / 2);
    final m = Matrix4.identity()
      ..translate(c.dx, c.dy)
      ..scale(f)
      ..translate(-c.dx, -c.dy);
    _animateTo(m * _tc.value);
  }

  /// Opens the branches down to [id] and shows it.
  Future<void> _reveal(int id) async {
    if (!_byId.containsKey(id)) {
      // Not loaded yet (company search): walk down its reporting line.
      final up = await OrgService.instance.reportingChain(id);
      if (!mounted || !up.ok) return;
      for (final m in up.data!.reversed) {
        final n = _byId[m.id];
        if (n == null) continue;
        if (!await _ensureLoaded(n)) return;
        _open.add(n.id);
      }
      if (!_byId.containsKey(id)) {
        if (mounted) showAppSnack(context, 'Could not find this person in your team structure.', error: true);
        return;
      }
    }
    for (final a in _ancestors(id)) {
      final n = _byId[a]!;
      if (!await _ensureLoaded(n)) return;
      _open.add(a);
      final kids = n.children;
      final i = kids.indexWhere((k) => k.id == id || _ancestors(id).contains(k.id));
      if (i >= firstShown) _showAll.add(a);
    }
    if (!mounted) return;
    setState(() {
      _query = '';
      _search.clear();
      _remote = const [];
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_view == 0) {
        _focus(id);
      } else {
        final rows = _rows();
        final i = rows.indexWhere((r) => r.$1.id == id);
        if (i >= 0 && _listScroll.hasClients) {
          _listScroll.animateTo(math.min(i * 62.0, _listScroll.position.maxScrollExtent),
              duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
        }
      }
    });
  }

  // ----------------------------------------------------------------- search

  Future<void> _onSearch(String q) async {
    setState(() => _query = q.trim());
    final seq = ++_searchSeq;
    if (_query.length < 2) {
      setState(() => _remote = const []);
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (seq != _searchSeq || !mounted) return;
    final r = await OrgService.instance.search(_query);
    if (seq != _searchSeq || !mounted) return;
    setState(() => _remote = r.ok ? r.data! : const []);
  }

  List<OrgNode> _matches() {
    final q = _query.toLowerCase();
    final local = _byId.values
        .where((n) => n.name.toLowerCase().contains(q) || n.code.toLowerCase().contains(q))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final seen = local.map((e) => e.id).toSet();
    return [...local, ..._remote.where((n) => !seen.contains(n.id))];
  }

  // ---------------------------------------------------------------- details

  void _details(OrgNode n) {
    showAppSheet<void>(
      context,
      title: n.name,
      subtitle: [if (n.designation != null) n.designation!, if (n.department != null) n.department!].join(' · '),
      builder: (ctx) => _DetailsSheet(
        node: n,
        managerName: _byId[_parentOf[n.id]]?.name,
        onShow: () {
          Navigator.of(ctx).pop();
          _reveal(n.id);
        },
      ),
    );
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Team structure'),
      tabs: SegmentTabs(
        labels: const ['Tree', 'List'],
        index: _view,
        onChanged: (i) {
          setState(() => _view = i);
          if (i == 0) WidgetsBinding.instance.addPostFrameCallback((_) => _reset(animate: false));
        },
      ),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : (_chart!.roots.isEmpty && _chart!.unassigned.isEmpty)
                  ? EmptyState(
                      icon: Icons.account_tree_outlined,
                      title: 'No reporting lines yet',
                      message: tr('Ask HR to set who reports to whom.'))
                  : Column(
                      children: [
                        if (_chart!.caption.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(tr('{0} · {1} people', [tr(_chart!.caption), _chart!.total]),
                                  key: const ValueKey('org-caption'), style: context.tt.bodySmall),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          child: AppTextField(
                            key: const ValueKey('org-search'),
                            controller: _search,
                            label: 'Search',
                            hint: 'Search by name or code',
                            icon: Icons.search_rounded,
                            onChanged: _onSearch,
                          ),
                        ),
                        Expanded(
                          child: _query.isNotEmpty
                              ? _results(context)
                              : _view == 0
                                  ? _tree(context)
                                  : _list(context),
                        ),
                      ],
                    ),
    );
  }

  Widget _results(BuildContext context) {
    final rows = _matches();
    if (rows.isEmpty) {
      return EmptyState(
          icon: Icons.search_off_rounded,
          title: 'No matches',
          message: _query.length < 2 ? tr('Type at least 2 letters.') : null);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(tr('{0} matches', [rows.length]), style: context.tt.bodySmall),
        ),
        for (final n in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              key: ValueKey('org-result-${n.id}'),
              onTap: () => _reveal(n.id),
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  OrgAvatar(node: n, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(n.name, style: context.tt.titleSmall),
                        Text(
                          [
                            if (n.designation != null) n.designation!,
                            if (_byId[_parentOf[n.id]] != null)
                              tr('under {0}', [_byId[_parentOf[n.id]]!.name])
                            else if (n.department != null)
                              n.department!,
                          ].join(' · '),
                          style: context.tt.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: context.pal.textMuted),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------------- tree

  Widget _tree(BuildContext context) {
    final p = context.pal;
    final (size, lines, more) = _layout();
    final nodes = [
      for (final e in _pos.entries)
        if (_byId[e.key] != null) (e.value, _byId[e.key]!)
    ];
    return LayoutBuilder(builder: (context, box) {
      _viewport = box.biggest;
      return Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _DotsPainter(p.hairline))),
          InteractiveViewer(
            key: const ValueKey('org-tree'),
            transformationController: _tc,
            constrained: false,
            minScale: 0.2,
            maxScale: 2.0,
            boundaryMargin: const EdgeInsets.all(600),
            child: SizedBox(
              width: size.width,
              height: size.height,
              child: ValueListenableBuilder<bool>(
                valueListenable: _compact,
                builder: (context, compact, _) => Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _LinesPainter(lines, p.textMuted.withValues(alpha: 0.55))),
                    ),
                    for (final (o, n) in nodes)
                      Positioned(
                        left: o.dx,
                        top: o.dy,
                        width: cardW,
                        height: cardH + 12,
                        child: _TreeCard(
                          node: n,
                          me: n.id == _chart!.me,
                          open: _open.contains(n.id),
                          busy: _busy.contains(n.id),
                          compact: compact,
                          onTap: () => _details(n),
                          onToggle: () => _toggle(n),
                        ),
                      ),
                    for (final (o, parent) in more)
                      Positioned(
                        left: o.dx,
                        top: o.dy,
                        width: cardW,
                        height: cardH * 0.62,
                        child: _MoreCard(
                          count: parent.children.length - firstShown,
                          onTap: () => setState(() => _showAll.add(parent.id)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 14,
            child: Column(
              children: [
                _ToolButton(
                    key: const ValueKey('org-reset'),
                    icon: Icons.my_location_rounded,
                    tooltip: tr('Back to start'),
                    highlight: true,
                    onTap: _reset),
                _ToolButton(icon: Icons.add_rounded, tooltip: tr('Zoom in'), onTap: () => _zoom(1.25)),
                _ToolButton(icon: Icons.remove_rounded, tooltip: tr('Zoom out'), onTap: () => _zoom(0.8)),
                _ToolButton(icon: Icons.fit_screen_rounded, tooltip: tr('Fit to screen'), onTap: () => _fit(size)),
              ],
            ),
          ),
          if (_chart!.unassigned.isNotEmpty || _chart!.loops.isNotEmpty)
            Positioned(
              left: 12,
              bottom: 14,
              child: ActionChip(
                avatar: Icon(Icons.info_outline_rounded, size: 16, color: p.warning),
                label: Text(tr('No manager set: {0}', [_chart!.unassigned.length])),
                onPressed: () => setState(() => _view = 1),
              ),
            ),
        ],
      );
    });
  }

  // ------------------------------------------------------------------- list

  /// Visible rows of the list: (node, depth).
  List<(OrgNode, int)> _rows() {
    final out = <(OrgNode, int)>[];
    void walk(OrgNode n, int d) {
      out.add((n, d));
      if (_open.contains(n.id)) {
        for (final c in n.children) {
          walk(c, d + 1);
        }
      }
    }

    for (final r in _chart!.roots) {
      walk(r, 0);
    }
    return out;
  }

  Widget _list(BuildContext context) {
    final rows = _rows();
    final c = _chart!;
    final extra = <Widget>[
      if (c.unassigned.isNotEmpty) ...[
        SectionHeader(title: tr('No manager set')),
        for (final n in c.unassigned) _ListRow(node: n, depth: 0, onTap: () => _details(n)),
      ],
      if (c.loops.isNotEmpty) ...[
        SectionHeader(title: tr('Reporting loops')),
        for (final loop in c.loops)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              borderColor: context.pal.danger.withValues(alpha: 0.5),
              padding: const EdgeInsets.all(12),
              child: Text(
                '${loop.map((n) => n.name).join(' → ')} → ${loop.isEmpty ? '' : loop.first.name}',
                style: context.tt.bodySmall!.copyWith(color: context.pal.danger),
              ),
            ),
          ),
      ],
    ];
    return ListView.builder(
      key: const ValueKey('org-list'),
      controller: _listScroll,
      padding: const EdgeInsets.fromLTRB(12, 0, 16, 28),
      itemCount: rows.length + extra.length,
      itemBuilder: (context, i) {
        if (i >= rows.length) return extra[i - rows.length];
        final (n, d) = rows[i];
        return _ListRow(
          node: n,
          depth: d,
          me: n.id == c.me,
          open: _open.contains(n.id),
          busy: _busy.contains(n.id),
          onTap: () => _details(n),
          onToggle: n.hasTeam && !(n.fromChain && n.children.isEmpty) ? () => _toggle(n) : null,
        );
      },
    );
  }
}

// =============================================================================
// Pieces
// =============================================================================

class _TreeCard extends StatelessWidget {
  const _TreeCard({
    required this.node,
    required this.me,
    required this.open,
    required this.busy,
    required this.compact,
    required this.onTap,
    required this.onToggle,
  });
  final OrgNode node;
  final bool me, open, busy, compact;
  final VoidCallback onTap, onToggle;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final canOpen = node.hasTeam && !(node.fromChain && node.children.isEmpty);
    if (compact) {
      return Align(
        alignment: Alignment.topCenter,
        child: GestureDetector(
          onTap: canOpen ? onToggle : onTap,
          child: Padding(
            padding: const EdgeInsets.only(top: 30),
            child: OrgAvatar(node: node, size: 64),
          ),
        ),
      );
    }
    final card = Container(
      key: ValueKey('org-node-${node.id}'),
      height: _TeamStructurePageState.cardH,
      padding: const EdgeInsets.fromLTRB(8, 11, 8, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: me ? p.primary : p.hairline, width: me ? 2 : 1),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: Column(
        children: [
          OrgAvatar(node: node, size: 42),
          const SizedBox(height: 7),
          Text(me ? '${node.name} (${tr('you')})' : node.name,
              style: context.tt.labelLarge!.copyWith(fontWeight: FontWeight.w800),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center),
          Text(node.designation ?? '',
              style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
        ],
      ),
    );
    // The tree zooms, so its cards keep one text size.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.0,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: card),
          ),
          if (node.pendingRequests > 0)
            Positioned(
              right: 6,
              top: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: p.warning, borderRadius: BorderRadius.circular(8)),
                child: Text('${node.pendingRequests}',
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
              ),
            ),
          if (canOpen)
            Positioned(
              top: _TeamStructurePageState.cardH - 11,
              child: GestureDetector(
                key: ValueKey('org-toggle-${node.id}'),
                onTap: busy ? null : onToggle,
                child: Container(
                  height: 22,
                  constraints: const BoxConstraints(minWidth: 40),
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.primary,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: p.surface, width: 2),
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 11, height: 11, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(open ? '−' : '${node.fromChain ? '' : node.directCount} +'.trim(),
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MoreCard extends StatelessWidget {
  const _MoreCard({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return GestureDetector(
      key: const ValueKey('org-more'),
      onTap: onTap,
      child: CustomPaint(
        painter: _DashedBox(p.primary.withValues(alpha: 0.5)),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.primary.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('+{0} more', [count]),
                  style: context.tt.titleSmall!.copyWith(color: p.primary, fontWeight: FontWeight.w800)),
              Text(tr('Tap to show all'), style: context.tt.bodySmall!.copyWith(color: p.primary)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ListRow extends StatelessWidget {
  const _ListRow({
    required this.node,
    required this.depth,
    required this.onTap,
    this.me = false,
    this.open = false,
    this.busy = false,
    this.onToggle,
  });
  final OrgNode node;
  final int depth;
  final bool me, open, busy;
  final VoidCallback onTap;
  final VoidCallback? onToggle;

  static const double step = 20;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final count = node.teamCount > 0 ? node.teamCount : node.directCount;
    return SizedBox(
      key: ValueKey('org-row-${node.id}'),
      height: 62,
      child: Stack(
        children: [
          for (var k = 0; k < depth; k++)
            Positioned(
              left: k * step + 11,
              top: 0,
              bottom: 0,
              child: Container(width: 1.5, color: p.hairline),
            ),
          Positioned.fill(
            left: depth * step,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: onToggle == null
                        ? null
                        : InkWell(
                            onTap: busy ? null : onToggle,
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              width: 22,
                              height: 22,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: p.primary.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: busy
                                  ? SizedBox(
                                      width: 11,
                                      height: 11,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: p.primary))
                                  : Icon(open ? Icons.remove_rounded : Icons.add_rounded, size: 16, color: p.primary),
                            ),
                          ),
                  ),
                  const SizedBox(width: 8),
                  OrgAvatar(node: node, size: 38),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(me ? '${node.name} (${tr('you')})' : node.name,
                            style: context.tt.titleSmall!.copyWith(color: me ? p.primary : null),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        Text(
                          [
                            if (node.designation != null) node.designation!,
                            if (count > 0 && !node.fromChain) tr('{0} people', [count]),
                          ].join(' · '),
                          style: context.tt.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (node.pendingRequests > 0)
                    StatusChip(
                        status: 'PENDING', label: '${node.pendingRequests}', kind: StatusKind.warning, dense: true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton(
      {super.key, required this.icon, required this.tooltip, required this.onTap, this.highlight = false});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: p.surface,
          elevation: 2,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(icon, size: 20, color: highlight ? p.primary : p.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet for a tapped person: what the backend lets me see.
class _DetailsSheet extends StatelessWidget {
  const _DetailsSheet({required this.node, required this.onShow, this.managerName});
  final OrgNode node;
  final String? managerName;
  final VoidCallback onShow;

  @override
  Widget build(BuildContext context) {
    final head = _Head(node: node);
    final show = Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SoftButton(label: tr('Show in tree'), icon: Icons.account_tree_outlined, onPressed: onShow),
    );
    if (node.fromChain) {
      // A manager above a reporting manager: only what the tree already has.
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          head,
          if (managerName != null) InfoRow(label: 'Reports to', value: managerName!, icon: Icons.north_rounded),
          show,
        ],
      );
    }
    return ApiLoader<OrgCard>(
      refreshable: false,
      loader: () => OrgService.instance.card(node.id),
      skeleton: const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
      builder: (context, c, _) {
        final n = c.node;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Head(node: n),
            const SizedBox(height: 6),
            if (c.managerName != null) InfoRow(label: 'Reports to', value: c.managerName!, icon: Icons.north_rounded),
            if (n.hasTeam)
              InfoRow(
                  label: 'Team',
                  value: tr('{0} direct · {1} total', [n.directCount, n.teamCount]),
                  icon: Icons.groups_outlined),
            if (n.branch != null) InfoRow(label: 'Branch', value: n.branch!, icon: Icons.location_city_outlined),
            if (c.joiningDate != null)
              InfoRow(label: 'Joined', value: Fmt.date(c.joiningDate), icon: Icons.event_outlined),
            if (c.employmentType != null)
              InfoRow(label: 'Employment type', value: Fmt.humanize(c.employmentType!), icon: Icons.badge_outlined),
            if (c.workEmail != null)
              _Contact(label: 'Work email', value: c.workEmail!, icon: Icons.mail_outline_rounded, scheme: 'mailto'),
            if (c.mobile != null) _Contact(label: 'Mobile', value: c.mobile!, icon: Icons.call_outlined, scheme: 'tel'),
            if (c.personalEmail != null && !c.isMe)
              _Contact(
                  label: 'Personal email',
                  value: c.personalEmail!,
                  icon: Icons.alternate_email_rounded,
                  scheme: 'mailto'),
            if (c.pendingTotal > 0)
              InfoRow(label: 'Waiting requests', value: '${c.pendingTotal}', icon: Icons.hourglass_top_rounded),
            show,
          ],
        );
      },
    );
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.node});
  final OrgNode node;

  @override
  Widget build(BuildContext context) {
    final (color, label) = orgStatus(context, node.today);
    return Row(
      children: [
        OrgAvatar(node: node, size: 58),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(node.name, style: context.tt.titleMedium),
              if (node.code.isNotEmpty) Text(node.code, style: context.tt.bodySmall),
              if (label.isNotEmpty)
                Text('${tr('Today')}: $label',
                    style: context.tt.bodySmall!.copyWith(color: color, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Contact extends StatelessWidget {
  const _Contact({required this.label, required this.value, required this.icon, required this.scheme});
  final String label, value, scheme;
  final IconData icon;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => launchUrl(Uri(scheme: scheme, path: value)),
        child: InfoRow(label: label, value: value, icon: icon),
      );
}

// =============================================================================
// Painters
// =============================================================================

/// Curved lines from the middle-bottom of a manager's card to the
/// middle-top of each person's card.
class _LinesPainter extends CustomPainter {
  _LinesPainter(this.lines, this.color);
  final List<(Offset, Offset)> lines;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    for (final (a, b) in lines) {
      final mid = (a.dy + b.dy) / 2;
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(a.dx, mid, b.dx, mid, b.dx, b.dy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_LinesPainter old) => old.lines != lines || old.color != color;
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (double x = 7; x < size.width; x += 16) {
      for (double y = 7; y < size.height; y += 16) {
        canvas.drawCircle(Offset(x, y), 0.9, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.color != color;
}

class _DashedBox extends CustomPainter {
  _DashedBox(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.3
      ..style = PaintingStyle.stroke;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)));
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBox old) => old.color != color;
}
