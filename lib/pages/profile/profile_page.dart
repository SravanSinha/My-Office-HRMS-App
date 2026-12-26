import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../widgets/common_widgets.dart';
import '../../core/navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/network/api_service.dart';
import '../../models/employee_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/employee_service.dart';
import '../id_card/id_card_page.dart';
import '../../models/growth_model.dart';
import '../../services/growth_service.dart';
import '../../widgets/rating_widgets.dart';
import 'profile_extras_pages.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('My profile'),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SegmentTabs(
              labels: const ['Account', 'Employee'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: _tab == 0 ? const _AccountTab() : const _EmployeeTab(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Account (accounts/my-profile + update)
// =============================================================================

class _AccountTab extends StatefulWidget {
  const _AccountTab();

  @override
  State<_AccountTab> createState() => _AccountTabState();
}

class _AccountTabState extends State<_AccountTab> {
  int _epoch = 0;

  Future<void> _edit(UserModel user) async {
    final msg = await showAppSheet<String>(
      context,
      title: tr('Change photo'),
      subtitle: tr('For name, email or mobile use Request a correction'),
      builder: (_) => _EditProfileSheet(user: user),
    );
    if (msg != null && mounted) {
      showAppSnack(context, msg);
      setState(() => _epoch++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ApiLoader<UserModel>(
      reloadKey: _epoch,
      loader: AuthService.instance.fetchProfile,
      builder: (context, u, refresh) {
        final p = context.pal;
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            FadeSlideIn(
              child: GlassCard(
                radius: AppRadius.xl,
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    AppAvatar(name: u.fullName, imageUrl: u.photoUrl, size: 92),
                    const SizedBox(height: 14),
                    Text(u.fullName, style: context.tt.titleLarge, textAlign: TextAlign.center),
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        StatusChip(status: 'ROLE', label: u.roleName, kind: StatusKind.accent),
                        if (u.isOrgOwner) StatusChip(status: 'OWNER', label: tr('Organization owner'), kind: StatusKind.success),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SoftButton(label: tr('Change photo'), icon: Icons.photo_camera_rounded, onPressed: () => _edit(u)),
                    if (u.hasEmployee) ...[
                      const SizedBox(height: 10),
                      SoftButton(
                        label: tr('My ID card'),
                        icon: Icons.badge_rounded,
                        onPressed: () => pushPage(context, const EmployeeIdCardPage()),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (u.hasEmployee) ...[
              const SizedBox(height: 12),
              const ProfileLinksCard(),
            ],
            const SizedBox(height: 12),
            GlassCard(
              child: Column(
                children: [
                  InfoRow(label: tr('Username'), value: u.username, icon: Icons.alternate_email_rounded),
                  InfoRow(label: tr('Email'), value: u.email, icon: Icons.mail_outline_rounded),
                  InfoRow(label: tr('Mobile'), value: u.mobile, icon: Icons.phone_outlined),
                  InfoRow(
                    label: tr('Account'),
                    value: u.isActive ? 'Active' : 'Inactive',
                    icon: Icons.verified_user_rounded,
                    valueColor: u.isActive ? p.success : p.danger,
                  ),
                  if (u.joinedAt != null) InfoRow(label: tr('Member since'), value: Fmt.date(u.joinedAt), icon: Icons.event_available_rounded),
                  if (u.hasEmployee)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(tr('To change these, use Request a correction.'), style: context.tt.bodySmall),
                    ),
                ],
              ),
            ),
            if (u.hasEmployee) ...[
              SectionHeader(title: tr('Work')),
              GlassCard(
                child: Column(
                  children: [
                    InfoRow(label: tr('Employee code'), value: u.employeeCode, icon: Icons.badge_outlined),
                    InfoRow(label: tr('Organization'), value: u.organizationName, icon: Icons.apartment_rounded),
                    InfoRow(label: tr('Branch'), value: u.branchName, icon: Icons.location_city_rounded),
                    InfoRow(label: tr('Department'), value: u.departmentName, icon: Icons.groups_rounded),
                    InfoRow(label: tr('Designation'), value: u.designationName, icon: Icons.work_outline_rounded),
                    InfoRow(label: tr('Reports to'), value: u.reportsToName, icon: Icons.supervisor_account_rounded),
                    if (u.accessRoleName != null) InfoRow(label: tr('Access role'), value: u.accessRoleName, icon: Icons.admin_panel_settings_outlined),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({required this.user});
  final UserModel user;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  String? _photo;
  bool _busy = false;
  ApiResult<dynamic>? _result;
  String? _localError;

  Future<void> _pick(ImageSource source) async {
    try {
      final x = await ImagePicker().pickImage(source: source, maxWidth: 1280, imageQuality: 85);
      if (x != null && mounted) setState(() => _photo = x.path);
    } catch (_) {
      if (mounted) showAppSnack(context, 'Could not open the picker. Check permissions and try again.', error: true);
    }
  }

  /// Batch 61b: remove the current picture (after a confirm).
  Future<void> _remove() async {
    final yes = await showConfirmDialog(context,
        title: 'Remove picture?',
        message: 'Your initials will show instead until you add a new picture.',
        confirmLabel: tr('Remove'),
        destructive: true);
    if (!yes || !mounted) return;
    setState(() {
      _busy = true;
      _result = null;
      _localError = null;
    });
    final r = await AuthService.instance.removeProfilePhoto();
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(tr('Picture removed'));
      return;
    }
    setState(() {
      _busy = false;
      _result = r;
    });
  }

  Future<void> _save() async {
    if (_photo == null) {
      setState(() => _localError = tr('Pick a photo first.'));
      return;
    }
    setState(() {
      _busy = true;
      _localError = null;
      _result = null;
    });
    final r = await AuthService.instance.updateProfile(photoPath: _photo);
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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            AppAvatar(name: widget.user.fullName, imageUrl: _photo == null ? widget.user.photoUrl : null, size: 64),
            const SizedBox(width: 14),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SoftButton(label: tr('Gallery'), icon: Icons.photo_library_rounded, expanded: false, height: 40, onPressed: () => _pick(ImageSource.gallery)),
                  SoftButton(label: tr('Camera'), icon: Icons.camera_alt_rounded, expanded: false, height: 40, onPressed: () => _pick(ImageSource.camera)),
                  if (_photo == null && widget.user.photoUrl != null)
                    SoftButton(
                        key: const ValueKey('remove-photo'),
                        label: tr('Remove picture'),
                        icon: Icons.delete_outline_rounded,
                        expanded: false,
                        height: 40,
                        danger: true,
                        onPressed: _busy ? null : _remove),
                ],
              ),
            ),
          ],
        ),
        if (_photo != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(tr('New photo selected'), style: context.tt.bodySmall!.copyWith(color: context.pal.success)),
          ),
        if (_result != null) ...[
          const SizedBox(height: 14),
          ApiBanner.result(_result!),
        ] else if (_localError != null) ...[
          const SizedBox(height: 14),
          ApiBanner(message: _localError!),
        ],
        const SizedBox(height: 18),
        GradientButton(label: tr('Save changes'), loading: _busy, onPressed: _save),
      ],
    );
  }
}

// =============================================================================
// Employee profile
// =============================================================================

class _EmployeeTab extends StatelessWidget {
  const _EmployeeTab();

  @override
  Widget build(BuildContext context) {
    return ApiLoader<EmployeeProfile>(
      loader: () => EmployeeService.instance.load(force: true),
      builder: (context, e, refresh) {
        final p = context.pal;
        final auth = AuthService.instance;
        Widget section(String title, List<Widget> rows) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.tt.titleMedium),
                const SizedBox(height: 4),
                ...rows,
              ],
            ),
          ),
        );
        final docs = e.documents;
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            FadeSlideIn(
              child: GlassCard(
                radius: AppRadius.xl,
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    AppAvatar(name: e.fullName, imageUrl: e.photoUrl, size: 64),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.fullName, style: context.tt.titleLarge),
                          Text(
                            [e.employeeCode, if (e.oldStaffNumber != null) '${tr('Old staff no.')} ${e.oldStaffNumber}'].join(' · '),
                            style: context.tt.bodySmall,
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              StatusChip(status: e.employmentStatus, dense: true),
                              if (e.employmentType != null)
                                StatusChip(status: e.employmentType!, label: Fmt.humanize(e.employmentType!), kind: StatusKind.accent, dense: true),
                              if (e.employmentEndDate != null)
                                StatusChip(status: 'ENDS', label: '${tr('Ends')} ${Fmt.date(e.employmentEndDate)}', kind: StatusKind.warning, dense: true),
                              if (e.onProbation) StatusChip(status: 'PROBATION', label: tr('On probation'), kind: StatusKind.warning, dense: true),
                              if (e.isConfirmed) StatusChip(status: 'CONFIRMED', label: tr('Confirmed'), kind: StatusKind.success, dense: true),
                              if (e.organizationName.isNotEmpty)
                                StatusChip(status: 'ORG', label: e.organizationName, kind: StatusKind.info, dense: true),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            section('Employment', [
              InfoRow(label: tr('Designation'), value: e.designationRefName ?? e.designation, icon: Icons.work_outline_rounded),
              InfoRow(label: tr('Department'), value: e.departmentRefName ?? e.department, icon: Icons.account_tree_outlined),
              InfoRow(label: tr('Branch'), value: e.branchName, icon: Icons.location_city_rounded),
              InfoRow(
                label: tr('Reports to'),
                value: e.reportsToName == null ? null : '${e.reportsToName}${e.reportsToCode == null ? '' : ' (${e.reportsToCode})'}',
                icon: Icons.supervisor_account_rounded,
              ),
              InfoRow(label: tr('Joining date'), value: e.joiningDate == null ? null : Fmt.date(e.joiningDate), icon: Icons.event_available_rounded),
              if (e.onProbation && e.probationEndDate != null)
                InfoRow(label: tr('Probation ends on'), value: Fmt.date(e.probationEndDate), icon: Icons.hourglass_bottom_rounded),
              if (e.resignationDate != null)
                InfoRow(label: tr('Resignation date'), value: Fmt.date(e.resignationDate), icon: Icons.event_busy_rounded),
              InfoRow(label: tr('Work state'), value: e.workStateName, icon: Icons.map_outlined),
              InfoRow(label: tr('Access role'), value: e.accessRoleName, icon: Icons.admin_panel_settings_outlined),
              InfoRow(
                label: tr('Attendance'),
                value: e.attendanceLocationExempt ? 'Remote - punch from anywhere' : 'At office location',
                icon: Icons.location_on_outlined,
              ),
            ]),
            section('Personal', [
              InfoRow(label: tr('Date of birth'), value: e.dateOfBirth == null ? null : Fmt.date(e.dateOfBirth), icon: Icons.cake_outlined),
              InfoRow(label: tr('Gender'), value: e.gender == null ? null : Fmt.humanize(e.gender!), icon: Icons.person_outline_rounded),
              InfoRow(label: tr('Mobile'), value: e.mobile, icon: Icons.phone_outlined),
              InfoRow(label: tr('Alternate mobile'), value: e.alternateMobile, icon: Icons.phone_forwarded_outlined),
              InfoRow(label: tr('Personal email'), value: e.personalEmail, icon: Icons.mail_outline_rounded),
            ]),
            section('Address', [
              InfoRow(label: tr('Address'), value: e.address, icon: Icons.home_outlined),
              if (e.structuredAddress != null) InfoRow(label: tr('Area'), value: e.structuredAddress, icon: Icons.location_city_rounded),
            ]),
            section('Emergency contact', [
              InfoRow(label: tr('Name'), value: e.emergencyName, icon: Icons.person_pin_circle_outlined),
              InfoRow(label: tr('Number'), value: e.emergencyNumber, icon: Icons.phone_in_talk_rounded),
              InfoRow(label: tr('Relation'), value: e.emergencyRelation, icon: Icons.family_restroom_rounded),
            ]),
            section('Statutory & bank', [
              _MaskedRow(label: 'PAN', value: e.panNumber, icon: Icons.badge_outlined),
              _MaskedRow(label: 'PF UAN', value: e.pfUan, icon: Icons.numbers_rounded),
              InfoRow(label: tr('ESI IP number'), value: e.esiIpNumber, icon: Icons.health_and_safety_outlined),
              InfoRow(label: tr('Tax regime'), value: e.taxRegime, icon: Icons.receipt_outlined),
              if (e.vpfPercentage > 0)
                InfoRow(label: tr('Voluntary PF'), value: '${e.vpfPercentage.toStringAsFixed(e.vpfPercentage % 1 == 0 ? 0 : 2)}%', icon: Icons.savings_outlined),
              Divider(color: p.glassBorder),
              InfoRow(label: tr('Bank'), value: e.bankName, icon: Icons.account_balance_rounded),
              InfoRow(label: tr('Branch'), value: e.bankBranch, icon: Icons.store_mall_directory_outlined),
              InfoRow(label: 'IFSC', value: e.bankIfsc, icon: Icons.pin_outlined),
              _MaskedRow(label: tr('Account number'), value: e.bankAccountNumber, icon: Icons.credit_card_rounded),
              _MaskedRow(label: 'UPI ID', value: e.upiId, icon: Icons.qr_code_rounded, upi: true),
            ]),
            if (docs.isNotEmpty)
              section('Uploaded documents', [
                for (final d in docs) _DocTile(doc: d),
              ]),
            if (auth.organizations.length > 1)
              section('Organizations', [
                for (final o in auth.organizations)
                  InfoRow(
                    label: o.name,
                    value: o.id == auth.selectedOrganization?.id ? 'Selected' : null,
                    icon: Icons.apartment_rounded,
                    valueColor: p.success,
                  ),
              ]),
          ],
        );
      },
    );
  }
}

/// Sensitive value hidden by default, with a Show / Hide toggle.
class _MaskedRow extends StatefulWidget {
  const _MaskedRow({required this.label, required this.value, required this.icon, this.upi = false});
  final String label;
  final String? value;
  final IconData icon;
  final bool upi;

  @override
  State<_MaskedRow> createState() => _MaskedRowState();
}

class _MaskedRowState extends State<_MaskedRow> {
  bool _show = false;

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    if (v == null || v.isEmpty) {
      return InfoRow(label: widget.label, value: null, icon: widget.icon);
    }
    final shown = _show ? v : (widget.upi ? Fmt.maskUpi(v) : Fmt.mask(v));
    return InfoRow(
      label: widget.label,
      value: shown,
      icon: widget.icon,
      trailing: GestureDetector(
        onTap: () => setState(() => _show = !_show),
        child: Icon(_show ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 19, color: context.pal.primary),
      ),
    );
  }
}

