import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/growth_model.dart';
import '../../services/employee_service.dart';
import '../../services/growth_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/rating_widgets.dart';

/// Growth > Kudos: Feed, Mine and Top, plus "Give kudos".
class KudosPage extends StatefulWidget {
  const KudosPage({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<KudosPage> createState() => _KudosPageState();
}

class _KudosPageState extends State<KudosPage> {
  late int _tab = widget.initialTab;
  int _epoch = 0;

  Future<void> _give() async {
    final sent = await showAppSheet<Kudos>(
      context,
      title: 'Give kudos',
      subtitle: 'Thank a colleague',
      builder: (_) => const _GiveKudosSheet(),
    );
    if (sent != null && mounted) {
      showAppSnack(context, tr('Kudos sent.'));
      setState(() => _epoch++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Kudos',
      subtitle: 'Thank your colleagues',
      floatingActionButton: GradientFab(key: const ValueKey('give-kudos'), label: 'Give kudos', icon: Icons.emoji_events_rounded, onPressed: _give),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: SegmentTabs(labels: const ['Feed', 'Mine', 'Top'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: KeyedSubtree(
          key: ValueKey('$_tab-$_epoch'),
          child: switch (_tab) {
            1 => const _MineTab(),
            2 => const _TopTab(),
            _ => const _FeedTab(),
          },
        ),
      ),
    );
  }
}

class _FeedTab extends StatelessWidget {
  const _FeedTab();

  @override
  Widget build(BuildContext context) {
    return ApiLoader<List<Kudos>>(
      loader: EngagementService.instance.feed,
      builder: (context, rows, refresh) {
        if (rows.isEmpty) {
          return const EmptyState(icon: Icons.emoji_events_outlined, title: 'No kudos yet', message: 'Be the first to thank a colleague.');
        }
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          children: [
            for (var i = 0; i < rows.length; i++)
              FadeSlideIn(
                delay: Duration(milliseconds: 40 * (i > 5 ? 5 : i)),
                child: Padding(padding: const EdgeInsets.only(bottom: 10), child: KudosCard(kudos: rows[i])),
              ),
          ],
        );
      },
    );
  }
}

/// One kudos: giver → receiver, badge, message, like.
class KudosCard extends StatefulWidget {
  const KudosCard({super.key, required this.kudos});
  final Kudos kudos;

  @override
  State<KudosCard> createState() => _KudosCardState();
}

class _KudosCardState extends State<KudosCard> {
  late Kudos _k = widget.kudos;
  bool _busy = false;

  Future<void> _like() async {
    if (_busy) return;
    final before = _k;
    setState(() {
      _busy = true;
      _k = _k.toggled();
    });
    final r = await EngagementService.instance.like(before.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok && r.data != null) {
        _k = r.data!;
      } else {
        _k = before;
      }
    });
    if (!r.ok) showAppSnack(context, r.message, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final k = _k;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppAvatar(name: k.giver.name, imageUrl: k.giver.photoUrl, size: 34),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: k.giver.name.split(' ').first, style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: '  →  ', style: TextStyle(color: p.textMuted)),
                    TextSpan(text: k.receiver.name.split(' ').first, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                  style: context.tt.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Text(timeAgo(k.createdAt), style: context.tt.bodySmall),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: p.warning.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(20)),
            child: Text('${badgeEmoji(k.badge)}  ${k.badgeLabel}', style: context.tt.labelMedium!.copyWith(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 8),
          Text(k.message, style: context.tt.bodyMedium),
          const SizedBox(height: 4),
          Row(
            children: [
              if (!k.isPublic)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_outline_rounded, size: 14, color: p.textMuted),
                    const SizedBox(width: 4),
                    Text(tr('Private'), style: context.tt.bodySmall),
                  ],
                ),
              const Spacer(),
              InkWell(
                key: ValueKey('like-${k.id}'),
                borderRadius: BorderRadius.circular(20),
                onTap: _like,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedScale(
                        scale: k.likedByMe ? 1.15 : 1,
                        duration: const Duration(milliseconds: 160),
                        child: Icon(k.likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 19, color: k.likedByMe ? p.danger : p.textMuted),
                      ),
                      const SizedBox(width: 4),
                      Text('${k.likes}', style: context.tt.labelMedium!.copyWith(color: k.likedByMe ? p.danger : p.textSecondary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MineTab extends StatefulWidget {
  const _MineTab();

  @override
  State<_MineTab> createState() => _MineTabState();
}

class _MineTabState extends State<_MineTab> {
  int _which = 0;

  @override
  Widget build(BuildContext context) {
    return ApiLoader<MyKudos>(
      loader: EngagementService.instance.mine,
      builder: (context, m, refresh) {
        final p = context.pal;
        final list = _which == 0 ? m.received : m.given;
        Widget stat(String label, int n, int i, Color c) => Expanded(
              child: GlassCard(
                onTap: () => setState(() => _which = i),
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
                borderColor: _which == i ? c.withValues(alpha: 0.6) : null,
                child: Column(
                  children: [
                    Text('$n', style: context.tt.headlineSmall!.copyWith(color: c)),
                    Text(tr(label), style: context.tt.bodySmall),
                  ],
                ),
              ),
            );
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          children: [
            Row(children: [stat('Received', m.receivedCount, 0, p.warning), const SizedBox(width: 10), stat('Given', m.givenCount, 1, p.primary)]),
            if (m.badges.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final b in m.badges)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: p.glassBorder)),
                      child: Text('${badgeEmoji(b.code)} ${b.label} × ${b.count}', style: context.tt.labelMedium),
                    ),
                ],
              ),
            ],
            SectionHeader(title: _which == 0 ? 'Received' : 'Given'),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(tr('Nothing here yet.'), style: context.tt.bodyMedium, textAlign: TextAlign.center),
              )
            else
              for (final k in list) Padding(padding: const EdgeInsets.only(bottom: 10), child: KudosCard(kudos: k)),
          ],
        );
      },
    );
  }
}

