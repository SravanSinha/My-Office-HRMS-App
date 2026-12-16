import 'package:flutter/material.dart';

import '../../core/navigation.dart';
import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/growth_model.dart';
import '../../services/auth_service.dart';
import '../../services/growth_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/rating_widgets.dart';

StatusKind _statusKind(String s) => switch (s) {
      'FINAL' => StatusKind.success,
      'PENDING_SELF' => StatusKind.warning,
      'PENDING_MANAGER' => StatusKind.info,
      _ => StatusKind.accent,
    };

/// What happens next, in plain words.
String _nextStep(PerfReview r, {bool own = true}) => switch (r.status) {
      'PENDING_SELF' => own ? tr('Your self review is open') : tr('Waiting for the self review'),
      'PENDING_MANAGER' => own ? tr('Your manager reviews next') : tr('Your review is due'),
      'PENDING_HR' => tr('HR finalises next'),
      'FINAL' => tr('Final rating is ready'),
      _ => r.statusLabel,
    };

/// Growth > Performance: my reviews, and a Team segment for managers.
class PerformancePage extends StatefulWidget {
  const PerformancePage({super.key, this.initialTeam = false});
  final bool initialTeam;

  @override
  State<PerformancePage> createState() => _PerformancePageState();
}

class _PerformancePageState extends State<PerformancePage> {
  late int _tab = widget.initialTeam ? 1 : 0;
  int _epoch = 0;

  bool get _isManager => AuthService.instance.user?.isReportingManager ?? false;

  Future<void> _open(PerfReview r, {required bool own}) async {
    final changed = await pushPage<bool>(context, ReviewDetailPage(reviewId: r.id, own: own));
    if (changed == true && mounted) setState(() => _epoch++);
  }

  @override
  Widget build(BuildContext context) {
    final team = _isManager;
    return PageScaffold(
      title: 'Performance',
      subtitle: 'Goals and reviews',
      bottom: team
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SegmentTabs(labels: const ['My review', 'Team'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
            )
          : null,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: KeyedSubtree(
          key: ValueKey('$_tab-$_epoch'),
          child: _tab == 1 && team ? _teamList() : _myList(),
        ),
      ),
    );
  }

