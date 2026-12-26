import 'package:flutter/material.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../state/klenz_app_state.dart';
import 'claims_history_screen.dart';
import 'dashboard_screen.dart';
import 'hospital_finder_screen.dart';
import 'new_claim_screen.dart';
import 'profile_screen.dart';

class MainShell extends StatefulWidget {
  final int initialIndex;
  const MainShell({super.key, this.initialIndex = 0});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  void _switchTab(int i) => setState(() => _currentIndex = i);

  void _openAlertsSheet() {
    final state = KlenzScope.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: KlenzColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Alerts', style: KlenzTheme.heading(22)),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, color: KlenzColors.ink),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (state.notifications.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      'No alerts yet. Run an audit to see updates here.',
                      style: KlenzTheme.body(14),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: state.notifications.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final n = state.notifications[i];
                      final isWarn = n.kind == 'warning';
                      return KlenzCard(
                        radius: 20,
                        padding: const EdgeInsets.all(14),
                        onTap: () {
                          state.markNotificationRead(n.id);
                          Navigator.pop(ctx);
                        },
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: isWarn ? KlenzColors.missingBg : KlenzColors.soft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                isWarn ? Icons.warning_amber_rounded : Icons.notifications_none_rounded,
                                color: isWarn ? KlenzColors.missingText : KlenzColors.blue,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    n.title,
                                    style: KlenzTheme.body(14, color: KlenzColors.ink, weight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(n.message, style: KlenzTheme.body(12.5)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = KlenzScope.of(context);
    final unread = state.notifications.any((n) => !n.isRead);

    final pages = [
      DashboardScreen(onNavigateTab: _switchTab),
      const ClaimsHistoryScreen(),
      const HospitalFinderScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      backgroundColor: KlenzColors.bg,
      extendBody: true,
      body: IndexedStack(index: _currentIndex, children: pages),
      bottomNavigationBar: KlenzBottomNav(
        currentIndex: _currentIndex,
        hasUnreadAlerts: unread,
        onTap: _switchTab,
        onAddTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NewClaimScreen()),
        ),
        onAlertsTap: _openAlertsSheet,
      ),
    );
  }
}
