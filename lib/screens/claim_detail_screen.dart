import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../models/klenz_models.dart';
import '../state/klenz_app_state.dart';
import 'audit_results_screen.dart';
import 'billing_screen.dart';
import 'new_claim_screen.dart';

class ClaimDetailScreen extends StatefulWidget {
  final String claimId;
  const ClaimDetailScreen({super.key, required this.claimId});

  @override
  State<ClaimDetailScreen> createState() => _ClaimDetailScreenState();
}

class _ClaimDetailScreenState extends State<ClaimDetailScreen> {
  List<ClaimDocumentRecord> _docs = [];
  List<AuditRunRecord> _audits = [];
  bool _loading = true;
  bool _uploading = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    // FIX: Always load InheritedNotifier state after first frame so it never throws/hangs!
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadDetails();
    });
  }

  Future<void> _loadDetails() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final state = KlenzScope.of(context);
    try {
      final results = await Future.wait([
        state.getClaimDocuments(widget.claimId),
        state.getClaimAudits(widget.claimId),
      ]);
      if (!mounted) return;
      setState(() {
        _docs = results[0] as List<ClaimDocumentRecord>;
        _audits = results[1] as List<AuditRunRecord>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _uploadDoc() async {
    const cats = [
      ('hospital_bill', 'Hospital Bill'),
      ('discharge_summary', 'Discharge Summary'),
      ('insurance_policy', 'Insurance Policy'),
      ('prescription', 'Prescription'),
      ('lab_report', 'Lab Report'),
      ('diagnostic_report', 'Diagnostic Report'),
      ('doctor_notes', 'Doctor Notes'),
      ('other', 'Other'),
    ];
    final cat = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: KlenzColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          children: [
            Text('Choose document type', style: KlenzTheme.heading(20)),
            const SizedBox(height: 10),
            ...cats.map(
              (c) => ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: Text(c.$2, style: KlenzTheme.body(14.5, color: KlenzColors.ink, weight: FontWeight.w600)),
                leading: const Icon(Icons.upload_file_rounded, color: KlenzColors.blue),
                onTap: () => Navigator.pop(ctx, c.$1),
              ),
            ),
          ],
        ),
      ),
    );
    if (cat == null) return;

    final picked = await FilePicker.pickFiles(
      type: FileType.any,
    );
    if (picked.isEmpty) return;
    final first = picked.first;
    final bytes = await first.readAsBytes();
    if (!mounted) return;

    setState(() => _uploading = true);
    try {
      await KlenzScope.of(context).uploadDocument(
        claimId: widget.claimId,
        filename: first.name,
        bytes: bytes,
        category: cat,
      );
      await _loadDetails();
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      if (msg.toLowerCase().contains('free limit reached') || msg.toLowerCase().contains('upgrade to klenz pro')) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Free scan limit reached'),
            content: Text(msg),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Later')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: KlenzColors.blue, foregroundColor: Colors.white),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const BillingScreen()));
                },
                child: const Text('Upgrade (PKR 200/mo)'),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: KlenzColors.highText, content: Text('Upload failed: $msg')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _confirmDelete(ClaimRecord claim) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KlenzColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Delete claim?', style: KlenzTheme.heading(20)),
        content: Text(
          'This removes ${claim.hospitalName}, all attached documents, and audit history.',
          style: KlenzTheme.body(14),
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
    await KlenzScope.of(context).deleteClaim(claim.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = KlenzScope.of(context);
    final claim = state.claims.cast<ClaimRecord?>().firstWhere(
          (c) => c?.id == widget.claimId,
          orElse: () => null,
        );

    if (claim == null) {
      return Scaffold(
        backgroundColor: KlenzColors.bg,
        appBar: AppBar(title: const Text('Claim')),
        body: Center(child: Text('Claim not found', style: KlenzTheme.body(14))),
      );
    }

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
                      'Claim details',
                      textAlign: TextAlign.center,
                      style: KlenzTheme.heading(19),
                    ),
                  ),
                  KlenzCircleIconButton(
                    icon: Icons.edit_outlined,
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => NewClaimScreen(existingClaim: claim)),
                      );
                      _loadDetails();
                    },
                  ),
                  const SizedBox(width: 8),
                  KlenzCircleIconButton(
                    icon: Icons.delete_outline_rounded,
                    iconColor: KlenzColors.highText,
                    onPressed: () => _confirmDelete(claim),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: KlenzColors.blue))
                  : _loadError != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: KlenzCard(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('Could not load claim', style: KlenzTheme.heading(18)),
                                  const SizedBox(height: 6),
                                  Text(_loadError!, textAlign: TextAlign.center, style: KlenzTheme.body(13)),
                                  const SizedBox(height: 16),
                                  KlenzButton(label: 'Retry', onPressed: _loadDetails),
                                ],
                              ),
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadDetails,
                          color: KlenzColors.blue,
                          child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 10, KlenzSpacing.side, 28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Dark ink hero claim card
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(22),
                                  decoration: BoxDecoration(
                                    color: KlenzColors.ink,
                                    borderRadius: BorderRadius.circular(KlenzRadii.hero),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              claim.hospitalName,
                                              style: KlenzTheme.heading(22, color: Colors.white),
                                            ),
                                          ),
                                          StatusChip.fromClaimStatus(
                                            claim.status,
                                            issuesCount: claim.issuesCount,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        '${claim.patientName} · ${claim.insuranceProvider}',
                                        style: KlenzTheme.body(13, color: Colors.white.withValues(alpha: 0.78)),
                                      ),
                                      const SizedBox(height: 18),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          _DarkMetric('Claimed', formatPkr(claim.claimedAmount)),
                                          _DarkMetric('Est. Approved', formatPkr(claim.approvedAmount)),
                                          _DarkMetric('Score', '${claim.readinessScore}'),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                KlenzButton(
                                  label: _audits.isEmpty ? 'Run AI audit' : 'Re-run AI audit',
                                  variant: KlenzButtonVariant.blue,
                                  trailingIcon: Icons.arrow_forward_rounded,
                                  onPressed: () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => AuditResultsScreen(
                                          claimId: claim.id,
                                          autoStartAudit: true,
                                        ),
                                      ),
                                    );
                                    _loadDetails();
                                  },
                                ),
                                const SizedBox(height: 24),

                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Documents (${_docs.length})', style: KlenzTheme.heading(18)),
                                    TextButton.icon(
                                      onPressed: _uploading ? null : _uploadDoc,
                                      icon: const Icon(Icons.add_rounded, color: KlenzColors.blue, size: 19),
                                      label: Text(
                                        _uploading ? 'Uploading...' : 'Add file',
                                        style: KlenzTheme.body(13.5, color: KlenzColors.blue, weight: FontWeight.w600),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                if (_docs.isEmpty)
                                  KlenzCard(
                                    child: Text(
                                      'No documents yet. Upload your bill, discharge summary, and policy to audit this claim.',
                                      style: KlenzTheme.body(13.5),
                                    ),
                                  )
                                else
                                  ..._docs.map(
                                    (d) => Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: KlenzCard(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                        onTap: () {
                                          showDialog(
                                            context: context,
                                            builder: (ctx) => AlertDialog(
                                              backgroundColor: KlenzColors.white,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                                              title: Text(d.filename, style: KlenzTheme.heading(16)),
                                              content: SingleChildScrollView(
                                                child: Text(
                                                  d.extractedPreview.isEmpty
                                                      ? 'No readable text extracted (${d.ocrEngineUsed}).'
                                                      : d.extractedPreview,
                                                  style: KlenzTheme.body(13),
                                                ),
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () => Navigator.pop(ctx),
                                                  child: const Text('Close'),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 42,
                                              height: 42,
                                              decoration: BoxDecoration(
                                                color: KlenzColors.soft,
                                                borderRadius: BorderRadius.circular(13),
                                              ),
                                              child: const Icon(Icons.description_outlined, color: KlenzColors.blue, size: 20),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    d.filename,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: KlenzTheme.body(14, color: KlenzColors.ink, weight: FontWeight.w600),
                                                  ),
                                                  Text(
                                                    '${d.category.replaceAll('_', ' ')} · ${d.sizeLabel}',
                                                    style: KlenzTheme.body(12),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline_rounded, color: KlenzColors.highText, size: 20),
                                              onPressed: () async {
                                                await state.deleteDocument(d.id);
                                                _loadDetails();
                                              },
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 20),

                                Text('Audit history (${_audits.length})', style: KlenzTheme.heading(18)),
                                const SizedBox(height: 10),
                                if (_audits.isEmpty)
                                  KlenzCard(
                                    child: Text('No audits run yet.', style: KlenzTheme.body(13.5)),
                                  )
                                else
                                  ..._audits.map(
                                    (a) => Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: KlenzCard(
                                        onTap: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => AuditResultsScreen(
                                              claimId: claim.id,
                                              existingAudit: a,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 42,
                                              height: 42,
                                              decoration: const BoxDecoration(
                                                color: KlenzColors.lime,
                                                shape: BoxShape.circle,
                                              ),
                                              alignment: Alignment.center,
                                              child: Text(
                                                'v${a.version}',
                                                style: KlenzTheme.heading(14, color: KlenzColors.ink),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Score ${a.readinessScore} · ${a.readinessLabel}',
                                                    style: KlenzTheme.body(14.5, color: KlenzColors.ink, weight: FontWeight.w600),
                                                  ),
                                                  Text(
                                                    '${a.criticalIssues.length} high · ${a.warnings.length} warning(s)',
                                                    style: KlenzTheme.body(12),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const Icon(Icons.chevron_right_rounded, color: KlenzColors.muted),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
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

class _DarkMetric extends StatelessWidget {
  final String label;
  final String value;
  const _DarkMetric(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: KlenzTheme.body(11.5, color: Colors.white.withValues(alpha: 0.65))),
        const SizedBox(height: 2),
        Text(value, style: KlenzTheme.heading(15, color: KlenzColors.lime)),
      ],
    );
  }
}
