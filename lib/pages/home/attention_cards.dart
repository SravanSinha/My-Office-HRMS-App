import 'package:flutter/material.dart';

import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../services/auth_service.dart';
import '../../services/growth_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/rating_widgets.dart';
import '../growth/performance_page.dart';
import '../growth/surveys_page.dart';
import '../growth/hiring_pages.dart';
import '../profile/profile_extras_pages.dart';
import '../settings/change_password_page.dart';

/// "You're using a temporary password": closable, never forces a change.
class TempPasswordBanner extends StatefulWidget {
  const TempPasswordBanner({super.key});

  static bool dismissed = false;

  static bool get shouldShow =>
      !dismissed && (AuthService.instance.user?.passwordIsTemporary ?? false);

  @override
  State<TempPasswordBanner> createState() => _TempPasswordBannerState();
}

class _TempPasswordBannerState extends State<TempPasswordBanner> {
  Future<void> _change() async {
    await pushPage<void>(context, const ChangePasswordPage());
    await AuthService.instance.fetchProfile();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (!TempPasswordBanner.shouldShow) return const SizedBox.shrink();
    return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: GlassCard(
          key: const ValueKey('temp-password'),
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          borderColor: p.warning.withValues(alpha: 0.5),
          // Solid: the card can sit over the header, which must not show through.
          gradient: LinearGradient(colors: [
            Color.alphaBlend(p.warning.withValues(alpha: 0.14), p.surface),
            Color.alphaBlend(p.warning.withValues(alpha: 0.04), p.surface),
          ]),
          child: Row(
            children: [
              TintIcon(icon: Icons.key_rounded, color: p.warning, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr("You're using a temporary password"),
                        style: context.tt.titleSmall),
                    Text(tr('Set your own to keep your account safe.'),
                        style: context.tt.bodySmall),
                    const SizedBox(height: 4),
                    GestureDetector(
                      onTap: _change,
                      child: Text('${tr('Change password')} →',
                          style: context.tt.labelMedium!.copyWith(
                              color: p.primary, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
              AppIconButton(
                icon: Icons.close_rounded,
                size: 32,
                tooltip: tr('Close'),
                onTap: () =>
                    setState(() => TempPasswordBanner.dismissed = true),
              ),
            ],
          ),
        ));
  }
}

/// "Needs your attention": documents to acknowledge, self review due, open
/// poll, scorecards due. Each card can be closed; done items disappear.
class NeedsAttention extends StatefulWidget {
  const NeedsAttention({super.key});

  static final Set<String> _closed = {};

  @override
  State<NeedsAttention> createState() => _NeedsAttentionState();
}

class _NeedsAttentionState extends State<NeedsAttention> {
  final GrowthState _g = GrowthState.instance;

  @override
  void initState() {
    super.initState();
    _g.addListener(_changed);
    DataRefresh.instance.addListener(_reload);
    _g.refresh();
  }

  @override
  void dispose() {
    _g.removeListener(_changed);
    DataRefresh.instance.removeListener(_reload);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _reload() => _g.refresh();

  Future<void> _go(Widget page) async {
    await pushPage<dynamic>(context, page);
    _g.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final closed = NeedsAttention._closed;
    final cards = <(String, IconData, Color, String, String, Widget)>[
      if (_g.documentsToAck > 0)
        (
          'docs',
          Icons.assignment_late_rounded,
          p.warning,
          _g.documentsToAck == 1
              ? tr('1 document to acknowledge')
              : '${_g.documentsToAck} ${tr('documents to acknowledge')}',
          _g.firstDocumentToAck?.title ?? tr('From HR'),
          const MyDocumentsPage(),
        ),
      if (_g.selfReviewDue != null)
        (
          'review',
          Icons.track_changes_rounded,
          p.primary,
          tr('Self review is open'),
          _g.selfReviewDue!.cycleName,
          ReviewDetailPage(reviewId: _g.selfReviewDue!.id),
        ),
      if (_g.firstOpenSurvey != null)
        (
          'survey-${_g.firstOpenSurvey!.id}',
          Icons.how_to_vote_rounded,
          p.violet,
          '${_g.firstOpenSurvey!.isPoll ? tr('New poll') : tr('New survey')}: ${_g.firstOpenSurvey!.title}',
          _g.openSurveys > 1
              ? '${_g.openSurveys} ${tr('open')}'
              : '${_g.firstOpenSurvey!.questionCount} ${_g.firstOpenSurvey!.questionCount == 1 ? tr('question') : tr('questions')}',
          _g.openSurveys > 1
              ? const SurveysPage()
              : SurveyDetailPage(surveyId: _g.firstOpenSurvey!.id),
        ),
      if (_g.interviewsDue > 0)
        (
          'interviews',
          Icons.record_voice_over_rounded,
          p.info,
          _g.interviewsDue == 1
              ? tr('1 scorecard to fill')
              : '${_g.interviewsDue} ${tr('scorecards to fill')}',
          tr('Candidates you interviewed'),
          const MyInterviewsPage(),
        ),
    ].where((c) => !closed.contains(c.$1)).toList();
    if (cards.isEmpty) return const SizedBox.shrink();
    return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          key: const ValueKey('needs-attention'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(tr('Needs your attention'),
                  style: context.tt.titleMedium),
            ),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: p.hairline),
                    Dismissible(
                      key: ValueKey('att-${cards[i].$1}'),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) =>
                          setState(() => closed.add(cards[i].$1)),
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 12),
                        child: Icon(Icons.close_rounded, color: p.textMuted),
                      ),
                      child: Pressable(
                        onTap: () => _go(cards[i].$6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              TintIcon(
                                  icon: cards[i].$2,
                                  color: cards[i].$3,
                                  size: 38),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(cards[i].$4,
                                        style: context.tt.titleSmall,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis),
                                    Text(cards[i].$5,
                                        style: context.tt.bodySmall,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded,
                                  color: p.textMuted, size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ));
  }
}
