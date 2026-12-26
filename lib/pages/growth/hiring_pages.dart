import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/navigation.dart';
import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/growth_model.dart';
import '../../services/growth_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/rating_widgets.dart';

const _recommendations = <(String, String)>[
  ('STRONG_NO', 'Strong no'),
  ('NO', 'No'),
  ('MAYBE', 'Maybe'),
  ('YES', 'Yes'),
  ('STRONG_YES', 'Strong yes'),
];

String _recLabel(String? code) => _recommendations
    .firstWhere((e) => e.$1 == code,
        orElse: () => (code ?? '', Fmt.humanize(code ?? '')))
    .$2;

/// Growth > My interviews (for people who interview candidates).
class MyInterviewsPage extends StatefulWidget {
  const MyInterviewsPage({super.key});

  @override
  State<MyInterviewsPage> createState() => _MyInterviewsPageState();
}

class _MyInterviewsPageState extends State<MyInterviewsPage> {
  int _tab = 0;
  int _epoch = 0;

  Future<void> _open(MyInterview i) async {
    if (i.submittedAt != null) {
      _showDone(i);
      return;
    }
    final msg = await pushPage<String>(context, ScorecardPage(interview: i));
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      setState(() => _epoch++);
    }
  }

  void _showDone(MyInterview i) {
    showAppSheet<void>(
      context,
      title: i.applicantName,
      subtitle:
          '${i.round} · ${tr('scorecard sent')} ${Fmt.date(i.submittedAt)}',
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final s in i.scores)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                      child: Text(
                          Json.str(s['criterion']) ?? Json.str(s['name']) ?? '',
                          style: ctx.tt.bodyMedium)),
                  StarRating(value: Json.intOf(s['rating']) ?? 0, size: 16),
                ],
              ),
            ),
          if (i.recommendation != null)
            InfoRow(
                label: tr('Recommendation'),
                value: _recLabel(i.recommendation),
                icon: Icons.thumb_up_alt_outlined),
          if (i.feedback != null && i.feedback!.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(i.feedback!, style: ctx.tt.bodyMedium)),
        ],
      ),
    );
  }

  Future<void> _record(MyInterview i) async {
    final msg = await showAppSheet<String>(context,
        title: tr('Record result'),
        subtitle: '${i.applicantName} · ${i.round}',
        builder: (_) => _ResultSheet(interview: i));
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      setState(() => _epoch++);
    }
  }

  Future<void> _join(MyInterview i) async {
    final u = Uri.tryParse(i.meetingLink ?? '');
    if (u == null || !await launchUrl(u, mode: LaunchMode.externalApplication)) {
      if (mounted) showAppSnack(context, 'Could not open the meeting link.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Assigned interviews'),
      tabs: SegmentTabs(
          labels: const ['Upcoming', 'Past'],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i)),
      child: ApiLoader<List<MyInterview>>(
        reloadKey: _epoch,
        loader: () => HiringService.instance.interviews(pendingOnly: false),
        builder: (context, all, refresh) {
          final rows = all.where((i) => _tab == 0 ? !i.isPast : i.isPast).toList();
          if (rows.isEmpty) {
            return EmptyState(
              icon: Icons.record_voice_over_outlined,
              title: _tab == 0 ? 'No upcoming interviews' : 'No past interviews',
              message: tr('Interviews HR assigns to you will show here.'),
            );
          }
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              for (final i in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _InterviewCard(
                    interview: i,
                    onOpen: () => _open(i),
                    onJoin: i.meetingLink != null && !i.isPast ? () => _join(i) : null,
                    onRecord: i.canMarkResult ? () => _record(i) : null,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

const _results = <(String, String, IconData)>[
  ('PASSED', 'Pass', Icons.check_circle_outline_rounded),
  ('FAILED', 'Fail', Icons.cancel_outlined),
  ('ON_HOLD', 'On hold', Icons.pause_circle_outline_rounded),
  ('NO_SHOW', 'No-show', Icons.person_off_outlined),
];

class _InterviewCard extends StatelessWidget {
  const _InterviewCard({required this.interview, required this.onOpen, this.onJoin, this.onRecord});
  final MyInterview interview;
  final VoidCallback onOpen;
  final VoidCallback? onJoin, onRecord;

  @override
  Widget build(BuildContext context) {
    final i = interview;
    final p = context.pal;
    final result = i.result;
    final chip = i.isNow
        ? StatusChip(status: 'NOW', label: tr('Now'), kind: StatusKind.success, dense: true)
        : result != 'SCHEDULED'
            ? StatusChip(
                status: result,
                label: tr(_results.firstWhere((r) => r.$1 == result, orElse: () => (result, Fmt.humanize(result), Icons.circle)).$2),
                kind: result == 'PASSED'
                    ? StatusKind.success
                    : result == 'FAILED'
                        ? StatusKind.danger
                        : StatusKind.warning,
                dense: true)
            : i.submittedAt != null
                ? StatusChip(status: 'DONE', label: tr('Scored'), kind: StatusKind.success, dense: true)
                : null;
    return GlassCard(
      key: ValueKey('interview-${i.id}'),
      onTap: onOpen,
      padding: const EdgeInsets.all(14),
      borderColor: i.isNow ? p.success.withValues(alpha: 0.5) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppAvatar(name: i.applicantName, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${i.applicantName} · ${i.round}',
                        style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (i.position != null)
                      Text(tr('Candidate for {0}', [i.position!]),
                          style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (i.scheduledAt != null)
                      Text(
                        [
                          Fmt.dateTime(i.scheduledAt!.toLocal()),
                          if (i.durationMinutes != null) tr('{0} min', [i.durationMinutes!]),
                          if (i.mode != null) Fmt.humanize(i.mode!),
                        ].join(' · '),
                        style: context.tt.bodySmall!.copyWith(color: p.primary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (i.location != null)
                      Text('📍 ${i.location}',
                          style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              if (chip != null) ...[const SizedBox(width: 8), chip],
            ],
          ),
          if (i.instructions != null) ...[
            const SizedBox(height: 8),
            Text(i.instructions!, style: context.tt.bodySmall, maxLines: 3, overflow: TextOverflow.ellipsis),
          ],
          if (onJoin != null || onRecord != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (onJoin != null)
                  Expanded(
                    child: SoftButton(
                        key: ValueKey('interview-join-${i.id}'),
                        label: tr('Join'),
                        icon: Icons.videocam_outlined,
                        height: 40,
                        onPressed: onJoin),
                  ),
                if (onJoin != null && onRecord != null) const SizedBox(width: 8),
                if (onRecord != null)
                  Expanded(
                    child: SoftButton(
                        key: ValueKey('interview-record-${i.id}'),
                        label: tr('Record result'),
                        icon: Icons.fact_check_outlined,
                        height: 40,
                        onPressed: onRecord),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultSheet extends StatefulWidget {
  const _ResultSheet({required this.interview});
  final MyInterview interview;

  @override
  State<_ResultSheet> createState() => _ResultSheetState();
}

class _ResultSheetState extends State<_ResultSheet> {
  String? _pick;
  final _feedback = TextEditingController();
  bool _busy = false;
  ApiResult<dynamic>? _error;

  @override
  void dispose() {
    _feedback.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_pick == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await HiringService.instance.recordResult(widget.interview.id, _pick!, feedback: _feedback.text);
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(tr('Result saved'));
      return;
    }
    setState(() {
      _busy = false;
      _error = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (code, label, icon) in _results)
              ChoiceChip(
                key: ValueKey('result-$code'),
                avatar: Icon(icon, size: 18, color: _pick == code ? p.onPrimary : p.textSecondary),
                label: Text(tr(label)),
                selected: _pick == code,
                selectedColor: p.primary,
                labelStyle: TextStyle(color: _pick == code ? p.onPrimary : null, fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() => _pick = code),
              ),
          ],
        ),
        const SizedBox(height: 14),
        AppTextField(
          key: const ValueKey('result-feedback'),
          controller: _feedback,
          label: 'Feedback (optional)',
          maxLines: 4,
          minLines: 2,
        ),
        if (_error != null) ...[const SizedBox(height: 12), ApiBanner.result(_error!)],
        const SizedBox(height: 16),
        GradientButton(
          key: const ValueKey('result-save'),
          label: tr('Save result'),
          loading: _busy,
          onPressed: _pick == null ? null : _save,
        ),
      ],
    );
  }
}

class ScorecardPage extends StatefulWidget {
  const ScorecardPage({super.key, required this.interview});
  final MyInterview interview;

  @override
  State<ScorecardPage> createState() => _ScorecardPageState();
}

class _ScorecardPageState extends State<ScorecardPage> {
  final Map<String, int> _stars = {};
  String? _rec;
  String? _result;
  final _feedback = TextEditingController();
  bool _busy = false;
  ApiResult<dynamic>? _res;
  String? _local;

  @override
  void dispose() {
    _feedback.dispose();
    super.dispose();
  }

  Future<void> _submit(List<Criterion> criteria) async {
    final missing = criteria.where((c) => (_stars[c.name] ?? 0) == 0).toList();
    if (missing.isNotEmpty) {
      setState(() => _local = '${tr('Rate')}: ${missing.first.name}');
      return;
    }
    if (_rec == null) {
      setState(() => _local = tr('Pick a recommendation.'));
      return;
    }
    setState(() {
      _busy = true;
      _local = null;
      _res = null;
    });
    final r = await HiringService.instance.scorecard(
      widget.interview.id,
      scores: [
        for (final c in criteria)
          {'criterion': c.name, 'rating': _stars[c.name]}
      ],
      recommendation: _rec!,
      result: _result,
      feedback: _feedback.text,
    );
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(r.message);
      return;
    }
    setState(() {
      _busy = false;
      _res = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.interview;
    return PageScaffold(
      title: tr('Scorecard'),
      child: ApiLoader<List<Criterion>>(
        loader: HiringService.instance.criteria,
        builder: (context, criteria, refresh) {
          final p = context.pal;
          final list = criteria.isEmpty
              ? const [
                  Criterion({'id': 0, 'name': 'Overall'})
                ]
              : criteria;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              GlassCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    AppAvatar(name: i.applicantName, size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(i.applicantName, style: context.tt.titleMedium),
                          Text(
                            [
                              if (i.position != null) i.position!,
                              i.round,
                              if (i.scheduledAt != null)
                                Fmt.dateTime(i.scheduledAt)
                            ].join(' · '),
                            style: context.tt.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SectionHeader(title: tr('Scores')),
              GlassCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(
                  children: [
                    for (final c in list)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.name, style: context.tt.titleSmall),
                                  if (c.description != null &&
                                      c.description!.isNotEmpty)
                                    Text(c.description!,
                                        style: context.tt.bodySmall,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            StarRating(
                                value: _stars[c.name] ?? 0,
                                size: 24,
                                onChanged: (v) =>
                                    setState(() => _stars[c.name] = v)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              SectionHeader(title: tr('Recommendation')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (code, label) in _recommendations)
                    ChoiceChip(
                      key: ValueKey('rec-$code'),
                      label: Text(tr(label)),
                      selected: _rec == code,
                      onSelected: (_) => setState(() => _rec = code),
                      selectedColor: (code.contains('NO')
                              ? p.danger
                              : code == 'MAYBE'
                                  ? p.warning
                                  : p.success)
                          .withValues(alpha: 0.18),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              PickerField<String>(
                label: tr('Result (optional)'),
                value: _result,
                onChanged: (v) => setState(() => _result = v),
                options: [
                  PickerOption(value: 'PASSED', label: tr('Passed')),
                  PickerOption(value: 'FAILED', label: tr('Not selected')),
                  PickerOption(value: 'ON_HOLD', label: tr('On hold')),
                  PickerOption(value: 'NO_SHOW', label: tr('No show')),
                ],
              ),
              const SizedBox(height: 12),
              AppTextField(
                  controller: _feedback,
                  label: tr('Feedback'),
                  maxLines: 4,
                  minLines: 2,
                  textCapitalization: TextCapitalization.sentences),
              if (_res != null) ...[
                const SizedBox(height: 12),
                ApiBanner.result(_res!),
              ] else if (_local != null) ...[
                const SizedBox(height: 12),
                ApiBanner(message: _local!),
              ],
              const SizedBox(height: 16),
              GradientButton(
                  key: const ValueKey('submit-scorecard'),
                  label: tr('Submit scorecard'),
                  icon: Icons.send_rounded,
                  loading: _busy,
                  onPressed: () => _submit(list)),
            ],
          );
        },
      ),
    );
  }
}

// =============================================================================
// Refer a friend
// =============================================================================

class ReferralsPage extends StatelessWidget {
  const ReferralsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Refer a friend'),
      child: ApiLoader<ReferralProgram>(
        loader: HiringService.instance.referrals,
        builder: (context, prog, refresh) {
          final p = context.pal;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              GlassCard(
                padding: const EdgeInsets.all(18),
                gradient: LinearGradient(
                  colors: [
                    p.success.withValues(alpha: 0.16),
                    p.primary.withValues(alpha: 0.08)
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                child: Row(
                  children: [
                    const TintIcon(
                        icon: Icons.handshake_rounded,
                        color: Colors.green,
                        size: 48,
                        emoji: '🤝'),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            !prog.enabled
                                ? tr('Referral rewards are off')
                                : prog.amount > 0
                                    ? '${tr('Earn')} ${Fmt.money(prog.amount)} ${tr('per hire')}'
                                    : tr('Refer people you trust'),
                            style: context.tt.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            !prog.enabled
                                ? tr(
                                    'Your company has not turned on referral rewards.')
                                : prog.afterDays > 0
                                    ? '${tr('Paid with salary')} ${prog.afterDays} ${tr('days after they join.')}'
                                    : tr(
                                        'Tell HR about them; they add the candidate with your name.'),
                            style: context.tt.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (prog.link != null &&
                  prog.link!.enabled &&
                  prog.link!.careersLink.isNotEmpty) ...[
                const SizedBox(height: 12),
                _ShareLinks(link: prog.link!),
              ],
              SectionHeader(title: tr('People you referred')),
              if (prog.referrals.isEmpty)
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                      prog.link != null && prog.link!.enabled
                          ? tr(
                              'No referrals yet. Share your link: people who apply through it show up here.')
                          : tr(
                              'No referrals yet. Share open roles with friends and ask HR to add you as the referrer.'),
                      style: context.tt.bodyMedium),
                )
              else
                for (final r in prog.referrals)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ReferralCard(referral: r)),
            ],
          );
        },
      ),
    );
  }
}

class _ReferralCard extends StatelessWidget {
  const _ReferralCard({required this.referral});
  final Referral referral;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final r = referral;
    final (String label, StatusKind kind) = r.hasReward
        ? switch (r.rewardStatus) {
            'PAID' => (tr('Reward paid'), StatusKind.success),
            'APPROVED' => (tr('Reward approved'), StatusKind.success),
            'CANCELLED' || 'REJECTED' => (r.rewardLabel, StatusKind.neutral),
            _ => (
                r.eligibleOn == null
                    ? r.rewardLabel
                    : '${tr('Due')} ${Fmt.dayMonth(r.eligibleOn)}',
                StatusKind.warning
              ),
          }
        : (Fmt.humanize(r.stage.isEmpty ? r.status : r.stage), StatusKind.info);
    final sub = [
      if (r.appliedOn != null) '${tr('Applied')} ${Fmt.dayMonth(r.appliedOn)}',
      if (r.hasReward && r.rewardAmount != null) Fmt.money(r.rewardAmount!),
      if (r.hasReward &&
          r.eligibleOn != null &&
          r.eligibleOn!.isAfter(DateTime.now()))
        '${r.eligibleOn!.difference(DateTime.now()).inDays} ${tr('days to go')}',
    ].join(' · ');
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          AppAvatar(name: r.name, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.name,
                    style: context.tt.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                if (sub.isNotEmpty)
                  Text(sub,
                      style: context.tt.bodySmall!
                          .copyWith(color: p.textSecondary),
                      maxLines: 2),
                const SizedBox(height: 6),
                StatusChip(
                    status: r.rewardStatus,
                    label: label,
                    kind: kind,
                    dense: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Batch 60: my careers link and a link per open job, to copy or share.
/// People who apply through them become my referrals.
class _ShareLinks extends StatelessWidget {
  const _ShareLinks({required this.link});
  final ReferralLink link;

  Future<void> _copy(BuildContext context, String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (context.mounted) showAppSnack(context, tr('Link copied'));
  }

  Future<void> _share(String url, String title) async {
    await Share.share('$title\n$url', subject: title);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      key: const ValueKey('referral-links'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('Your referral link'), style: context.tt.titleSmall),
              const SizedBox(height: 2),
              Text(
                  tr('Friends who apply through it are counted as your referrals.'),
                  style: context.tt.bodySmall),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: p.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.primary.withValues(alpha: 0.3)),
                ),
                child: Text(link.careersLink,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.labelMedium!.copyWith(color: p.primary)),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: SoftButton(
                      key: const ValueKey('copy-careers-link'),
                      label: tr('Copy'),
                      icon: Icons.copy_rounded,
                      height: 42,
                      onPressed: () => _copy(context, link.careersLink),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GradientButton(
                      key: const ValueKey('share-careers-link'),
                      label: tr('Share'),
                      icon: Icons.share_rounded,
                      height: 42,
                      onPressed: () =>
                          _share(link.careersLink, tr('Jobs at my company')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (link.jobs.isNotEmpty) ...[
          SectionHeader(title: tr('Open jobs')),
          GlassCard(
            padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
            child: Column(
              children: [
                for (final (i, j) in link.jobs.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  Row(
                    key: ValueKey('job-${j.openingId}'),
                    children: [
                      Expanded(
                          child: Text(j.title,
                              style: context.tt.titleSmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis)),
                      IconButton(
                        tooltip: tr('Copy'),
                        icon: Icon(Icons.copy_rounded,
                            size: 20, color: p.textMuted),
                        onPressed: () => _copy(context, j.link),
                      ),
                      IconButton(
                        tooltip: tr('Share'),
                        icon: Icon(Icons.share_rounded,
                            size: 20, color: p.primary),
                        onPressed: () => _share(j.link, j.title),
                      ),
                    ],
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