class _DocTile extends StatelessWidget {
  const _DocTile({required this.doc});
  final EmployeeDocument doc;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final url = doc.fileUrl;
    return Pressable(
      onTap: url == null ? null : () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: p.info.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.description_rounded, color: p.info, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(doc.title, style: context.tt.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                  Text(
                    url == null
                        ? tr('File removed (storage policy)')
                        : [if (doc.description != null) doc.description!, Fmt.date(doc.createdAt)].join(' · '),
                    style: context.tt.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (url != null) Icon(Icons.open_in_new_rounded, size: 18, color: p.textMuted) else Icon(Icons.cloud_off_rounded, size: 18, color: p.textMuted),
          ],
        ),
      ),
    );
  }
}

/// My documents, My history, Request a correction, My requests.
class ProfileLinksCard extends StatefulWidget {
  const ProfileLinksCard({super.key});

  @override
  State<ProfileLinksCard> createState() => _ProfileLinksCardState();
}

class _ProfileLinksCardState extends State<ProfileLinksCard> {
  int _toAck = 0;
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    _counts();
  }

  Future<void> _counts() async {
    final svc = ProfileExtrasService.instance;
    final r = await Future.wait([svc.documents(), svc.myRequests()]);
    if (!mounted) return;
    final docs = r[0].data as MyDocuments?;
    final reqs = r[1].data as List<ChangeRequest>?;
    setState(() {
      _toAck = docs?.toAcknowledge ?? 0;
      _pending = reqs?.where((x) => x.isPending).length ?? 0;
    });
  }

  Future<void> _go(Widget page) async {
    final msg = await pushPage<String>(context, page);
    if (!mounted) return;
    if (msg != null) showAppSnack(context, msg);
    _counts();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        children: [
          LinkRow(
            key: const ValueKey('link-documents'),
            icon: Icons.folder_copy_rounded,
            color: p.info,
            title: tr('My documents'),
            subtitle: _toAck > 0 ? '$_toAck ${tr('to acknowledge')}' : tr('Letters, policies, certificates'),
            badge: _toAck > 0 ? '$_toAck' : null,
            onTap: () => _go(const MyDocumentsPage()),
          ),
          LinkRow(
            icon: Icons.timeline_rounded,
            color: p.violet,
            title: tr('My history'),
            subtitle: tr('Joining, promotions, transfers'),
            onTap: () => _go(const MyHistoryPage()),
          ),
          LinkRow(
            key: const ValueKey('link-correction'),
            icon: Icons.edit_note_rounded,
            color: p.accent,
            title: tr('Request a correction'),
            subtitle: tr('Name, contact, bank and more'),
            onTap: () => _go(const CorrectionRequestPage()),
          ),
          LinkRow(
            icon: Icons.fact_check_rounded,
            color: p.success,
            title: tr('My requests'),
            subtitle: _pending > 0 ? '$_pending ${tr('pending')}' : tr('Corrections sent to HR'),
            onTap: () => _go(const MyCorrectionsPage()),
          ),
        ],
      ),
    );
  }
}
