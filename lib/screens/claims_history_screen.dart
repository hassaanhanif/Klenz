import 'package:flutter/material.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../state/klenz_app_state.dart';
import 'claim_detail_screen.dart';
import 'new_claim_screen.dart';

class ClaimsHistoryScreen extends StatefulWidget {
  const ClaimsHistoryScreen({super.key});

  @override
  State<ClaimsHistoryScreen> createState() => _ClaimsHistoryScreenState();
}

class _ClaimsHistoryScreenState extends State<ClaimsHistoryScreen> {
  String _filter = 'all';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = KlenzScope.of(context);
    final filtered = state.claims.where((c) {
      final matchesFilter = _filter == 'all' || c.status == _filter;
      final q = _query.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          c.hospitalName.toLowerCase().contains(q) ||
          c.patientName.toLowerCase().contains(q) ||
          c.policyNumber.toLowerCase().contains(q);
      return matchesFilter && matchesQuery;
    }).toList();

    final filters = ['all', 'ready', 'needs_attention', 'flagged', 'awaiting_documents'];

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 16, KlenzSpacing.side, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Claims', style: KlenzTheme.heading(28)),
                KlenzCircleIconButton(
                  icon: Icons.add_rounded,
                  bgColor: KlenzColors.lime,
                  iconColor: KlenzColors.ink,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const NewClaimScreen()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Search hospital, patient, or policy...',
                prefixIcon: Icon(Icons.search_rounded, color: KlenzColors.muted),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: filters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final f = filters[i];
                  final selected = _filter == f;
                  final label = f == 'awaiting_documents'
                      ? 'Docs needed'
                      : f.replaceAll('_', ' ');
                  return GestureDetector(
                    onTap: () => setState(() => _filter = f),
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: selected ? KlenzColors.ink : KlenzColors.white,
                        borderRadius: BorderRadius.circular(KlenzRadii.pill),
                        boxShadow: selected ? null : KlenzTheme.cardShadow,
                      ),
                      child: Text(
                        label[0].toUpperCase() + label.substring(1),
                        style: KlenzTheme.body(
                          12.5,
                          color: selected ? Colors.white : KlenzColors.ink,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: RefreshIndicator(
                onRefresh: state.refreshAll,
                color: KlenzColors.blue,
                child: filtered.isEmpty
                    ? ListView(
                        children: [
                          const SizedBox(height: 80),
                          Center(
                            child: Text(
                              'No matching claims yet.',
                              style: KlenzTheme.body(14),
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 116),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, i) {
                          final c = filtered[i];
                          return KlenzCard(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ClaimDetailScreen(claimId: c.id),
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
                                  child: const Icon(Icons.description_outlined, color: KlenzColors.blue, size: 22),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c.hospitalName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: KlenzTheme.body(15, color: KlenzColors.ink, weight: FontWeight.w600),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${c.patientName} · ${formatPkr(c.claimedAmount)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: KlenzTheme.body(12),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusChip.fromClaimStatus(c.status, issuesCount: c.issuesCount),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
