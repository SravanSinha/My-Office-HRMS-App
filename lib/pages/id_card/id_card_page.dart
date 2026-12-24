import 'package:my_office_hrms/widgets/fit_text.dart';
import 'dart:math' as math;

import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:screen_brightness/screen_brightness.dart';

import '../../core/network/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/employee_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/employee_service.dart';
import '../../widgets/app_drawer.dart' show OrgLogo;
import '../../widgets/common_widgets.dart';

/// Digital employee badge: organization logo and name, photo, details,
/// a Code 128 barcode (on white so scanners read it in dark mode too),
/// a back side, Save as PDF and a brightness boost for scanning.
class EmployeeIdCardPage extends StatefulWidget {
  const EmployeeIdCardPage({super.key});

  @override
  State<EmployeeIdCardPage> createState() => _EmployeeIdCardPageState();
}

class _IdData {
  const _IdData(this.user, this.employee);
  final UserModel user;
  final EmployeeProfile? employee;
}

class _EmployeeIdCardPageState extends State<EmployeeIdCardPage> {
  bool _back = false;
  bool _bright = false;

  @override
  void dispose() {
    if (_bright) ScreenBrightness().resetApplicationScreenBrightness().catchError((_) {});
    super.dispose();
  }

  Future<ApiResult<_IdData>> _load() async {
    final u = await AuthService.instance.fetchProfile();
    if (!u.ok || u.data == null) return ApiResult.failure(u.message);
    final e = await EmployeeService.instance.load();
    return ApiResult<_IdData>(ok: true, statusCode: 200, message: '', data: _IdData(u.data!, e.data));
  }

  Future<void> _toggleBright() async {
    try {
      if (_bright) {
        await ScreenBrightness().resetApplicationScreenBrightness();
      } else {
        await ScreenBrightness().setApplicationScreenBrightness(1.0);
      }
      setState(() => _bright = !_bright);
    } catch (_) {
      if (mounted) showAppSnack(context, tr('Could not change brightness'), error: true);
    }
  }

  Future<void> _savePdf(_IdData d) async {
    final u = d.user;
    final org = AuthService.instance.selectedOrganization;
    final doc = pw.Document();
    final card = PdfPageFormat(85.6 * PdfPageFormat.mm, 54 * PdfPageFormat.mm, marginAll: 4 * PdfPageFormat.mm);
    final details = _details(d);
    doc.addPage(pw.Page(
      pageFormat: card,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(org?.name ?? u.organizationName ?? '', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(u.employeeName ?? u.fullName, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.Text([u.designationName, u.departmentName].whereType<String>().where((e) => e.isNotEmpty).join(' · '), style: const pw.TextStyle(fontSize: 7)),
          pw.SizedBox(height: 4),
          for (final e in details.entries) pw.Text('${e.key}: ${e.value}', style: const pw.TextStyle(fontSize: 6.5)),
          pw.Spacer(),
          pw.BarcodeWidget(barcode: pw.Barcode.code128(), data: u.employeeCode!, height: 22, drawText: true, textStyle: const pw.TextStyle(fontSize: 6)),
          pw.SizedBox(height: 2),
          pw.Text('Issued via My Office HRMS', style: const pw.TextStyle(fontSize: 5, color: PdfColors.grey600)),
        ],
      ),
    ));
    try {
      await Printing.sharePdf(bytes: await doc.save(), filename: 'id-card-${u.employeeCode}.pdf');
    } catch (_) {
      if (mounted) showAppSnack(context, tr('Could not create the PDF'), error: true);
    }
  }

