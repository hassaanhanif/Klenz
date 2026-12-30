import 'package:flutter/material.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../state/klenz_app_state.dart';
import 'admin_panel_screen.dart';
import 'auth_screens.dart';
import 'billing_screen.dart';
import 'onboarding_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _editProfileDialog(BuildContext context) async {
    final state = KlenzScope.of(context);
    final user = state.currentUser;
    if (user == null) return;
    final nameCtrl = TextEditingController(text: user.fullName);
    final phoneCtrl = TextEditingController(text: user.phone);
    final policyCtrl = TextEditingController(text: user.policyHolderId);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KlenzColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Edit profile', style: KlenzTheme.heading(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(hintText: 'Full name')),
            const SizedBox(height: 10),
            TextField(controller: phoneCtrl, decoration: const InputDecoration(hintText: 'Phone number')),
            const SizedBox(height: 10),
            TextField(controller: policyCtrl, decoration: const InputDecoration(hintText: 'Policy holder ID')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: KlenzColors.blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
            ),
            onPressed: () async {
              await state.updateProfile({
                'full_name': nameCtrl.text.trim(),
                'phone': phoneCtrl.text.trim(),
                'policy_holder_id': policyCtrl.text.trim(),
              });
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = KlenzScope.of(context);
    final user = state.currentUser;
    final initial = (user?.firstName.isNotEmpty ?? false) ? user!.firstName[0].toUpperCase() : 'K';

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 16, KlenzSpacing.side, 116),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Profile', style: KlenzTheme.heading(28)),
            const SizedBox(height: 18),
            KlenzCard(
              color: KlenzColors.ink,
              showShadow: false,
              child: Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: const BoxDecoration(
                      color: KlenzColors.lime,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(initial, style: KlenzTheme.heading(22, color: KlenzColors.ink)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user?.fullName ?? 'Guest', style: KlenzTheme.heading(18, color: Colors.white)),
                        Text(user?.email ?? '', style: KlenzTheme.body(12.5, color: Colors.white.withValues(alpha: 0.72))),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _editProfileDialog(context),
                    icon: const Icon(Icons.edit_outlined, color: KlenzColors.lime),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            KlenzCard(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BillingScreen()),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: KlenzColors.lime,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(Icons.workspace_premium_outlined, color: KlenzColors.ink),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Plan & billing', style: KlenzTheme.body(14.5, color: KlenzColors.ink, weight: FontWeight.w600)),
                        Text(
                          user?.plan == 'pro'
                              ? 'KLENZ Pro · Unlimited scans'
                              : 'Free · ${user?.scansUsed ?? 0}/5 scans used · Upgrade PKR 200/mo',
                          style: KlenzTheme.body(12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: KlenzColors.muted),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (user?.isAdmin == true) ...[
              KlenzCard(
                color: KlenzColors.blue,
                showShadow: false,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminPanelScreen()),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: KlenzColors.lime,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(Icons.admin_panel_settings_outlined, color: KlenzColors.ink),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Admin panel', style: KlenzTheme.heading(16, color: Colors.white)),
                          Text('Manage users, claims & system', style: KlenzTheme.body(12, color: Colors.white.withValues(alpha: 0.8))),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: KlenzColors.lime),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            KlenzCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  SwitchListTile(
                    activeThumbColor: KlenzColors.blue,
                    title: Text('Auto-audit on upload', style: KlenzTheme.body(14.5, color: KlenzColors.ink, weight: FontWeight.w600)),
                    value: user?.autoAuditEnabled ?? true,
                    onChanged: (v) => state.updateProfile({'auto_audit_enabled': v}),
                  ),
                  const Divider(color: KlenzColors.divider),
                  SwitchListTile(
                    activeThumbColor: KlenzColors.blue,
                    title: Text('Instant alerts', style: KlenzTheme.body(14.5, color: KlenzColors.ink, weight: FontWeight.w600)),
                    value: user?.instantAlertsEnabled ?? true,
                    onChanged: (v) => state.updateProfile({'instant_alerts_enabled': v}),
                  ),
                  const Divider(color: KlenzColors.divider),
                  SwitchListTile(
                    activeThumbColor: KlenzColors.blue,
                    title: Text('Strict compliance mode', style: KlenzTheme.body(14.5, color: KlenzColors.ink, weight: FontWeight.w600)),
                    value: user?.strictComplianceMode ?? false,
                    onChanged: (v) => state.updateProfile({'strict_compliance_mode': v}),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            KlenzCard(
              onTap: () => showServerConfigDialog(context),
              child: Row(
                children: [
                  const Icon(Icons.settings_ethernet_rounded, color: KlenzColors.blue),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Backend Server URL', style: KlenzTheme.body(14.5, color: KlenzColors.ink, weight: FontWeight.w600)),
                        Text(state.apiBaseUrl, style: KlenzTheme.body(12)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: KlenzColors.muted),
                ],
              ),
            ),
            const SizedBox(height: 20),
            KlenzButton(
              label: 'Log out',
              variant: KlenzButtonVariant.ink,
              leadingIcon: Icons.logout_rounded,
              onPressed: () async {
                await state.logout();
                if (!context.mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const OnboardingScreen()),
                  (_) => false,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
