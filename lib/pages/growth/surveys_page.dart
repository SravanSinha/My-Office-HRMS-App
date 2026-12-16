import 'package:flutter/material.dart';

import '../../core/navigation.dart';
import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/growth_model.dart';
import '../../services/growth_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/rating_widgets.dart';

/// Growth > Polls and surveys.
class SurveysPage extends StatefulWidget {
  const SurveysPage({super.key});

  @override
  State<SurveysPage> createState() => _SurveysPageState();
}

class _SurveysPageState extends State<SurveysPage> {
  int _tab = 0;
  int _epoch = 0;

  Future<void> _open(Survey s) async {
    final changed = await pushPage<bool>(context, SurveyDetailPage(surveyId: s.id));
    if (changed == true && mounted) setState(() => _epoch++);
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Polls and surveys',
      subtitle: 'Have your say',
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: SegmentTabs(labels: const ['Open', 'Closed'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
      ),
      child: ApiLoader<List<Survey>>(
        reloadKey: '$_tab-$_epoch',
        loader: () => EngagementService.instance.surveys(status: _tab == 0 ? 'ACTIVE' : 'CLOSED'),
        builder: (context, rows, refresh) {
          if (rows.isEmpty) {
            return EmptyState(
              icon: Icons.how_to_vote_outlined,
              title: _tab == 0 ? 'Nothing open right now' : 'No closed polls',
              message: _tab == 0 ? 'New polls and surveys from HR will show here.' : null,
            );
          }
          final sorted = [...rows]..sort((a, b) => (a.answered ? 1 : 0) - (b.answered ? 1 : 0));
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              for (var i = 0; i < sorted.length; i++)
                FadeSlideIn(
                  delay: Duration(milliseconds: 40 * (i > 5 ? 5 : i)),
                  child: Padding(padding: const EdgeInsets.only(bottom: 10), child: _SurveyTile(survey: sorted[i], onTap: () => _open(sorted[i]))),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SurveyTile extends StatelessWidget {
  const _SurveyTile({required this.survey, required this.onTap});
  final Survey survey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = survey;
    final c = s.isPoll ? p.violet : p.info;
    final meta = [
      '${s.questionCount} ${s.questionCount == 1 ? tr('question') : tr('questions')}',
      if (s.closesAt != null && s.status == 'ACTIVE') '${tr('closes')} ${Fmt.dayMonth(s.closesAt)}',
      if (s.isAnonymous) tr('anonymous'),
    ].join(' · ');
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          TintIcon(icon: s.isPoll ? Icons.how_to_vote_rounded : Icons.assignment_rounded, color: c),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.title, style: context.tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                Text(meta, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (s.answered)
            const StatusChip(status: 'DONE', label: 'Answered', kind: StatusKind.success, dense: true)
          else if (s.status == 'ACTIVE')
            StatusChip(status: 'NEW', label: s.isPoll ? 'Vote' : 'Answer', kind: StatusKind.accent, dense: true)
          else
            const StatusChip(status: 'CLOSED', label: 'Closed', kind: StatusKind.neutral, dense: true),
        ],
      ),
    );
  }
}

// =============================================================================
// Detail: answer, or see my answers and results
// =============================================================================

class SurveyDetailPage extends StatefulWidget {
  const SurveyDetailPage({super.key, required this.surveyId});
  final int surveyId;

  @override
  State<SurveyDetailPage> createState() => _SurveyDetailPageState();
}

class _SurveyDetailPageState extends State<SurveyDetailPage> {
  Survey? _survey;
  bool _changed = false;
  final Map<int, Set<int>> _choices = {};
  final Map<int, int> _ratings = {};
  final Map<int, TextEditingController> _texts = {};
  bool _busy = false;
  ApiResult<dynamic>? _result;
  String? _local;

  @override
  void dispose() {
    for (final c in _texts.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _text(int id) => _texts.putIfAbsent(id, TextEditingController.new);

  bool _answeredQ(SurveyQuestion q) => switch (q.type) {
        'RATING' => (_ratings[q.id] ?? 0) > 0,
        'TEXT' => _text(q.id).text.trim().isNotEmpty,
        _ => (_choices[q.id] ?? const {}).isNotEmpty,
      };

  Future<void> _submit(Survey s) async {
    final missing = s.questions.where((q) => q.required && !_answeredQ(q)).toList();
    if (missing.isNotEmpty) {
      setState(() => _local = '${tr('Please answer')}: ${missing.first.text_}');
      return;
    }
    final answers = <Map<String, dynamic>>[
      for (final q in s.questions)
        if (_answeredQ(q))
          switch (q.type) {
            'RATING' => {'question_id': q.id, 'rating': _ratings[q.id]},
            'TEXT' => {'question_id': q.id, 'text': _text(q.id).text.trim()},
            _ => {'question_id': q.id, 'choices': (_choices[q.id]!.toList()..sort())},
          },
    ];
    setState(() {
      _busy = true;
      _local = null;
      _result = null;
    });
    final r = await EngagementService.instance.submit(s.id, answers);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      showAppSnack(context, r.message);
      _changed = true;
      // Reload the detail: it now carries my answers and maybe results.
      final d = await EngagementService.instance.survey(s.id);
      if (mounted) setState(() => _survey = d.data ?? _survey);
      return;
    }
    setState(() => _result = r);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: PageScaffold(
        title: 'Poll',
        child: ApiLoader<Survey>(
          loader: () => EngagementService.instance.survey(widget.surveyId),
          builder: (context, loaded, refresh) {
            final s = _survey ?? loaded;
            return _body(context, s);
          },
        ),
      ),
    );
  }

  Widget _body(BuildContext context, Survey s) {
    final p = context.pal;
    final results = s.results;
    final mine = {for (final a in s.myAnswers) Json.intOf(a['question_id']) ?? 0: a};
    final canAnswer = s.canAnswer && mine.isEmpty;
    final qs = s.questions;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Text(
          [s.isPoll ? tr('Poll') : tr('Survey'), if (s.isAnonymous) tr('anonymous')].join(' · ').toUpperCase(),
          style: context.tt.labelSmall!.copyWith(color: p.primary, letterSpacing: 0.8, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(s.title, style: context.tt.titleLarge),
        if (s.description != null && s.description!.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.description!, style: context.tt.bodyMedium!.copyWith(color: p.textSecondary))),
        if (s.closesAt != null && s.status == 'ACTIVE')
          Padding(padding: const EdgeInsets.only(top: 4), child: Text('${tr('Closes')} ${Fmt.date(s.closesAt)}', style: context.tt.bodySmall)),
        if (s.submittedAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${tr('You answered on')} ${Fmt.date(s.submittedAt)} ✓', style: context.tt.bodySmall!.copyWith(color: p.success)),
          ),
        const SizedBox(height: 12),
        for (var i = 0; i < qs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${qs.length > 1 ? '${i + 1}. ' : ''}${qs[i].text_}${qs[i].required ? '' : ' (${tr('optional')})'}',
                    style: context.tt.titleSmall,
                  ),
                  const SizedBox(height: 10),
                  if (canAnswer)
                    _input(context, qs[i])
                  else if (results[qs[i].id] != null)
                    _ResultBars(question: qs[i], result: results[qs[i].id]!, mine: mine[qs[i].id])
                  else
                    _myAnswer(context, qs[i], mine[qs[i].id]),
                ],
              ),
            ),
          ),
        if (!canAnswer && results.isEmpty && mine.isNotEmpty)
          Text(tr('Results show when HR shares them.'), style: context.tt.bodySmall, textAlign: TextAlign.center),
        if (canAnswer) ...[
          if (_result != null) ...[
            ApiBanner.result(_result!),
            const SizedBox(height: 10),
          ] else if (_local != null) ...[
            ApiBanner(message: _local!),
            const SizedBox(height: 10),
          ],
          GradientButton(key: const ValueKey('submit-survey'), label: 'Submit', icon: Icons.send_rounded, loading: _busy, onPressed: () => _submit(s)),
          const SizedBox(height: 8),
          Text(tr('You can answer once.'), style: context.tt.bodySmall, textAlign: TextAlign.center),
        ],
      ],
    );
  }

  Widget _input(BuildContext context, SurveyQuestion q) {
    final p = context.pal;
    switch (q.type) {
      case 'RATING':
        return Center(child: FittedBox(child: StarRating(value: _ratings[q.id] ?? 0, size: 36, onChanged: (v) => setState(() => _ratings[q.id] = v))));
      case 'TEXT':
        return AppTextField(controller: _text(q.id), label: 'Your answer', maxLines: 4, minLines: 2, textCapitalization: TextCapitalization.sentences);
      default:
        final multi = q.type == 'MULTI';
        final picked = _choices[q.id] ?? <int>{};
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (multi) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(tr('Pick all that apply'), style: context.tt.bodySmall)),
            for (var i = 0; i < q.options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Pressable(
                  onTap: () => setState(() {
                    final set = _choices.putIfAbsent(q.id, () => <int>{});
                    if (multi) {
                      set.contains(i) ? set.remove(i) : set.add(i);
                    } else {
                      set
                        ..clear()
                        ..add(i);
                    }
                  }),
                  child: AnimatedContainer(
                    key: ValueKey('opt-${q.id}-$i'),
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    decoration: BoxDecoration(
                      color: picked.contains(i) ? p.primary.withValues(alpha: 0.10) : p.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: picked.contains(i) ? p.primary : p.glassBorder, width: picked.contains(i) ? 1.5 : 1),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          multi
                              ? (picked.contains(i) ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded)
                              : (picked.contains(i) ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded),
                          size: 20,
                          color: picked.contains(i) ? p.primary : p.textMuted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(tr(q.options[i]), style: context.tt.bodyMedium)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
    }
  }

  Widget _myAnswer(BuildContext context, SurveyQuestion q, Map<String, dynamic>? a) {
    if (a == null) return Text(tr('Not answered'), style: context.tt.bodySmall);
    switch (q.type) {
      case 'RATING':
        return StarRating(value: Json.intOf(a['rating']) ?? 0, size: 22);
      case 'TEXT':
        return Text(Json.str(a['text']) ?? '', style: context.tt.bodyMedium);
      default:
        final picked = Json.list(a['choices']).map((e) => Json.intOf(e) ?? -1);
        return Text(
          picked.where((i) => i >= 0 && i < q.options.length).map((i) => tr(q.options[i])).join(', '),
          style: context.tt.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
        );
    }
  }
}

class _ResultBars extends StatelessWidget {
  const _ResultBars({required this.question, required this.result, this.mine});
  final SurveyQuestion question;
  final Map<String, dynamic> result;
  final Map<String, dynamic>? mine;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final answered = Json.intOf(result['answered']) ?? 0;
    if (question.type == 'RATING') {
      final avg = Json.dblOf(result['average']);
      final dist = Json.list(result['distribution']).map(Json.map).toList();
      final maxN = dist.fold<int>(1, (m, e) => (Json.intOf(e['count']) ?? 0) > m ? Json.intOf(e['count'])! : m);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(avg == null ? '-' : avg.toStringAsFixed(1), style: context.tt.headlineSmall!.copyWith(color: p.warning)),
              const SizedBox(width: 8),
              StarRating(value: (avg ?? 0).round(), size: 18),
              const Spacer(),
              Text('$answered ${tr('answers')}', style: context.tt.bodySmall),
            ],
          ),
          const SizedBox(height: 6),
          for (final e in dist.reversed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  SizedBox(width: 22, child: Text('${Json.intOf(e['rating'])}★', style: context.tt.labelSmall)),
                  Expanded(child: AppProgress(value: (Json.intOf(e['count']) ?? 0) / maxN, color: p.warning, height: 6)),
                  SizedBox(width: 28, child: Text('${Json.intOf(e['count']) ?? 0}', style: context.tt.labelSmall, textAlign: TextAlign.right)),
                ],
              ),
            ),
        ],
      );
    }
    if (question.type == 'TEXT') {
      return Text('$answered ${tr('answers')}', style: context.tt.bodySmall);
    }
    final mineIdx = {for (final c in Json.list(mine?['choices'])) Json.intOf(c)};
    final opts = Json.list(result['options']).map(Json.map).toList()
      ..sort((a, b) => (Json.dblOf(b['percent']) ?? 0).compareTo(Json.dblOf(a['percent']) ?? 0));
    final top = opts.isEmpty ? null : Json.intOf(opts.first['index']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final o in opts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${tr(Json.str(o['option']) ?? '')}${mineIdx.contains(Json.intOf(o['index'])) ? '  · ${tr('you')}' : ''}',
                        style: context.tt.bodyMedium!.copyWith(fontWeight: Json.intOf(o['index']) == top ? FontWeight.w700 : null),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text('${(Json.dblOf(o['percent']) ?? 0).round()}%', style: context.tt.labelMedium),
                  ],
                ),
                const SizedBox(height: 4),
                AppProgress(
                  value: ((Json.dblOf(o['percent']) ?? 0) / 100).clamp(0.0, 1.0),
                  color: Json.intOf(o['index']) == top ? p.primary : p.primary.withValues(alpha: 0.45),
                  height: 8,
                ),
              ],
            ),
          ),
        Text('$answered ${tr('answers')}', style: context.tt.bodySmall),
      ],
    );
  }
}
