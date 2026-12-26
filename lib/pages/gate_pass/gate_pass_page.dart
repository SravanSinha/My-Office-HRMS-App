import 'package:flutter/material.dart';

import '../../widgets/approval_stepper.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/approver_line.dart';
import '../../widgets/filter_sheet.dart';
import '../../widgets/form_widgets.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/gatepass_model.dart';
import '../../services/gatepass_service.dart';

/// Status chip colour for a gate pass.
StatusKind gatePassKind(GatePass g) {
  switch (g.status) {
    case 'PENDING':
      return StatusKind.warning;
    case 'APPROVED':
      return StatusKind.info;
    case 'OUT':
      return g.overdue ? StatusKind.danger : StatusKind.accent;
    case 'CLOSED':
      return StatusKind.success;
    case 'REJECTED':
      return StatusKind.danger;
    default:
      return StatusKind.neutral; // CANCELLED, EXPIRED
  }
}

// =============================================================================
// My gate passes
// =============================================================================

class GatePassPage extends StatefulWidget {
  const GatePassPage({super.key});

  @override
  State<GatePassPage> createState() => _GatePassPageState();
}

class _GatePassPageState extends State<GatePassPage> {
  FilterValue _dates = const FilterValue();

  Future<void> _openFilters() async {
    final v = await showFilterSheet(context, groups: const [], initial: _dates);
    if (v != null && mounted) setState(() => _dates = v);
  }
  int _epoch = 0;
  int? _busyId;
  String _filter = 'ALL';
  GatePassRules? _rules;

  static final _filters = [
    PickerOption(value: 'ALL', label: tr('All')),
    PickerOption(value: 'ACTIVE', label: tr('Active')),
    PickerOption(value: 'DONE', label: tr('Past')),
  ];

  bool _matches(GatePass g) {
    switch (_filter) {
      case 'ACTIVE':
        return g.status == 'PENDING' || g.status == 'APPROVED' || g.status == 'OUT';
      case 'DONE':
        return !(g.status == 'PENDING' || g.status == 'APPROVED' || g.status == 'OUT');
      default:
        return true;
    }
  }

