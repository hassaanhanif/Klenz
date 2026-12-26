import 'package:flutter/material.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../state/klenz_app_state.dart';

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  int _tab = 0; // 0 = Users, 1 = Claims, 2 = System
  bool _loading = true;
  String? _error;
  String _search = '';

  Map<String, dynamic> _overview = const {};
  List<Map<String, dynamic>> _users = const [];
  List<Map<String, dynamic>> _claims = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadAll();
    });
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = KlenzScope.of(context);
    try {
      final results = await Future.wait([
        state.getAdminOverview(),
        state.getAdminUsers(search: _search),
        state.getAdminClaims(),
      ]);
      if (!mounted) return;
      setState(() {
        _overview = results[0] as Map<String, dynamic>;
        _users = results[1] as List<Map<String, dynamic>>;
        _claims = results[2] as List<Map<String, dynamic>>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _confirmDeleteUser(Map<String, dynamic> u) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KlenzColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Delete user?', style: KlenzTheme.heading(20)),
        content: Text(
          'This will permanently delete ${u['full_name']} (${u['email']}) along with ${u['claim_count']} claim(s) and all uploaded documents.',
          style: KlenzTheme.body(13.5),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: KlenzColors.highText,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      await KlenzScope.of(context).deleteAdminUser(u['id'].toString());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: KlenzColors.ink,
          content: Text('Deleted ${u['email']}'),
        ),
      );
      _loadAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: KlenzColors.highText, content: Text('$e')),
      );
    }
  }

  Future<void> _confirmDeleteClaim(Map<String, dynamic> c) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KlenzColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Delete claim?', style: KlenzTheme.heading(20)),
        content: Text(
          'Remove ${c['hospital_name']} owned by ${c['owner_email']}?',
          style: KlenzTheme.body(13.5),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: KlenzColors.highText,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await KlenzScope.of(context).deleteAdminClaim(c['id'].toString());
    _loadAll();
  }

  @override
  Widget build(BuildContext context) {
    final ai = _overview['ai_provider'] as Map<String, dynamic>? ?? const {};

    return Scaffold(
      backgroundColor: KlenzColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 12, KlenzSpacing.side, 8),
              child: Row(
                children: [
                  KlenzCircleIconButton(
                    icon: Icons.chevron_left_rounded,
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Text(
                      'Admin panel',
                      textAlign: TextAlign.center,
                      style: KlenzTheme.heading(20),
                    ),
                  ),
                  KlenzCircleIconButton(
                    icon: Icons.refresh_rounded,
                    onPressed: _loadAll,
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: KlenzColors.blue))
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: KlenzCard(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('Admin access error', style: KlenzTheme.heading(18)),
                                  const SizedBox(height: 8),
                                  Text(_error!, textAlign: TextAlign.center, style: KlenzTheme.body(13)),
                                  const SizedBox(height: 16),
                                  KlenzButton(label: 'Retry', onPressed: _loadAll),
                                ],
                              ),
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadAll,
                          color: KlenzColors.blue,
                          child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 10, KlenzSpacing.side, 28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Dark ink KPI hero grid
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: KlenzColors.ink,
                                    borderRadius: BorderRadius.circular(KlenzRadii.hero),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: KlenzColors.lime,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'Live system',
                                          style: KlenzTheme.body(11, color: KlenzColors.ink, weight: FontWeight.w700),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      Row(
                                        children: [
                                          Expanded(child: _AdminKpi('Users', '${_overview['total_users'] ?? 0}')),
                                          Expanded(child: _AdminKpi('Claims', '${_overview['total_claims'] ?? 0}')),
                                          Expanded(child: _AdminKpi('Audits', '${_overview['total_audits'] ?? 0}')),
                                          Expanded(child: _AdminKpi('Issues', '${_overview['total_issues'] ?? 0}')),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Segmented pill tabs
                                Row(
                                  children: [
                                    _TabPill('Users (${_users.length})', _tab == 0, () => setState(() => _tab = 0)),
                                    const SizedBox(width: 8),
                                    _TabPill('Claims (${_claims.length})', _tab == 1, () => setState(() => _tab = 1)),
                                    const SizedBox(width: 8),
                                    _TabPill('System', _tab == 2, () => setState(() => _tab = 2)),
                                  ],
                                ),
                                const SizedBox(height: 16),

                                if (_tab == 0) ...[
                                  TextField(
                                    onChanged: (v) {
                                      _search = v;
                                      _loadAll();
                                    },
                                    decoration: const InputDecoration(
                                      hintText: 'Search users by name or email...',
                                      prefixIcon: Icon(Icons.search_rounded, color: KlenzColors.muted),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  if (_users.isEmpty)
                                    KlenzCard(child: Text('No users found.', style: KlenzTheme.body(13.5)))
                                  else
                                    ..._users.map(
                                      (u) => Padding(
                                        padding: const EdgeInsets.only(bottom: 10),
                                        child: KlenzCard(
                                          padding: const EdgeInsets.all(14),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 44,
                                                height: 44,
                                                decoration: BoxDecoration(
                                                  color: u['is_admin'] == true ? KlenzColors.lime : KlenzColors.soft,
                                                  shape: BoxShape.circle,
                                                ),
                                                alignment: Alignment.center,
                                                child: Text(
                                                  ((u['full_name']?.toString() ?? 'U').isNotEmpty
                                                          ? u['full_name'].toString()[0]
                                                          : 'U')
                                                      .toUpperCase(),
                                                  style: KlenzTheme.heading(16, color: KlenzColors.ink),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Flexible(
                                                          child: Text(
                                                            u['full_name']?.toString() ?? '',
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: KlenzTheme.body(14.5, color: KlenzColors.ink, weight: FontWeight.w700),
                                                          ),
                                                        ),
                                                        if (u['is_admin'] == true) ...[
                                                          const SizedBox(width: 6),
                                                          StatusChip.ready('Admin'),
                                                        ],
                                                      ],
                                                    ),
                                                    Text(
                                                      u['email']?.toString() ?? '',
                                                      style: KlenzTheme.body(12),
                                                    ),
                                                    Text(
                                                      '${u['claim_count']} claim(s) · ${u['audit_count']} audit(s)',
                                                      style: KlenzTheme.body(11.5, color: KlenzColors.blue, weight: FontWeight.w600),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (u['is_admin'] != true)
                                                IconButton(
                                                  tooltip: 'Delete user',
                                                  onPressed: () => _confirmDeleteUser(u),
                                                  icon: const Icon(Icons.delete_outline_rounded, color: KlenzColors.highText),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ] else if (_tab == 1) ...[
                                  if (_claims.isEmpty)
                                    KlenzCard(child: Text('No claims submitted yet.', style: KlenzTheme.body(13.5)))
                                  else
                                    ..._claims.map(
                                      (c) => Padding(
                                        padding: const EdgeInsets.only(bottom: 10),
                                        child: KlenzCard(
                                          padding: const EdgeInsets.all(14),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      c['hospital_name']?.toString() ?? '',
                                                      style: KlenzTheme.body(14.5, color: KlenzColors.ink, weight: FontWeight.w700),
                                                    ),
                                                    Text(
                                                      '${c['owner_email']} · ${c['document_count']} doc(s)',
                                                      style: KlenzTheme.body(12),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    StatusChip.fromClaimStatus(
                                                      c['status']?.toString() ?? 'draft',
                                                      issuesCount: (c['issues_count'] ?? 0) as int,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              IconButton(
                                                tooltip: 'Delete claim',
                                                onPressed: () => _confirmDeleteClaim(c),
                                                icon: const Icon(Icons.delete_outline_rounded, color: KlenzColors.highText),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ] else ...[
                                  KlenzCard(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('AI & Policy Knowledge Base', style: KlenzTheme.heading(17)),
                                        const SizedBox(height: 12),
                                        _SysRow('Active AI Provider', ai['active_provider']?.toString() ?? 'deterministic_local'),
                                        _SysRow('Groq Configured', ai['groq_configured'] == true ? 'Yes' : 'No'),
                                        _SysRow('Gemini Configured', ai['gemini_configured'] == true ? 'Yes' : 'No'),
                                        _SysRow('Pakistani Insurers Seeded', '${_overview['total_insurers'] ?? 0}'),
                                        _SysRow('Total Uploaded Docs', '${_overview['total_documents'] ?? 0}'),
                                        _SysRow('Total Claimed Volume', formatPkr((_overview['total_claimed_amount'] ?? 0).toDouble())),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminKpi extends StatelessWidget {
  final String label;
  final String value;
  const _AdminKpi(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: KlenzTheme.heading(24, color: Colors.white)),
        const SizedBox(height: 2),
        Text(label, style: KlenzTheme.body(11.5, color: Colors.white.withValues(alpha: 0.72))),
      ],
    );
  }
}

class _TabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _TabPill(this.label, this.selected, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? KlenzColors.blue : KlenzColors.white,
          borderRadius: BorderRadius.circular(KlenzRadii.pill),
          boxShadow: selected ? null : KlenzTheme.cardShadow,
        ),
        child: Text(
          label,
          style: KlenzTheme.body(
            12.5,
            color: selected ? Colors.white : KlenzColors.ink,
            weight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _SysRow extends StatelessWidget {
  final String label;
  final String value;
  const _SysRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: KlenzTheme.body(13)),
          Text(value, style: KlenzTheme.body(13, color: KlenzColors.ink, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}
