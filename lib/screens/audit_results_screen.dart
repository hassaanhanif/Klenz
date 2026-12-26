import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../models/klenz_models.dart';
import '../state/klenz_app_state.dart';
import 'claim_detail_screen.dart';

class AuditResultsScreen extends StatefulWidget {
  final String claimId;
  final AuditRunRecord? existingAudit;
  final bool autoStartAudit;

  const AuditResultsScreen({
    super.key,
    required this.claimId,
    this.existingAudit,
    this.autoStartAudit = false,
  });

  @override
  State<AuditResultsScreen> createState() => _AuditResultsScreenState();
}

class _AuditResultsScreenState extends State<AuditResultsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progressCtrl;
  late final Animation<double> _progressAnim;

  AuditRunRecord? _audit;
  bool _running = false;
  bool _exporting = false;
  bool _startedOnce = false;
  String? _error;
  String _selectedFilter = 'All'; // All | High | Missing | Check

  static const _steps = [
    ('Docs scanned', 'Extracting bills & reports'),
    ('Policy matched', 'Finding plan wording & clauses'),
    ('Bills and dates check', 'Comparing across documents'),
    ('Report ready', 'Almost there'),
  ];

  @override
  void initState() {
    super.initState();
    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _progressAnim = CurvedAnimation(
      parent: _progressCtrl,
      curve: Curves.easeOutCubic,
    );
    _audit = widget.existingAudit;
    if (widget.autoStartAudit || _audit == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_startedOnce && mounted) {
          _startedOnce = true;
          _runAudit();
        }
      });
    }
  }

  @override
  void dispose() {
    _progressCtrl.dispose();
    super.dispose();
  }

  Future<void> _runAudit() async {
    if (_running) return;
    setState(() {
      _running = true;
      _error = null;
    });
    _progressCtrl.reset();

    // Start the real backend audit in parallel with a smooth, paced visual sequence
    final auditFuture = KlenzScope.of(context).startAudit(widget.claimId);

    // Phase 1: Docs scanned (0 -> 26%)
    _progressCtrl.animateTo(
      0.26,
      duration: const Duration(milliseconds: 950),
      curve: Curves.easeInOutCubic,
    );
    await Future.delayed(const Duration(milliseconds: 950));
    if (!mounted) return;

    // Phase 2: Policy matched (26 -> 52%)
    _progressCtrl.animateTo(
      0.52,
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeInOutCubic,
    );
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;

    // Phase 3: Bills and dates check (52 -> 80%)
    _progressCtrl.animateTo(
      0.80,
      duration: const Duration(milliseconds: 1050),
      curve: Curves.easeInOutCubic,
    );
    await Future.delayed(const Duration(milliseconds: 1050));
    if (!mounted) return;

    // Phase 4: Wait for real backend audit result while gliding to 95%
    _progressCtrl.animateTo(
      0.95,
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
    );

    try {
      final result = await auditFuture;
      if (!mounted) return;
      await _progressCtrl.animateTo(
        1.0,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
      // Let all 4 lime checkmarks sit visibly at 100% for a moment
      await Future.delayed(const Duration(milliseconds: 550));
      if (!mounted) return;
      setState(() {
        _audit = result;
        _running = false;
      });
    } catch (e) {
      if (!mounted) return;
      _progressCtrl.stop();
      setState(() {
        _error = e.toString();
        _running = false;
      });
    }
  }

  Future<void> _exportReport({required bool pdf}) async {
    final audit = _audit;
    if (audit == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await KlenzScope.of(context).downloadAuditReportBytes(
        audit.id,
        pdf: pdf,
      );
      final dir = await getApplicationDocumentsDirectory();
      final ext = pdf ? 'pdf' : 'json';
      final shortId = audit.claimId.length >= 8 ? audit.claimId.substring(0, 8) : audit.claimId;
      final file = File('${dir.path}/klenz_audit_${shortId}_v${audit.version}.$ext');
      await file.writeAsBytes(bytes);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: KlenzColors.ink,
          content: Text('Saved ${ext.toUpperCase()} report to ${file.path}'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: KlenzColors.highText,
          content: Text('Export failed: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _bucketFor(AuditFindingRecord f) {
    if (f.category == 'missing_document' || f.category == 'policy_not_available') return 'Missing';
    if (f.severity == 'critical') return 'High';
    return 'Check';
  }

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (_running) {
      child = KeyedSubtree(key: const ValueKey('running'), child: _buildAuditRunningScreen());
    } else if (_error != null) {
      child = KeyedSubtree(key: const ValueKey('error'), child: _buildErrorScreen());
    } else if (_audit == null) {
      child = Scaffold(
        key: const ValueKey('empty'),
        backgroundColor: KlenzColors.bg,
        body: Center(
          child: KlenzButton(label: 'Run audit', fullWidth: false, onPressed: _runAudit),
        ),
      );
    } else {
      child = KeyedSubtree(key: const ValueKey('report'), child: _buildAuditReportScreen(_audit!));
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: child,
    );
  }

  /// Screen 2: Full-Blue AUDIT RUNNING Screen matching Gen Z reference
  Widget _buildAuditRunningScreen() {
    final shortClaim = widget.claimId.length >= 6
        ? 'Claim #${widget.claimId.substring(0, 6).toUpperCase()}'
        : 'Claim';

    return Scaffold(
      backgroundColor: KlenzColors.blue,
      body: Stack(
        children: [
          // 2 faint lighter-blue decorative circles
          Positioned(
            top: 120,
            left: -70,
            child: Container(
              width: 210,
              height: 210,
              decoration: const BoxDecoration(
                color: KlenzColors.blueLight,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: 180,
            right: -60,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                color: KlenzColors.blueLight.withValues(alpha: 0.65),
                shape: BoxShape.circle,
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: KlenzSpacing.side, vertical: 14),
              child: Column(
                children: [
                  // Top bar: translucent close + lime claim chip
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      KlenzCircleIconButton(
                        icon: Icons.close_rounded,
                        bgColor: Colors.white.withValues(alpha: 0.2),
                        iconColor: Colors.white,
                        onPressed: () => Navigator.pop(context),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: KlenzColors.lime,
                          borderRadius: BorderRadius.circular(KlenzRadii.pill),
                        ),
                        child: Text(
                          shortClaim,
                          style: KlenzTheme.body(12, color: KlenzColors.ink, weight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // Smooth 216px Progress Ring & Steps driven by AnimationController
                  AnimatedBuilder(
                    animation: _progressAnim,
                    builder: (context, _) {
                      final p = _progressAnim.value.clamp(0.0, 1.0);
                      final pct = (p * 100).round();
                      final activeStep = (p * _steps.length).floor().clamp(0, _steps.length - 1);
                      return Column(
                        children: [
                          ScoreRing(
                            progress: p,
                            centerText: '$pct%',
                            subText: p >= 1.0 ? 'done' : 'scanning',
                            size: 216,
                            strokeWidth: 14,
                            fontSize: 54,
                            trackColor: Colors.white.withValues(alpha: 0.24),
                            arcColor: KlenzColors.lime,
                            textColor: Colors.white,
                          ),
                          const SizedBox(height: 28),
                          Text(
                            'Reading your claim',
                            style: KlenzTheme.heading(26, color: Colors.white),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Hang tight, analyzing documents & policy clauses',
                            textAlign: TextAlign.center,
                            style: KlenzTheme.body(13.5, color: Colors.white.withValues(alpha: 0.8)),
                          ),
                          const SizedBox(height: 26),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: KlenzColors.white,
                              borderRadius: BorderRadius.circular(28),
                            ),
                            child: Column(
                              children: List.generate(_steps.length, (i) {
                                final done = p >= 1.0 || i < activeStep;
                                final active = p < 1.0 && i == activeStep;
                                return Padding(
                                  padding: EdgeInsets.only(bottom: i == _steps.length - 1 ? 0 : 14),
                                  child: Row(
                                    children: [
                                      _StepDot(done: done, active: active),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _steps[i].$1,
                                              style: KlenzTheme.body(
                                                14.5,
                                                color: (done || active) ? KlenzColors.ink : KlenzColors.muted,
                                                weight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              _steps[i].$2,
                                              style: KlenzTheme.body(12, color: KlenzColors.muted),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const Spacer(),
                  Text(
                    'Pre-check only. Not an insurer decision.',
                    style: KlenzTheme.body(12, color: Colors.white.withValues(alpha: 0.78)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorScreen() {
    final isMissingDocs = (_error ?? '').toLowerCase().contains('not ready for auditing') ||
        (_error ?? '').toLowerCase().contains('upload at least one');

    return Scaffold(
      backgroundColor: KlenzColors.bg,
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: KlenzCircleIconButton(
            icon: Icons.arrow_back_rounded,
            onPressed: () => Navigator.pop(context),
          ),
        ),
        title: const Text('Audit report'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(KlenzSpacing.side),
          child: Center(
            child: KlenzCard(
              radius: 28,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: isMissingDocs ? KlenzColors.missingBg : KlenzColors.highBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isMissingDocs ? Icons.upload_file_rounded : Icons.error_outline_rounded,
                      color: isMissingDocs ? KlenzColors.missingText : KlenzColors.highText,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isMissingDocs ? 'Documents needed first' : 'Audit could not complete',
                    textAlign: TextAlign.center,
                    style: KlenzTheme.heading(20),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: KlenzTheme.body(13.5),
                  ),
                  const SizedBox(height: 22),
                  KlenzButton(
                    label: isMissingDocs ? 'Upload documents' : 'Retry audit',
                    variant: isMissingDocs ? KlenzButtonVariant.lime : KlenzButtonVariant.blue,
                    onPressed: () {
                      if (isMissingDocs) {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ClaimDetailScreen(claimId: widget.claimId),
                          ),
                        );
                      } else {
                        _runAudit();
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Screen 3: AUDIT RESULTS Screen matching Gen Z reference
  Widget _buildAuditReportScreen(AuditRunRecord a) {
    final allIssues = [...a.criticalIssues, ...a.warnings];
    final highCount = allIssues.where((f) => _bucketFor(f) == 'High').length;
    final missingCount = allIssues.where((f) => _bucketFor(f) == 'Missing').length;
    final checkCount = allIssues.where((f) => _bucketFor(f) == 'Check').length;

    final filtered = _selectedFilter == 'All'
        ? allIssues
        : allIssues.where((f) => _bucketFor(f) == _selectedFilter).toList();

    final fixCount = allIssues.length;
    final heroTitle = a.readinessScore >= 85
        ? 'Looking claim-ready'
        : (a.readinessScore >= 60 ? 'Almost claim-ready' : 'Needs fixes first');

    return Scaffold(
      backgroundColor: KlenzColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Header: circular back + title + circular share/json button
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
                      'Audit report',
                      textAlign: TextAlign.center,
                      style: KlenzTheme.heading(19),
                    ),
                  ),
                  KlenzCircleIconButton(
                    icon: Icons.ios_share_rounded,
                    tooltip: 'Export JSON',
                    onPressed: () => _exportReport(pdf: false),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 10, KlenzSpacing.side, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Dark ink score card (radius 32)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: KlenzColors.ink,
                        borderRadius: BorderRadius.circular(KlenzRadii.hero),
                      ),
                      child: Row(
                        children: [
                          ScoreRing(
                            progress: a.readinessScore / 100.0,
                            centerText: '${a.readinessScore}',
                            size: 86,
                            strokeWidth: 9,
                            fontSize: 28,
                            trackColor: Colors.white.withValues(alpha: 0.16),
                            arcColor: KlenzColors.lime,
                            textColor: Colors.white,
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  heroTitle,
                                  style: KlenzTheme.heading(20, color: Colors.white, height: 1.15),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  fixCount == 0
                                      ? 'All checks passed cleanly'
                                      : '$fixCount thing${fixCount == 1 ? '' : 's'} to fix first',
                                  style: KlenzTheme.body(13, color: Colors.white.withValues(alpha: 0.78)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Filter chips row: All / High / Missing / Check
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _FilterPill(
                            label: 'All ${allIssues.length}',
                            selected: _selectedFilter == 'All',
                            onTap: () => setState(() => _selectedFilter = 'All'),
                          ),
                          const SizedBox(width: 8),
                          _FilterPill(
                            label: 'High $highCount',
                            selected: _selectedFilter == 'High',
                            onTap: () => setState(() => _selectedFilter = 'High'),
                          ),
                          const SizedBox(width: 8),
                          _FilterPill(
                            label: 'Missing $missingCount',
                            selected: _selectedFilter == 'Missing',
                            onTap: () => setState(() => _selectedFilter = 'Missing'),
                          ),
                          const SizedBox(width: 8),
                          _FilterPill(
                            label: 'Check $checkCount',
                            selected: _selectedFilter == 'Check',
                            onTap: () => setState(() => _selectedFilter = 'Check'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Policy verification transparency badge
                    if (a.policyVerificationStatus == 'policy_mismatch' ||
                        a.policyVerificationStatus == 'unverified_policy_missing')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: a.policyVerificationStatus == 'policy_mismatch'
                                ? KlenzColors.highBg
                                : KlenzColors.missingBg,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            'Policy status: ${a.policyVerificationStatus.replaceAll('_', ' ')}',
                            style: KlenzTheme.body(
                              12.5,
                              color: a.policyVerificationStatus == 'policy_mismatch'
                                  ? KlenzColors.highText
                                  : KlenzColors.missingText,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),

                    // Finding cards
                    if (filtered.isEmpty)
                      KlenzCard(
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: KlenzColors.readyBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.check_rounded, color: KlenzColors.readyText),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'No items in this filter.',
                                style: KlenzTheme.body(14, color: KlenzColors.ink, weight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ...filtered.map(
                        (f) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _FindingCard(
                            finding: f,
                            bucket: _bucketFor(f),
                          ),
                        ),
                      ),

                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        'AI pre-check. Not an official insurance decision.',
                        textAlign: TextAlign.center,
                        style: KlenzTheme.body(12, color: KlenzColors.muted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Sticky bottom row: blue full-width pill + lime circular PDF button
            Container(
              padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 12, KlenzSpacing.side, 18),
              decoration: const BoxDecoration(
                color: KlenzColors.bg,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: KlenzButton(
                      label: 'Fix and re-run audit',
                      variant: KlenzButtonVariant.blue,
                      height: 56,
                      onPressed: _runAudit,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Material(
                    color: KlenzColors.lime,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: _exporting ? null : () => _exportReport(pdf: true),
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: _exporting
                            ? const Padding(
                                padding: EdgeInsets.all(16),
                                child: CircularProgressIndicator(strokeWidth: 2.4, color: KlenzColors.ink),
                              )
                            : const Tooltip(
                                message: 'Export PDF',
                                child: Icon(Icons.download_rounded, color: KlenzColors.ink, size: 24),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  final bool done;
  final bool active;
  const _StepDot({required this.done, required this.active});

  @override
  Widget build(BuildContext context) {
    final Widget badge;
    if (done) {
      badge = Container(
        key: const ValueKey('done'),
        width: 28,
        height: 28,
        decoration: const BoxDecoration(color: KlenzColors.lime, shape: BoxShape.circle),
        child: const Icon(Icons.check_rounded, color: KlenzColors.ink, size: 17),
      );
    } else if (active) {
      badge = Container(
        key: const ValueKey('active'),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: KlenzColors.soft,
          shape: BoxShape.circle,
          border: Border.all(color: KlenzColors.blue, width: 2),
        ),
        alignment: Alignment.center,
        child: Container(
          width: 10,
          height: 10,
          decoration: const BoxDecoration(color: KlenzColors.blue, shape: BoxShape.circle),
        ),
      );
    } else {
      badge = Container(
        key: const ValueKey('pending'),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: Colors.transparent,
          shape: BoxShape.circle,
          border: Border.all(color: KlenzColors.dashedBorder, width: 1.8),
        ),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
        child: child,
      ),
      child: badge,
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterPill({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? KlenzColors.ink : KlenzColors.white,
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

class _FindingCard extends StatelessWidget {
  final AuditFindingRecord finding;
  final String bucket;
  const _FindingCard({required this.finding, required this.bucket});

  @override
  Widget build(BuildContext context) {
    final (icon, bg, fg, chip) = switch (bucket) {
      'High' => (Icons.warning_amber_rounded, KlenzColors.highBg, KlenzColors.highText, StatusChip.high()),
      'Missing' => (Icons.description_outlined, KlenzColors.missingBg, KlenzColors.missingText, StatusChip.missing()),
      _ => (Icons.calendar_today_outlined, KlenzColors.checkBg, KlenzColors.checkText, StatusChip.check()),
    };

    return KlenzCard(
      radius: KlenzRadii.card,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: fg, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  finding.title,
                  style: KlenzTheme.body(14.5, color: KlenzColors.ink, weight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              chip,
            ],
          ),
          const SizedBox(height: 10),
          Text(
            finding.explanation,
            style: KlenzTheme.body(13, color: KlenzColors.muted, height: 1.4),
          ),
          if (finding.policyClause.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: KlenzColors.soft,
                borderRadius: BorderRadius.circular(KlenzRadii.pill),
              ),
              child: Text(
                finding.policyClause,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KlenzTheme.body(11.5, color: KlenzColors.blue, weight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
