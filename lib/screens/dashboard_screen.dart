import 'package:flutter/material.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../models/klenz_models.dart';
import '../state/klenz_app_state.dart';
import 'claim_detail_screen.dart';
import 'hospital_finder_screen.dart';
import 'new_claim_screen.dart';

class DashboardScreen extends StatelessWidget {
  final ValueChanged<int> onNavigateTab;
  const DashboardScreen({super.key, required this.onNavigateTab});

  IconData _iconForType(String type) {
    switch (type.toLowerCase()) {
      case 'opd':
        return Icons.medical_services_outlined;
      case 'dental':
        return Icons.sentiment_satisfied_alt_outlined;
      default:
        return Icons.description_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = KlenzScope.of(context);
    final stats = state.stats;
    final firstName = state.currentUser?.firstName ?? 'there';
    final initial = firstName.isNotEmpty ? firstName[0].toUpperCase() : 'K';

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: state.refreshAll,
        color: KlenzColors.blue,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            KlenzSpacing.side,
            16,
            KlenzSpacing.side,
            116,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row: muted "Hey, <name>" + 2-line Space Grotesk 28 + ink avatar with lime initial
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hey, $firstName',
                          style: KlenzTheme.body(13.5, color: KlenzColors.muted, weight: FontWeight.w500),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Make your claims\nreject-proof.',
                          style: KlenzTheme.heading(28, height: 1.08),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: () => onNavigateTab(3),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: KlenzColors.ink,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initial,
                        style: KlenzTheme.heading(20, color: KlenzColors.lime),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Blue Hero Card (radius 32, decorative circles clipped inside)
              ClipRRect(
                borderRadius: BorderRadius.circular(KlenzRadii.hero),
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: KlenzColors.blue,
                  ),
                  child: Stack(
                    children: [
                      // Decorative lighter blue circle top-right
                      Positioned(
                        top: -36,
                        right: -30,
                        child: Container(
                          width: 150,
                          height: 150,
                          decoration: const BoxDecoration(
                            color: KlenzColors.blueLight,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      // Decorative lime circle bottom-right
                      Positioned(
                        bottom: -38,
                        right: 26,
                        child: Container(
                          width: 92,
                          height: 92,
                          decoration: const BoxDecoration(
                            color: KlenzColors.lime,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Lime "AI pre-check" chip
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: KlenzColors.lime,
                                borderRadius: BorderRadius.circular(KlenzRadii.pill),
                              ),
                              child: Text(
                                'AI pre-check',
                                style: KlenzTheme.body(11.5, color: KlenzColors.ink, weight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Fix it before they\nreject it.',
                              style: KlenzTheme.heading(24, color: KlenzColors.white, height: 1.12),
                            ),
                            const SizedBox(height: 20),
                            KlenzButton(
                              label: 'New audit',
                              variant: KlenzButtonVariant.ink,
                              trailingIcon: Icons.arrow_forward_rounded,
                              fullWidth: false,
                              height: 48,
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const NewClaimScreen()),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Two side-by-side stat tiles: White (audits run) + Lime (claim-ready)
              Row(
                children: [
                  Expanded(
                    child: KlenzCard(
                      radius: KlenzRadii.card,
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                      onTap: () => onNavigateTab(1),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${stats.totalAudits}',
                            style: KlenzTheme.heading(30, color: KlenzColors.ink),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'audits run',
                            style: KlenzTheme.body(13, color: KlenzColors.muted, weight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: KlenzCard(
                      radius: KlenzRadii.card,
                      color: KlenzColors.lime,
                      showShadow: false,
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                      onTap: () => onNavigateTab(1),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${stats.readyClaims}',
                            style: KlenzTheme.heading(30, color: KlenzColors.ink),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'claim-ready',
                            style: KlenzTheme.body(13, color: KlenzColors.ink.withValues(alpha: 0.78), weight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Quick Action: Find Hospitals (OpenStreetMap)
              KlenzCard(
                radius: KlenzRadii.card,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HospitalFinderScreen(
                      initialInsurer: state.currentUser?.insuranceProvider,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: KlenzColors.soft,
                        borderRadius: BorderRadius.circular(KlenzRadii.iconTile),
                      ),
                      child: const Icon(Icons.map_outlined, color: KlenzColors.blue, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Find hospitals',
                            style: KlenzTheme.body(15, color: KlenzColors.ink, weight: FontWeight.w700),
                          ),
                          Text(
                            'Nearby clinics, maps & driving directions',
                            style: KlenzTheme.body(12),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_rounded, color: KlenzColors.blue, size: 20),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Recent claims header + "See all" blue link
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Recent claims', style: KlenzTheme.heading(18)),
                  TextButton(
                    onPressed: () => onNavigateTab(1),
                    child: Text(
                      'See all',
                      style: KlenzTheme.body(13.5, color: KlenzColors.blue, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              if (stats.recentClaims.isEmpty)
                KlenzCard(
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: KlenzColors.soft,
                          borderRadius: BorderRadius.circular(KlenzRadii.iconTile),
                        ),
                        child: const Icon(Icons.description_outlined, color: KlenzColors.blue, size: 24),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No claims yet',
                        style: KlenzTheme.heading(17),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap "New audit" to add your medical bill & policy and run an AI pre-check.',
                        textAlign: TextAlign.center,
                        style: KlenzTheme.body(13),
                      ),
                    ],
                  ),
                )
              else
                ...stats.recentClaims.map(
                  (ClaimRecord claim) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: KlenzCard(
                      radius: KlenzRadii.card,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ClaimDetailScreen(claimId: claim.id),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: KlenzColors.soft,
                              borderRadius: BorderRadius.circular(KlenzRadii.iconTile),
                            ),
                            child: Icon(
                              _iconForType(claim.claimType),
                              color: KlenzColors.blue,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  claim.hospitalName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KlenzTheme.body(15, color: KlenzColors.ink, weight: FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${claim.patientName} · ${formatPkr(claim.claimedAmount)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KlenzTheme.body(12, color: KlenzColors.muted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusChip.fromClaimStatus(
                            claim.status,
                            issuesCount: claim.issuesCount,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