  Widget _myList() => ApiLoader<List<PerfReview>>(
        loader: PerformanceService.instance.myReviews,
        builder: (context, rows, refresh) {
          if (rows.isEmpty) {
            return const EmptyState(
              icon: Icons.track_changes_rounded,
              title: 'No review cycle yet',
              message: 'When HR starts a review cycle, your goals and self review will show here.',
            );
          }
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              for (var i = 0; i < rows.length; i++)
                FadeSlideIn(
                  delay: Duration(milliseconds: 40 * (i > 5 ? 5 : i)),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _CycleCard(review: rows[i], own: true, onTap: () => _open(rows[i], own: true)),
                  ),
                ),
            ],
          );
        },
      );

  Widget _teamList() => ApiLoader<List<PerfReview>>(
        loader: PerformanceService.instance.teamReviews,
        builder: (context, rows, refresh) {
          if (rows.isEmpty) {
            return const EmptyState(icon: Icons.groups_rounded, title: 'Nothing to review', message: 'Reviews waiting for you will show here.');
          }
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              for (final r in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    onTap: () => _open(r, own: false),
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        AppAvatar(name: r.employee.name, imageUrl: r.employee.photoUrl, size: 42),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.employee.name, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                              Text(
                                [r.employee.code, r.cycleName].where((x) => x.isNotEmpty).join(' · '),
                                style: context.tt.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (r.selfRating != null)
                                Padding(padding: const EdgeInsets.only(top: 4), child: StarRating(value: r.selfRating!, size: 14)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusChip(status: r.status, label: tr('Review'), kind: StatusKind.info, dense: true),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      );
}

class _CycleCard extends StatelessWidget {
  const _CycleCard({required this.review, required this.own, required this.onTap});
  final PerfReview review;
  final bool own;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final r = review;
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      gradient: r.status == 'PENDING_SELF'
          ? LinearGradient(colors: [p.primary.withValues(alpha: 0.10), p.violet.withValues(alpha: 0.06)])
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TintIcon(icon: Icons.track_changes_rounded, color: p.primary, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.cycleName.isEmpty ? tr('Review') : '${r.cycleName} ${tr('cycle')}', style: context.tt.titleMedium),
                    Text(_nextStep(r, own: own), style: context.tt.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(status: r.status, label: r.statusLabel, kind: _statusKind(r.status), dense: true),
            ],
          ),
          if (r.isFinal && r.finalRating != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                StarRating(value: r.finalRating!, size: 22),
                const SizedBox(width: 8),
                Flexible(child: Text(tr(ratingWord(r.finalRating!)), style: context.tt.titleSmall!.copyWith(color: p.success))),
              ],
            ),
          ] else if (r.selfRating != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text('${tr('Your rating')}  ', style: context.tt.bodySmall),
                StarRating(value: r.selfRating!, size: 16),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// Review detail: goals + self / manager form
// =============================================================================

class ReviewDetailPage extends StatefulWidget {
  const ReviewDetailPage({super.key, required this.reviewId, this.own = true});
  final int reviewId;
  final bool own;

  @override
  State<ReviewDetailPage> createState() => _ReviewDetailPageState();
}

class _ReviewDetailPageState extends State<ReviewDetailPage> {
  int _epoch = 0;
  bool _changed = false;

  void _reload() => setState(() {
        _epoch++;
        _changed = true;
      });

  Future<void> _goal(PerfReview r, [PerfGoal? g]) async {
    final msg = await showAppSheet<String>(
      context,
      title: g == null ? 'Add goal' : 'Edit goal',
      subtitle: '${tr('Weights add up to')} ${r.weightTotal}% ${tr('now')}',
      builder: (_) => _GoalSheet(review: r, goal: g),
    );
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      _reload();
    }
  }

  Future<void> _delete(PerfGoal g) async {
    final ok = await showConfirmDialog(context, title: 'Delete goal?', message: '"${g.title}" will be removed.', confirmLabel: 'Delete', destructive: true);
    if (!ok || !mounted) return;
    final r = await PerformanceService.instance.deleteGoal(g.id);
    if (!mounted) return;
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) _reload();
  }

  Future<void> _review(PerfReview r, {required bool manager}) async {
    final msg = await pushPage<String>(context, ReviewFormPage(review: r, manager: manager));
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: PageScaffold(
        title: widget.own ? 'My review' : 'Team review',
        child: ApiLoader<PerfReview>(
          reloadKey: _epoch,
          loader: () => PerformanceService.instance.detail(widget.reviewId),
          builder: (context, r, refresh) {
            final p = context.pal;
            final goals = r.goals;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                if (!widget.own)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GlassCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          AppAvatar(name: r.employee.name, imageUrl: r.employee.photoUrl, size: 44),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.employee.name, style: context.tt.titleSmall),
                                Text([r.employee.code, if (r.employee.department != null) r.employee.department!].join(' · '), style: context.tt.bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                _CycleCard(review: r, own: widget.own, onTap: () {}),
                SectionHeader(
                  title: widget.own ? 'My goals' : 'Goals',
                  action: r.canEditGoals ? tr('+ Add goal') : null,
                  onAction: r.canEditGoals ? () => _goal(r) : null,
                ),
                if (goals.isEmpty)
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      r.canEditGoals ? tr('No goals yet. Add 2 to 5 goals with weights that add up to 100%.') : tr('No goals in this cycle.'),
                      style: context.tt.bodyMedium,
                    ),
                  )
                else
                  for (final g in goals)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _GoalCard(
                        goal: g,
                        editable: r.canEditGoals,
                        onEdit: () => _goal(r, g),
                        onDelete: () => _delete(g),
                      ),
                    ),
                if (goals.isNotEmpty && r.canEditGoals && r.weightTotal != 100)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '${tr('Weights add up to')} ${r.weightTotal}%. ${tr('Aim for 100%.')}',
                      style: context.tt.bodySmall!.copyWith(color: p.warning),
                    ),
                  ),
                if (r.selfSubmittedAt != null || r.managerSubmittedAt != null || r.isFinal) ...[
                  const SectionHeader(title: 'Ratings'),
                  GlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (r.selfRating != null) _RatingLine(label: 'Self', rating: r.selfRating!, comment: r.selfComments),
                        if (r.managerRating != null) _RatingLine(label: 'Manager', rating: r.managerRating!, comment: r.managerComments),
                        if (r.finalRating != null) _RatingLine(label: 'Final', rating: r.finalRating!, comment: r.hrComments, strong: true),
                        if (!widget.own && r.suggestedScore != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('${tr('Suggested score')}: ${r.suggestedScore} / 5', style: context.tt.bodySmall),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (r.canSelfReview && widget.own)
                  GradientButton(
                    key: const ValueKey('start-self-review'),
                    label: 'Start self review',
                    icon: Icons.rate_review_rounded,
                    onPressed: () => _review(r, manager: false),
                  ),
                if (r.canManagerReview && !widget.own)
                  GradientButton(
                    key: const ValueKey('start-manager-review'),
                    label: 'Write manager review',
                    icon: Icons.rate_review_rounded,
                    onPressed: () => _review(r, manager: true),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RatingLine extends StatelessWidget {
  const _RatingLine({required this.label, required this.rating, this.comment, this.strong = false});
  final String label;
  final int rating;
  final String? comment;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(width: 72, child: Text(tr(label), style: context.tt.labelMedium!.copyWith(color: p.textSecondary))),
              StarRating(value: rating, size: strong ? 20 : 16),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  tr(ratingWord(rating)),
                  style: (strong ? context.tt.titleSmall : context.tt.bodySmall)!.copyWith(color: strong ? p.success : null),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (comment != null && comment!.isNotEmpty)
            Padding(padding: const EdgeInsets.only(left: 72, top: 2), child: Text(comment!, style: context.tt.bodySmall)),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal, required this.editable, required this.onEdit, required this.onDelete});
  final PerfGoal goal;
  final bool editable;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final g = goal;
    final dropped = g.status == 'DROPPED';
    final done = g.status == 'ACHIEVED' || g.progress >= 100;
    final c = dropped
        ? p.textMuted
        : done
            ? p.success
            : p.primary;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  g.title,
                  style: context.tt.titleSmall!.copyWith(decoration: dropped ? TextDecoration.lineThrough : null),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (g.target != null && g.target!.isNotEmpty)
                  Text('${tr('Target')}: ${g.target}', style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    Text('${tr('Weight')} ${g.weight}%', style: context.tt.labelSmall!.copyWith(color: p.textSecondary)),
                    Text(
                      dropped
                          ? tr('Dropped')
                          : done
                              ? tr('Done')
                              : '${tr('Progress')} ${g.progress}%',
                      style: context.tt.labelSmall!.copyWith(color: c, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                AppProgress(value: (g.progress / 100).clamp(0.0, 1.0), color: c, height: 6),
                if (g.achievement != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('${tr('Manager says achieved')} ${g.achievement}%', style: context.tt.bodySmall),
                  ),
              ],
            ),
          ),
          if (editable)
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, color: p.textMuted, size: 20),
              onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(tr('Edit'))),
                PopupMenuItem(value: 'delete', child: Text(tr('Delete'), style: TextStyle(color: p.danger))),
              ],
            ),
        ],
      ),
    );
  }
}

