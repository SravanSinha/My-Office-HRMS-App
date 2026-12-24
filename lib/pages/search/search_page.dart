import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../services/team_service.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/common_widgets.dart';

/// Search over every screen of the app. Calm when empty (recent searches and
/// a few shortcuts); results are grouped by sidebar section as you type.
class MenuSearchPage extends StatefulWidget {
  const MenuSearchPage({super.key});

  @override
  State<MenuSearchPage> createState() => _MenuSearchPageState();
}

class _MenuSearchPageState extends State<MenuSearchPage> {
  static const _kRecent = 'search_recent';
  static const _shortcutIds = ['payslips', 'leave', 'helpdesk', 'id_card'];

  final _controller = TextEditingController();
  final _focus = FocusNode();
  String _query = '';
  List<String> _recent = const [];

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _recent = prefs.getStringList(_kRecent) ?? const []);
  }

  Future<void> _remember(String id) async {
    final next = [id, ..._recent.where((e) => e != id)].take(5).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kRecent, next);
  }

  Future<void> _clearRecent() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kRecent);
    setState(() => _recent = const []);
  }

  List<MenuEntry> get _entries {
    final manager = TeamService.instance.isManager;
    return [
      MenuEntry(id: 'home', section: 'Home', icon: Icons.home_rounded, title: tr('Home'), subtitle: tr('Dashboard'), tab: NavTab.home, keywords: 'dashboard overview'),
      MenuEntry(id: 'inbox', section: 'Home', icon: Icons.inbox_rounded, title: tr('Inbox'), subtitle: tr('Notifications'), tab: NavTab.inbox, keywords: 'notification alert bell'),
      for (final e in menuEntries())
        if (!e.managerOnly || manager) e,
    ];
  }

  bool _matches(MenuEntry e, String q) {
    final hay = '${e.title} ${tr(e.title)} ${e.subtitle} ${e.keywords} ${e.section}'.toLowerCase();
    return q.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).every(hay.contains);
  }

  void _open(MenuEntry e) {
    _remember(e.id);
    FocusScope.of(context).unfocus();
    e.open(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final all = _entries;
    final q = _query.trim().toLowerCase();
    final top = MediaQuery.paddingOf(context).top;

    Widget body;
    if (q.isEmpty) {
      final recent = [for (final id in _recent) ...all.where((e) => e.id == id)];
      final shortcuts = [for (final id in _shortcutIds) ...all.where((e) => e.id == id)];
      body = ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (recent.isNotEmpty) ...[
            Row(
              children: [
                Text(tr('Recent'), style: context.tt.titleSmall),
                const Spacer(),
                TextButton(onPressed: _clearRecent, child: Text(tr('Clear'))),
              ],
            ),
            for (final e in recent)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.history_rounded, color: p.textMuted, size: 20),
                title: Text(tr(e.title), style: context.tt.bodyMedium),
                trailing: Icon(Icons.north_west_rounded, size: 16, color: p.textMuted),
                onTap: () => _open(e),
              ),
            const SizedBox(height: 12),
          ],
          Text(tr('Shortcuts'), style: context.tt.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in shortcuts)
                ActionChip(
                  avatar: Icon(e.icon, size: 16, color: p.primary),
                  label: Text(tr(e.title)),
                  labelStyle: context.tt.labelLarge!.copyWith(color: p.textPrimary),
                  backgroundColor: p.surface,
                  side: BorderSide(color: p.hairline),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  onPressed: () => _open(e),
                ),
            ],
          ),
          const SizedBox(height: 60),
          Center(
            child: Column(
              children: [
                Icon(Icons.manage_search_rounded, size: 44, color: p.textMuted.withValues(alpha: 0.5)),
                const SizedBox(height: 8),
                Text(tr('Search payslips, leave, tickets and more'), style: context.tt.bodySmall, textAlign: TextAlign.center),
              ],
            ),
          ),
        ],
      );
    } else {
      final hits = all.where((e) => _matches(e, q)).toList();
      if (hits.isEmpty) {
        body = EmptyState(
          icon: Icons.search_off_rounded,
          title: '${tr('No match for')} "${_query.trim()}"',
          message: tr('Try another word, like payslip, leave or ticket.'),
        );
      } else {
        final groups = <String, List<MenuEntry>>{};
        for (final e in hits) {
          groups.putIfAbsent(e.section, () => []).add(e);
        }
        body = ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            for (final g in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 8),
                child: Text(tr(g.key).toUpperCase(), style: context.tt.labelSmall!.copyWith(letterSpacing: 1, fontWeight: FontWeight.w800, color: p.textMuted)),
              ),
              GlassCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < g.value.length; i++) ...[
                      if (i > 0) Divider(height: 1, indent: 60, color: p.hairline),
                      InkWell(
                        onTap: () => _open(g.value[i]),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              IconTile(icon: g.value[i].icon, color: p.primary, size: 34),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(tr(g.value[i].title), style: context.tt.bodyMedium!.copyWith(fontWeight: FontWeight.w700)),
                                    Text(g.value[i].subtitle, style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, color: p.textMuted),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      }
    }

    return Scaffold(
      backgroundColor: p.ground,
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(12, top + 10, 16, 8),
            child: Row(
              children: [
                HeaderIconButton(onBrand: false, icon: Icons.chevron_left_rounded, tooltip: tr('Back'), onTap: () => Navigator.of(context).maybePop()),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.hairline),
                    ),
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: (v) => setState(() => _query = v),
                      style: context.tt.bodyMedium,
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: tr('Search'),
                        prefixIcon: Icon(Icons.search_rounded, color: p.textMuted),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                icon: Icon(Icons.close_rounded, color: p.textMuted, size: 20),
                                onPressed: () {
                                  _controller.clear();
                                  setState(() => _query = '');
                                },
                              ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 180), child: KeyedSubtree(key: ValueKey(q.isEmpty), child: body))),
        ],
      ),
    );
  }
}
