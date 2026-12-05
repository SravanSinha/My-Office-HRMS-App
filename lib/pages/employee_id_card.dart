import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';

import '../common/common_widgets.dart';
import '../common/theme_manager.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';

/// Digital employee ID. The employee code is shown as a Code 128 barcode on a
/// white panel so a scanner can read it in light and dark themes.
class EmployeeIdCardPage extends StatelessWidget {
  const EmployeeIdCardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'My ID card',
      child: ApiLoader<UserModel>(
        loader: AuthService.instance.fetchProfile,
        builder: (context, u, refresh) {
          if (!u.hasEmployee || (u.employeeCode ?? '').isEmpty) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                GlassCard(
                  child: Text('No employee profile is linked to your account yet.', style: context.tt.bodyMedium),
                ),
              ],
            );
          }
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: FadeSlideIn(child: _IdCard(user: u)),
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: Text(
                  'Show this barcode to the scanner.',
                  style: context.tt.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _IdCard extends StatelessWidget {
  const _IdCard({required this.user});
  final UserModel user;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final org = AuthService.instance.selectedOrganization;
    final code = user.employeeCode!;
    final orgName = org?.name ?? user.organizationName ?? '';
    final role = [user.designationName, user.departmentName].whereType<String>().where((e) => e.isNotEmpty).toList();

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.sheet,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: p.glassBorder),
        boxShadow: [BoxShadow(color: p.shadowDark, blurRadius: 28, offset: const Offset(0, 12))],
      ),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.topCenter,
            children: [
              Container(
                height: 104,
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                decoration: BoxDecoration(gradient: p.brand),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (org?.logoUrl != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          org!.logoUrl!,
                          width: 30,
                          height: 30,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox(width: 30, height: 30),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Text(
                        orgName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.onPrimary, fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                    ),
                    Text(
                      'EMPLOYEE ID',
                      style: TextStyle(color: p.onPrimary.withValues(alpha: 0.8), fontWeight: FontWeight.w700, fontSize: 10.5, letterSpacing: 1.4),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 56),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: p.sheet),
                  child: AppAvatar(name: user.fullName, imageUrl: user.photoUrl, size: 96),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              children: [
                Text(user.employeeName ?? user.fullName, style: context.tt.titleLarge, textAlign: TextAlign.center),
                if (role.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(role.join(' · '), style: context.tt.bodyMedium, textAlign: TextAlign.center),
                  ),
                if ((user.branchName ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(user.branchName!, style: context.tt.bodySmall, textAlign: TextAlign.center),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
              child: Column(
                children: [
                  SizedBox(
                    height: 86,
                    width: double.infinity,
                    child: BarcodeWidget(
                      barcode: Barcode.code128(),
                      data: code,
                      drawText: false,
                      color: Colors.black,
                      backgroundColor: Colors.white,
                      errorBuilder: (_, __) => const Center(child: Text('Barcode unavailable', style: TextStyle(color: Colors.black54))),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    code,
                    style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: 2.4),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