class _GoalSheet extends StatefulWidget {
  const _GoalSheet({required this.review, this.goal});
  final PerfReview review;
  final PerfGoal? goal;

  @override
  State<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<_GoalSheet> {
  late final _title = TextEditingController(text: widget.goal?.title ?? '');
  late final _target = TextEditingController(text: widget.goal?.target ?? '');
  late int _weight = widget.goal?.weight ?? (100 - widget.review.weightTotal).clamp(0, 100);
  late int _progress = widget.goal?.progress ?? 0;
  bool _busy = false;
  ApiResult<dynamic>? _result;
  String? _local;

  @override
  void dispose() {
    _title.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().length < 3) {
      setState(() => _local = tr('Give the goal a short title.'));
      return;
    }
    setState(() {
      _busy = true;
      _local = null;
      _result = null;
    });
    final r = await PerformanceService.instance.saveGoal(
      reviewId: widget.review.id,
      goalId: widget.goal?.id,
      title: _title.text,
      target: _target.text,
      weight: _weight,
      progress: _progress,
    );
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(controller: _title, label: 'Goal', hint: 'Ship the onboarding redesign', textCapitalization: TextCapitalization.sentences),
        const SizedBox(height: 12),
        AppTextField(controller: _target, label: 'Target (optional)', hint: 'Live by 15 Dec'),
        const SizedBox(height: 12),
        PercentSlider(label: tr('Weight'), value: _weight, onChanged: (v) => setState(() => _weight = v)),
        PercentSlider(label: tr('Progress'), value: _progress, onChanged: (v) => setState(() => _progress = v), color: context.pal.success),
        if (_result != null) ...[
          const SizedBox(height: 8),
          ApiBanner.result(_result!),
        ] else if (_local != null) ...[
          const SizedBox(height: 8),
          ApiBanner(message: _local!),
        ],
        const SizedBox(height: 14),
        GradientButton(key: const ValueKey('save-goal'), label: 'Save goal', loading: _busy, onPressed: _save),
      ],
    );
  }
}