  Future<void> _new() async {
    final msg = await pushPage<String>(context, NewGatePassPage(rules: _rules ?? const GatePassRules({})));
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      setState(() => _epoch++);
    }
  }

  Future<void> _cancel(GatePass g) async {
    final note = await askNote(
      context,
      title: tr('Cancel this gate pass?'),
      subtitle: tr('{0} on {1}', [g.number, Fmt.date(g.passDate)]),
      label: tr('Reason (optional)'),
      confirm: 'Cancel pass',
      destructive: true,
    );
    if (note == null || !mounted) return;
    await _run(g, () => GatePassService.instance.cancel(g.id, reason: note));
  }

  Future<void> _mark(GatePass g, bool leaving, GatePassRules rules) async {
    double? lat, lng;
    if (rules.requireLocation) {
      final r = await readPosition();
      if (!mounted) return;
      if (r.position == null) {
        showAppSnack(context, r.error ?? 'Could not get your location.', error: true);
        return;
      }
      lat = r.position!.latitude;
      lng = r.position!.longitude;
    }
    await _run(
      g,
      () => leaving
          ? GatePassService.instance.markOut(g.id, latitude: lat, longitude: lng)
          : GatePassService.instance.markIn(g.id, latitude: lat, longitude: lng),
    );
  }

  Future<void> _run(GatePass g, Future<ApiResult<GatePass>> Function() call) async {
    setState(() => _busyId = g.id);
    final r = await call();
    if (!mounted) return;
    setState(() => _busyId = null);
    showAppSnack(context, r.message, error: !r.ok);
    if (r.ok) setState(() => _epoch++);
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('Gate pass'),
      actions: [FilterAction(count: _dates.count, onTap: _openFilters)],
      floatingActionButton: GradientFab(label: tr('New pass'), icon: Icons.exit_to_app_rounded, onPressed: _new),
      child: ApiLoader<GatePassList>(
        reloadKey: _epoch,
        loader: () => GatePassService.instance.mine(),
        builder: (context, data, refresh) {
          final rules = data.rules;
          _rules = rules;
          final shown = data.passes.where(_matches).where((g) => _dates.matchesDate(g.passDate ?? g.createdAt)).toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            children: [
              if (rules.maxPassesPerMonth > 0) ...[
                GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(Icons.event_available_rounded, color: context.pal.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr('{0} of {1} personal passes used this month', [rules.personalPassesThisMonth, rules.maxPassesPerMonth]),
                          style: context.tt.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              FilterChipsRow<String>(options: _filters, selected: _filter, onSelected: (v) => setState(() => _filter = v)),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                SizedBox(
                  height: 320,
                  child: EmptyState(
                    icon: Icons.exit_to_app_rounded,
                    title: tr('No gate passes'),
                    message: tr('Tap "New pass" when you need to step out during work hours.'),
                  ),
                )
              else
                for (var i = 0; i < shown.length; i++)
                  FadeSlideIn(
                    delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: GatePassCard(
                        pass: shown[i],
                        busy: _busyId == shown[i].id,
                        onCancel: () => _cancel(shown[i]),
                        onLeave: () => _mark(shown[i], true, rules),
                        onBack: () => _mark(shown[i], false, rules),
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// One gate pass. Buttons follow the `actions` block of the pass.
class GatePassCard extends StatelessWidget {
  const GatePassCard({
    super.key,
    required this.pass,
    this.busy = false,
    this.onCancel,
    this.onLeave,
    this.onBack,
    this.showEmployee = false,
  });

  final GatePass pass;
  final bool busy;
  final VoidCallback? onCancel;
  final VoidCallback? onLeave;
  final VoidCallback? onBack;
  final bool showEmployee;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final g = pass;
    final date = g.passDate;
    final who = g.raw['employee'] is Map ? Json.str(Json.map(g.raw['employee'])['name']) : null;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                child: Column(
                  children: [
                    Text('${date?.day ?? ''}', style: context.tt.titleMedium),
                    Text(date == null ? '' : Fmt.monthShort(date.month), style: context.tt.labelSmall),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(showEmployee && who != null ? who : g.passTypeDisplay, style: context.tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    Text(
                      [g.number, if (showEmployee) g.passTypeDisplay].where((e) => e.isNotEmpty).join(' · '),
                      style: context.tt.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusChip(status: g.status, label: g.statusDisplay, kind: gatePassKind(g), dense: true),
                  if (g.overdue)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: StatusChip(status: 'OVERDUE', label: tr('Overdue'), kind: StatusKind.danger, dense: true),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              MiniFact(icon: Icons.schedule_rounded, text: g.timeText),
              if (g.plannedMinutes > 0) MiniFact(icon: Icons.timelapse_rounded, text: Fmt.minutes(g.plannedMinutes)),
              if (g.destination.isNotEmpty) MiniFact(icon: Icons.place_outlined, text: g.destination),
            ],
          ),
          if (g.reason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(g.reason, style: context.tt.bodyMedium),
          ],
          if (g.actualOutAt != null || g.actualInAt != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                if (g.actualOutAt != null) MiniFact(icon: Icons.logout_rounded, text: tr('Out {0}', [Fmt.time(g.actualOutAt)]), color: p.accent),
                if (g.actualInAt != null) MiniFact(icon: Icons.login_rounded, text: tr('Back {0}', [Fmt.time(g.actualInAt)]), color: p.success),
                if (g.lateReturnMinutes > 0)
                  MiniFact(icon: Icons.warning_amber_rounded, text: tr('Late by {0}', [Fmt.minutes(g.lateReturnMinutes)]), color: p.danger),
                if (g.returnNotRecorded) MiniFact(icon: Icons.help_outline_rounded, text: tr('Return not recorded'), color: p.warning),
              ],
            ),
          ],
          if (g.cancelReason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(tr('Cancelled: {0}', [g.cancelReason]), style: context.tt.bodySmall),
          ],
          ApprovalStepper(record: g.raw),
          if (g.canMarkOut || g.canMarkIn || g.canCancel) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (g.canMarkOut)
                  Expanded(child: GradientButton(label: tr("I'm leaving"), icon: Icons.logout_rounded, height: 46, loading: busy, onPressed: busy ? null : onLeave)),
                if (g.canMarkIn)
                  Expanded(child: GradientButton(label: tr("I'm back"), icon: Icons.login_rounded, height: 46, loading: busy, onPressed: busy ? null : onBack)),
                if ((g.canMarkOut || g.canMarkIn) && g.canCancel) const SizedBox(width: 12),
                if (g.canCancel)
                  Expanded(child: SoftButton(label: tr('Cancel'), icon: Icons.close_rounded, danger: true, height: 46, onPressed: busy ? null : onCancel)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// Request form
// =============================================================================

class NewGatePassPage extends StatefulWidget {
  const NewGatePassPage({super.key, required this.rules});
  final GatePassRules rules;

  @override
  State<NewGatePassPage> createState() => _NewGatePassPageState();
}

class _NewGatePassPageState extends State<NewGatePassPage> {
  final _reason = TextEditingController();
  final _destination = TextEditingController();
  String _type = 'PERSONAL';
  DateTime _date = DateTime.now();
  TimeOfDay? _out;
  TimeOfDay? _back;
  bool _returning = true;
  bool _busy = false;
  ApiResult<dynamic>? _result;
  String? _localError;

  @override
  void dispose() {
    _reason.dispose();
    _destination.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_out == null) return setState(() => _localError = 'Choose the time you will leave.');
    if (_returning && _back == null) return setState(() => _localError = 'Choose the time you expect to be back.');
    if (_reason.text.trim().isEmpty) return setState(() => _localError = 'Write a short reason.');
    setState(() {
      _busy = true;
      _result = null;
      _localError = null;
    });
    final r = await GatePassService.instance.create(
      passDate: Fmt.ymd(_date),
      outTime: hhmm(_out!),
      returning: _returning,
      expectedReturnTime: _back == null ? null : hhmm(_back!),
      passType: _type,
      reason: _reason.text,
      destination: _destination.text,
    );
    if (!mounted) return;
    if (r.ok) {
      DataRefresh.instance.bump();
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
    final rules = widget.rules;
    final today = DateTime.now();
    final first = DateTime(today.year, today.month, today.day);
    return PageScaffold(
      title: tr('New gate pass'),
      subtitle: rules.sameDayOnly ? 'For today' : 'Up to 30 days ahead',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          PickerField<String>(
            label: tr('Type'),
            icon: Icons.category_outlined,
            options: [
              PickerOption(value: 'PERSONAL', label: tr('Personal')),
              PickerOption(value: 'OFFICIAL', label: tr('Official work')),
            ],
            value: _type,
            onChanged: (v) => setState(() => _type = v),
          ),
          if (rules.maxPassesPerMonth > 0 && _type == 'PERSONAL')
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                tr('{0} of {1} personal passes used this month.', [rules.personalPassesThisMonth, rules.maxPassesPerMonth]),
                style: context.tt.bodySmall,
              ),
            ),
          const SizedBox(height: 14),
          if (rules.sameDayOnly)
            InputDecorator(
              decoration: InputDecoration(labelText: tr('Date'), prefixIcon: Icon(Icons.event_rounded, size: 21)),
              child: Text(Fmt.date(first), style: context.tt.bodyLarge),
            )
          else
            DateField(
              label: tr('Date'),
              value: _date,
              firstDate: first,
              lastDate: first.add(const Duration(days: 30)),
              onChanged: (d) => setState(() => _date = d),
            ),
          const SizedBox(height: 14),
          TimeField(label: tr('Leaving at'), value: _out, onChanged: (t) => setState(() => _out = t)),
          const SizedBox(height: 6),
          SwitchListTile.adaptive(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            value: _returning,
            onChanged: (v) => setState(() => _returning = v),
            title: Text(tr('Coming back today?'), style: context.tt.titleSmall),
            subtitle: Text(_returning ? 'Add the time you expect to return' : 'You will not return to the office', style: context.tt.bodySmall),
          ),
          if (_returning) ...[
            TimeField(label: tr('Back by'), value: _back, onChanged: (t) => setState(() => _back = t)),
            if (rules.maxMinutesPerPass > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text(tr('Up to {0} per pass.', [Fmt.minutes(rules.maxMinutesPerPass)]), style: context.tt.bodySmall),
              ),
          ],
          const SizedBox(height: 14),
          AppTextField(
            controller: _reason,
            label: tr('Reason'),
            icon: Icons.notes_rounded,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _destination,
            label: tr('Where are you going? (optional)'),
            icon: Icons.place_outlined,
            textCapitalization: TextCapitalization.words,
          ),
          if (_localError != null) ...[
            const SizedBox(height: 14),
            ApiBanner(message: _localError!),
          ],
          if (_result != null) ...[
            const SizedBox(height: 14),
            ApiBanner.result(_result!),
          ],
          const ApproverLine(module: 'GATEPASS'),
          const SizedBox(height: 20),
          GradientButton(label: tr('Request gate pass'), icon: Icons.send_rounded, loading: _busy, onPressed: _busy ? null : _submit),
        ],
      ),
    );
  }
}