  Map<String, String> _details(_IdData d) {
    final e = d.employee;
    final blood = e == null ? null : Json.str(e.raw['blood_group']);
    return {
      if (blood != null && blood.isNotEmpty) tr('Blood group'): blood,
      if (e?.joiningDate != null) tr('Joined'): Fmt.date(e!.joiningDate),
      if ((d.user.branchName ?? '').isNotEmpty) tr('Office'): d.user.branchName!,
      tr('Valid till'): Fmt.date(DateTime(DateTime.now().year, 12, 31)),
    };
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: tr('My ID card'),
      child: ApiLoader<_IdData>(
        loader: _load,
        builder: (context, d, refresh) {
          final u = d.user;
          if (!u.hasEmployee || (u.employeeCode ?? '').isEmpty) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                EmptyState(icon: Icons.badge_outlined, title: tr('No ID card yet'), message: tr('No employee profile is linked to your account yet.')),
              ],
            );
          }
          final details = _details(d);
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: GestureDetector(
                    onTap: () => setState(() => _back = !_back),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: _back ? 1 : 0),
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.easeInOutCubic,
                      builder: (context, t, _) {
                        final angle = t * math.pi;
                        final showBack = t > 0.5;
                        return Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.0012)
                            ..rotateY(angle),
                          child: showBack
                              ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: _BackSide(data: d))
                              : _FrontSide(user: u, details: details),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Center(child: Text(tr('Tap the card to flip it'), style: context.tt.bodySmall)),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SoftButton(
                      label: _bright ? tr('Normal brightness') : tr('Brightness up'),
                      icon: _bright ? Icons.brightness_5_rounded : Icons.brightness_high_rounded,
                      onPressed: _toggleBright,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: GradientButton(label: tr('Save PDF'), icon: Icons.picture_as_pdf_rounded, onPressed: () => _savePdf(d))),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FrontSide extends StatelessWidget {
  const _FrontSide({required this.user, required this.details});
  final UserModel user;
  final Map<String, String> details;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final org = AuthService.instance.selectedOrganization;
    final orgName = org?.name ?? user.organizationName ?? '';
    final role = [user.designationName, user.departmentName].whereType<String>().where((e) => e.isNotEmpty).toList();
    return _CardFrame(
      child: Column(
        children: [
          // Lanyard slot
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Container(width: 46, height: 7, decoration: BoxDecoration(color: p.ground, borderRadius: BorderRadius.circular(6), border: Border.all(color: p.hairline))),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(gradient: p.header, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(9)),
                  child: OrgLogo(name: orgName, url: org?.logoUrl, size: 30),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FitText(orgName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                ),
                Text(tr('EMPLOYEE ID'), style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w700, fontSize: 9.5, letterSpacing: 1.3)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: p.primary.withValues(alpha: 0.35), width: 1.5)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: SizedBox(width: 96, height: 112, child: _Photo(name: user.fullName, url: user.photoUrl)),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                Text(user.employeeName ?? user.fullName, style: context.tt.titleLarge!.copyWith(fontWeight: FontWeight.w800), textAlign: TextAlign.center),
                if (role.isNotEmpty) Text(role.join(' · '), style: context.tt.bodyMedium!.copyWith(color: p.primary, fontWeight: FontWeight.w600), textAlign: TextAlign.center),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Wrap(
              runSpacing: 10,
              children: [
                for (final e in details.entries)
                  FractionallySizedBox(
                    widthFactor: 0.5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.key.toUpperCase(), style: context.tt.labelSmall!.copyWith(letterSpacing: 0.8, color: p.textMuted, fontSize: 9.5)),
                        Text(e.value, style: context.tt.bodyMedium!.copyWith(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(14, 16, 14, 0),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE6EBF2))),
            child: Column(
              children: [
                SizedBox(
                  height: 58,
                  width: double.infinity,
                  child: BarcodeWidget(
                    barcode: Barcode.code128(),
                    data: user.employeeCode!,
                    drawText: false,
                    color: Colors.black,
                    backgroundColor: Colors.white,
                    errorBuilder: (_, __) => Center(child: Text(tr('Barcode unavailable'), style: TextStyle(color: Colors.black54))),
                  ),
                ),
                const SizedBox(height: 6),
                Text(user.employeeCode!, style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w800, fontSize: 14, letterSpacing: 2.4)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset('assets/icons/icon_foreground.png', width: 14, height: 14),
                const SizedBox(width: 6),
                Text(tr('Issued via My Office HRMS'), style: context.tt.labelSmall!.copyWith(color: p.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BackSide extends StatelessWidget {
  const _BackSide({required this.data});
  final _IdData data;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final e = data.employee;
    final org = AuthService.instance.selectedOrganization;
    Widget row(IconData icon, String label, String? value) {
      if (value == null || value.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: p.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.tt.labelSmall!.copyWith(color: p.textMuted)),
                  Text(value, style: context.tt.bodyMedium!.copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return _CardFrame(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('If found, please return to'), style: context.tt.labelMedium!.copyWith(color: p.textMuted)),
            const SizedBox(height: 4),
            Text(org?.name ?? data.user.organizationName ?? '', style: context.tt.titleMedium!.copyWith(fontWeight: FontWeight.w800)),
            if ((org?.location ?? '').isNotEmpty) Text(org!.location, style: context.tt.bodySmall),
            const SizedBox(height: 14),
            Divider(color: p.hairline),
            row(Icons.call_outlined, tr('Office phone'), org?.phone),
            row(Icons.mail_outline_rounded, tr('Office email'), org?.email),
            row(Icons.emergency_outlined, tr('Emergency contact'),
                e?.emergencyName == null ? null : '${e!.emergencyName}${e.emergencyNumber == null ? '' : ' · ${e.emergencyNumber}'}'),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(12)),
              child: Text(
                tr('This card is the property of the organization and must be shown on request. It is valid only with an active employment.'),
                style: context.tt.bodySmall,
              ),
            ),
            const SizedBox(height: 16),
            Center(child: Text(tr('Issued via My Office HRMS'), style: context.tt.labelSmall!.copyWith(color: p.textMuted))),
          ],
        ),
      ),
    );
  }
}

class _CardFrame extends StatelessWidget {
  const _CardFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      constraints: const BoxConstraints(minHeight: 520),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.hairline),
        boxShadow: p.cardShadows,
      ),
      child: child,
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.name, this.url});
  final String name;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fallback = Container(
      color: p.primarySoft,
      alignment: Alignment.center,
      child: Text(Fmt.initials(name), style: TextStyle(color: p.primary, fontSize: 32, fontWeight: FontWeight.w800)),
    );
    if (url == null) return fallback;
    return Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback);
  }
}