class _TopTab extends StatelessWidget {
  const _TopTab();

  @override
  Widget build(BuildContext context) {
    return ApiLoader<Leaderboard>(
      loader: EngagementService.instance.leaderboard,
      builder: (context, lb, refresh) {
        final p = context.pal;
        if (lb.topReceived.isEmpty && lb.topGiven.isEmpty) {
          return const EmptyState(icon: Icons.leaderboard_outlined, title: 'No kudos this month', message: 'The leaderboard fills up as people thank each other.');
        }
        Widget board(String title, List<LeaderRow> rows, Color c) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(title: title),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    child: Column(
                      children: [
                        for (var i = 0; i < rows.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 26,
                                  child: Text(
                                    i < 3 ? ['🥇', '🥈', '🥉'][i] : '${i + 1}',
                                    style: context.tt.titleSmall,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                AppAvatar(name: rows[i].person.name, imageUrl: rows[i].person.photoUrl, size: 32),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(rows[i].person.name, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      if (rows[i].person.department != null)
                                        Text(rows[i].person.department!, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ],
                                  ),
                                ),
                                Text('${rows[i].count}', style: context.tt.titleMedium!.copyWith(color: c)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
          children: [
            Text('${tr('This month')} · ${lb.total} ${tr('kudos')}', style: context.tt.bodySmall),
            if (lb.topReceived.isNotEmpty) board('Most thanked', lb.topReceived, p.warning),
            if (lb.topGiven.isNotEmpty) board('Most thankful', lb.topGiven, p.primary),
          ],
        );
      },
    );
  }
}

// =============================================================================
// Give kudos
// =============================================================================

class _GiveKudosSheet extends StatefulWidget {
  const _GiveKudosSheet();

  @override
  State<_GiveKudosSheet> createState() => _GiveKudosSheetState();
}

class _GiveKudosSheetState extends State<_GiveKudosSheet> {
  KudosBadges? _badges;
  String? _loadError;
  PersonBrief? _to;
  String? _badge;
  final _message = TextEditingController();
  bool _public = true;
  bool _busy = false;
  ApiResult<dynamic>? _result;
  String? _local;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final svc = EngagementService.instance;
    final b = await svc.badges();
    if (!mounted) return;
    setState(() {
      if (!b.ok) _loadError = b.message;
      _badges = b.data;
    });
  }

  Future<void> _pickPerson() async {
    final picked = await showAppSheet<PersonBrief>(
      context,
      title: 'Who do you want to thank?',
      builder: (_) => const _PersonPicker(),
    );
    if (picked != null && mounted) setState(() => _to = picked);
  }

  Future<void> _send() async {
    String? err;
    if (_to == null) {
      err = 'Pick a colleague.';
    } else if (_badge == null) {
      err = 'Pick a badge.';
    } else if (_message.text.trim().length < 3) {
      err = 'Write a short message.';
    }
    if (err != null) {
      setState(() => _local = tr(err!));
      return;
    }
    setState(() {
      _busy = true;
      _local = null;
      _result = null;
    });
    final r = await EngagementService.instance.give(to: _to!.id, badge: _badge!, message: _message.text, isPublic: _public);
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(r.data);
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
    final b = _badges;
    if (_loadError != null) return ApiBanner(message: _loadError!);
    if (b == null) return const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()));
    if (!b.enabled) {
      return const EmptyState(icon: Icons.emoji_events_outlined, title: 'Kudos is turned off', message: 'Your company has not turned on kudos yet.');
    }
    final noneLeft = b.left != null && b.left! <= 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (b.left != null && b.monthlyLimit != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              '${b.left} ${tr('of')} ${b.monthlyLimit} ${tr('left this month')}',
              style: context.tt.bodySmall!.copyWith(color: noneLeft ? p.danger : p.textSecondary),
            ),
          ),
        Text(tr('To'), style: context.tt.labelMedium),
        const SizedBox(height: 6),
        Pressable(
          onTap: _pickPerson,
          child: Container(
            key: const ValueKey('kudos-to'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.glassBorder)),
            child: Row(
              children: [
                if (_to == null)
                  Icon(Icons.search_rounded, color: p.textMuted, size: 20)
                else
                  AppAvatar(name: _to!.name, imageUrl: _to!.photoUrl, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _to == null ? tr('Pick a colleague') : '${_to!.name}${_to!.code.isEmpty ? '' : ' (${_to!.code})'}',
                    style: context.tt.bodyMedium!.copyWith(color: _to == null ? p.textMuted : null),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(Icons.expand_more_rounded, color: p.textMuted),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(tr('Badge'), style: context.tt.labelMedium),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth < 300 ? 2 : 3;
            final w = (c.maxWidth - (cols - 1) * 8) / cols;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final badge in b.badges)
                  SizedBox(
                    width: w,
                    child: Pressable(
                      onTap: () => setState(() => _badge = badge.code),
                      child: AnimatedContainer(
                        key: ValueKey('badge-${badge.code}'),
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                        decoration: BoxDecoration(
                          color: _badge == badge.code ? p.primary.withValues(alpha: 0.12) : p.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _badge == badge.code ? p.primary : p.glassBorder, width: _badge == badge.code ? 1.5 : 1),
                        ),
                        child: Column(
                          children: [
                            Text(badgeEmoji(badge.code), style: const TextStyle(fontSize: 22)),
                            const SizedBox(height: 4),
                            Text(badge.label, style: context.tt.labelSmall, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        AppTextField(controller: _message, label: 'Message', hint: 'Thanks for the quick review!', maxLines: 3, minLines: 2, maxLength: 500, textCapitalization: TextCapitalization.sentences),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: _public,
          onChanged: (v) => setState(() => _public = v),
          title: Text(tr('Show in the public feed'), style: context.tt.bodyMedium),
          subtitle: Text(_public ? tr('Everyone can see and like it') : tr('Only the two of you see it'), style: context.tt.bodySmall),
        ),
        if (_result != null) ...[
          const SizedBox(height: 6),
          ApiBanner.result(_result!),
        ] else if (_local != null) ...[
          const SizedBox(height: 6),
          ApiBanner(message: _local!),
        ],
        const SizedBox(height: 12),
        GradientButton(key: const ValueKey('send-kudos'), label: 'Send kudos', icon: Icons.send_rounded, loading: _busy, onPressed: noneLeft ? null : _send),
      ],
    );
  }
}

class _PersonPicker extends StatefulWidget {
  const _PersonPicker();

  @override
  State<_PersonPicker> createState() => _PersonPickerState();
}

class _PersonPickerState extends State<_PersonPicker> {
  final _q = TextEditingController();
  Timer? _debounce;
  List<(int, String)> _depts = const [];
  int? _dept;
  List<PersonBrief>? _found;
  bool _loading = false;
  bool _more = false;
  int _page = 1;
  String? _error;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  /// Departments for the chips; open on my own department so there is a list before typing.
  Future<void> _start() async {
    final d = await EngagementService.instance.departments();
    if (!mounted) return;
    final me = EmployeeService.instance.profile;
    final mine = (me?.departmentRefName ?? me?.department)?.trim().toLowerCase();
    final match = mine == null ? null : d.where((x) => x.$2.toLowerCase() == mine).firstOrNull;
    setState(() {
      _depts = d;
      if (match != null && _q.text.trim().isEmpty && _dept == null) _dept = match.$1;
    });
    if (_dept != null) _fetch(1);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  bool get _active => _q.text.trim().length >= 2 || _dept != null;

  void _changed() {
    _debounce?.cancel();
    if (!_active) {
      setState(() {
        _found = null;
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() => _loading = true);
    _debounce = Timer(const Duration(milliseconds: 300), () => _fetch(1));
  }

  Future<void> _fetch(int page) async {
    final seq = ++_seq;
    setState(() => _loading = true);
    final q = _q.text.trim();
    final r = await EngagementService.instance.searchColleagues(search: q.length >= 2 ? q : '', departmentId: _dept, page: page);
    if (!mounted || seq != _seq) return;
    setState(() {
      _loading = false;
      if (!r.ok) {
        _error = r.message;
        return;
      }
      _error = null;
      _page = r.data!.page;
      _more = r.data!.hasMore;
      _found = page == 1 ? r.data!.people : [...?_found, ...r.data!.people];
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final q = _q.text.trim();
    final list = _active ? (_found ?? const <PersonBrief>[]) : const <PersonBrief>[];
    final deptName = _depts.where((d) => d.$1 == _dept).firstOrNull?.$2;
    Widget chip(String label, bool on, VoidCallback onTap, Key key) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Pressable(
            key: key,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: on ? p.primary : p.ground,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: on ? p.primary : p.hairline),
              ),
              child: Text(label, style: context.tt.labelMedium!.copyWith(color: on ? p.onPrimary : p.textSecondary, fontWeight: FontWeight.w700)),
            ),
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          key: const ValueKey('colleague-search'),
          controller: _q,
          label: tr('Name or employee code'),
          icon: Icons.search_rounded,
          onChanged: (_) => _changed(),
          suffix: _loading
              ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
              : null,
        ),
        if (_depts.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                chip(tr('All'), _dept == null, () {
                  setState(() => _dept = null);
                  _changed();
                }, const ValueKey('dept-all')),
                for (final d in _depts)
                  chip(d.$2, _dept == d.$1, () {
                    setState(() => _dept = d.$1);
                    _changed();
                  }, ValueKey('dept-${d.$1}')),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (!_active)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(tr('Type 2 letters to search the whole company, or tap a department.'), style: context.tt.bodySmall, textAlign: TextAlign.center),
          )
        else if (q.length < 2 && deptName != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
            child: Text(
              deptName.toUpperCase(),
              style: context.tt.labelSmall!.copyWith(color: p.textMuted, fontWeight: FontWeight.w800, letterSpacing: 0.8),
            ),
          ),
        if (_error != null)
          ApiBanner(message: _error!)
        else if (_active && _found != null && list.isEmpty && !_loading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text(
              q.length >= 2 ? '${tr('No one matches')} "$q".' : tr('No one in this department yet.'),
              style: context.tt.bodySmall,
              textAlign: TextAlign.center,
            ),
          )
        else
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final x in list)
                  InkWell(
                    key: ValueKey('person-${x.id}'),
                    onTap: () => Navigator.of(context).pop(x),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
                      child: Row(
                        children: [
                          AppAvatar(name: x.name, imageUrl: x.photoUrl, size: 36),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(x.name, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                                Text(
                                  [x.code, x.designation, x.department].whereType<String>().where((e) => e.isNotEmpty).join(' · '),
                                  style: context.tt.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_active && _more)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: SoftButton(
                      key: const ValueKey('colleagues-more'),
                      label: tr('Show more'),
                      icon: Icons.expand_more_rounded,
                      onPressed: _loading ? null : () => _fetch(_page + 1),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