// =============================================================================
// Self / manager review form
// =============================================================================

class ReviewFormPage extends StatefulWidget {
  const ReviewFormPage({super.key, required this.review, required this.manager});
  final PerfReview review;
  final bool manager;

  @override
  State<ReviewFormPage> createState() => _ReviewFormPageState();
}

class _ReviewFormPageState extends State<ReviewFormPage> {
  int _rating = 0;
  final _comments = TextEditingController();
  late final Map<int, int> _goals = {
    for (final g in widget.review.goals.where((g) => g.status != 'DROPPED'))
      g.id: widget.manager ? (g.achievement ?? g.progress) : g.progress,
  };
  bool _busy = false;
  ApiResult<dynamic>? _result;
  String? _local;

  @override
  void dispose() {
    _comments.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_rating == 0) {
      setState(() => _local = tr('Pick a rating from 1 to 5 stars.'));
      return;
    }
    final ok = await showConfirmDialog(
      context,
      title: widget.manager ? 'Submit manager review?' : 'Submit self review?',
      message: widget.manager ? 'HR finalises next. You cannot change it after this.' : 'You can submit once. Your manager sees it next.',
      confirmLabel: 'Submit',
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _local = null;
      _result = null;
    });
    final svc = PerformanceService.instance;
    final r = widget.manager
        ? await svc.submitManager(widget.review.id, rating: _rating, comments: _comments.text, achievement: _goals)
        : await svc.submitSelf(widget.review.id, rating: _rating, comments: _comments.text, progress: _goals);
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
    final p = context.pal;
    final goals = widget.review.goals.where((g) => _goals.containsKey(g.id)).toList();
    return PageScaffold(
      title: widget.manager ? 'Manager review' : 'Self review',
      subtitle: widget.manager ? widget.review.employee.name : widget.review.cycleName,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          GlassCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Text(widget.manager ? tr('How did they do?') : tr('How did this cycle go?'), style: context.tt.titleMedium, textAlign: TextAlign.center),
                const SizedBox(height: 10),
                FittedBox(child: StarRating(value: _rating, size: 40, onChanged: (v) => setState(() => _rating = v))),
                const SizedBox(height: 6),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Text(
                    _rating == 0 ? tr('Tap a star') : '$_rating ${tr('of')} 5 · ${tr(ratingWord(_rating))}',
                    key: ValueKey(_rating),
                    style: context.tt.bodyMedium!.copyWith(color: _rating == 0 ? p.textMuted : p.warning, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          if (goals.isNotEmpty) ...[
            SectionHeader(title: widget.manager ? 'Goal achievement' : 'Goal progress'),
            GlassCard(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
              child: Column(
                children: [
                  for (final g in goals)
                    PercentSlider(
                      label: g.title,
                      value: _goals[g.id]!,
                      color: widget.manager ? p.violet : p.success,
                      onChanged: (v) => setState(() => _goals[g.id] = v),
                    ),
                ],
              ),
            ),
          ],
          const SectionHeader(title: 'Comments'),
          AppTextField(
            controller: _comments,
            label: widget.manager ? 'What went well, what to improve' : 'What you did, what slipped and why',
            maxLines: 5,
            minLines: 3,
            textCapitalization: TextCapitalization.sentences,
          ),
          if (_result != null) ...[
            const SizedBox(height: 12),
            ApiBanner.result(_result!),
          ] else if (_local != null) ...[
            const SizedBox(height: 12),
            ApiBanner(message: _local!),
          ],
          const SizedBox(height: 10),
          Text(
            widget.manager ? tr('HR finalises the rating after this.') : tr('You can submit once. Your manager sees it next.'),
            style: context.tt.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          GradientButton(
            key: const ValueKey('submit-review'),
            label: widget.manager ? 'Submit manager review' : 'Submit self review',
            icon: Icons.send_rounded,
            loading: _busy,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
