import 'package:flutter/material.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../state/klenz_app_state.dart';
import 'claim_detail_screen.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = KlenzScope.of(context);
    final stats = state.stats;
    final totalByType = stats.claimsByType.values.fold(0, (a, b) => a + b);
    final providerInfo = stats.aiProviderStatus;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: state.refreshAll,
        color: KlenzColors.blue,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 16, KlenzSpacing.side, 116),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Reports', style: KlenzTheme.heading(28)),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: KlenzCard(
                      color: KlenzColors.ink,
                      showShadow: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Total claimed', style: KlenzTheme.body(12, color: Colors.white.withValues(alpha: 0.7))),
                          const SizedBox(height: 6),
                          Text(
                            formatPkr(stats.totalClaimedAmount),
                            style: KlenzTheme.heading(18, color: KlenzColors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: KlenzCard(
                      color: KlenzColors.lime,
                      showShadow: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Discrepancies', style: KlenzTheme.body(12, color: KlenzColors.ink.withValues(alpha: 0.75))),
                          const SizedBox(height: 6),
                          Text(
                            formatPkr(stats.totalDiscrepancyAmount),
                            style: KlenzTheme.heading(18, color: KlenzColors.ink),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              KlenzCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Claims by category', style: KlenzTheme.heading(17)),
                    const SizedBox(height: 14),
                    ...['hospital', 'opd', 'dental'].map((type) {
                      final count = stats.claimsByType[type] ?? 0;
                      final pct = totalByType == 0 ? 0.0 : count / totalByType;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  type.toUpperCase(),
                                  style: KlenzTheme.body(12.5, color: KlenzColors.ink, weight: FontWeight.w600),
                                ),
                                Text('$count claim(s)', style: KlenzTheme.body(12)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: pct,
                                minHeight: 8,
                                backgroundColor: KlenzColors.soft,
                                color: KlenzColors.blue,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              KlenzCard(
                color: KlenzColors.soft,
                showShadow: false,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.auto_awesome_rounded, color: KlenzColors.blue, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AI Engine: ${providerInfo['active_provider'] ?? 'deterministic_local'}',
                            style: KlenzTheme.body(13.5, color: KlenzColors.ink, weight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            providerInfo['note']?.toString() ?? 'Rule + RAG engine active.',
                            style: KlenzTheme.body(12.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text('Audited claims', style: KlenzTheme.heading(18)),
              const SizedBox(height: 10),
              if (state.claims.isEmpty)
                KlenzCard(
                  child: Text('No claims available yet.', style: KlenzTheme.body(13.5)),
                )
              else
                ...state.claims.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: KlenzCard(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ClaimDetailScreen(claimId: c.id)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.hospitalName, style: KlenzTheme.body(15, color: KlenzColors.ink, weight: FontWeight.w600)),
                                Text('Score ${c.readinessScore} · ${c.issuesCount} issue(s)', style: KlenzTheme.body(12)),
                              ],
                            ),
                          ),
                          StatusChip.fromClaimStatus(c.status, issuesCount: c.issuesCount),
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
