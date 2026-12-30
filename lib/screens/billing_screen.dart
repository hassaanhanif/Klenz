import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../state/klenz_app_state.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  bool _loading = true;
  bool _processing = false;
  String? _error;
  String? _pendingTracker;

  Map<String, dynamic> _status = const {};
  List<Map<String, dynamic>> _history = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadBilling();
    });
  }

  Future<void> _loadBilling() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = KlenzScope.of(context);
    try {
      final results = await Future.wait([
        state.getBillingStatus(),
        state.getBillingHistory(),
      ]);
      if (!mounted) return;
      setState(() {
        _status = results[0] as Map<String, dynamic>;
        _history = results[1] as List<Map<String, dynamic>>;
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

  Future<void> _startSafepayCheckout() async {
    setState(() => _processing = true);
    final state = KlenzScope.of(context);
    try {
      final res = await state.createSafepayCheckout();
      final url = res['checkout_url']?.toString() ?? '';
      final tracker = res['tracker_token']?.toString() ?? '';
      if (!mounted) return;
      setState(() => _pendingTracker = tracker);
      final uri = Uri.tryParse(url);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Complete payment in Safepay, then tap "Verify payment".'),
        ),
      );
      _loadBilling();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: KlenzColors.highText, content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _verifyPending() async {
    final tracker = _pendingTracker ??
        (_history.isNotEmpty && _history.first['status'] == 'pending'
            ? _history.first['tracker_token']?.toString()
            : null);
    if (tracker == null || tracker.isEmpty) return;

    setState(() => _processing = true);
    try {
      final res = await KlenzScope.of(context).verifySafepayPayment(tracker);
      if (!mounted) return;
      final ok = res['verified'] == true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: ok ? KlenzColors.readyText : KlenzColors.ink,
          content: Text(
            ok
                ? 'Payment verified! KLENZ Pro is now active.'
                : (res['message']?.toString() ?? 'Payment not confirmed yet.'),
          ),
        ),
      );
      if (ok) _pendingTracker = null;
      _loadBilling();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: KlenzColors.highText, content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPro = _status['is_pro_active'] == true;
    final used = (_status['scans_used'] as num?)?.toInt() ?? 0;
    final limit = (_status['scans_limit'] as num?)?.toInt() ?? 5;
    final price = (_status['price_pkr'] as num?)?.toInt() ?? 200;
    final configured = _status['safepay_configured'] == true;
    final setupNote = _status['setup_note']?.toString() ?? '';
    final hasPending = _pendingTracker != null ||
        _history.any((h) => h['status'] == 'pending');

    return Scaffold(
      backgroundColor: KlenzColors.bg,
      body: SafeArea(
        child: Column(
          children: [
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
                      'Plan & billing',
                      textAlign: TextAlign.center,
                      style: KlenzTheme.heading(20),
                    ),
                  ),
                  KlenzCircleIconButton(
                    icon: Icons.refresh_rounded,
                    onPressed: _loadBilling,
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
                                  Text('Could not load billing', style: KlenzTheme.heading(18)),
                                  const SizedBox(height: 8),
                                  Text(_error!, textAlign: TextAlign.center, style: KlenzTheme.body(13)),
                                  const SizedBox(height: 14),
                                  KlenzButton(label: 'Retry', onPressed: _loadBilling),
                                ],
                              ),
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadBilling,
                          color: KlenzColors.blue,
                          child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 10, KlenzSpacing.side, 28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Current plan hero card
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
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: isPro ? KlenzColors.lime : KlenzColors.soft,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          isPro ? 'KLENZ Pro' : 'Free plan',
                                          style: KlenzTheme.body(11.5, color: KlenzColors.ink, weight: FontWeight.w700),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      Text(
                                        isPro ? 'Unlimited scans active' : '$used / $limit free scans used',
                                        style: KlenzTheme.heading(24, color: Colors.white),
                                      ),
                                      const SizedBox(height: 8),
                                      if (!isPro) ...[
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(999),
                                          child: LinearProgressIndicator(
                                            value: (used / (limit == 0 ? 1 : limit)).clamp(0.0, 1.0),
                                            minHeight: 8,
                                            backgroundColor: Colors.white.withValues(alpha: 0.16),
                                            color: used >= limit ? KlenzColors.highBg : KlenzColors.lime,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          used >= limit
                                              ? 'Free quota reached. Upgrade to continue scanning documents.'
                                              : '${limit - used} free document scan(s) remaining.',
                                          style: KlenzTheme.body(12.5, color: Colors.white.withValues(alpha: 0.78)),
                                        ),
                                      ] else
                                        Text(
                                          'Enjoy unlimited AI claim document scans & PDF/JSON reports.',
                                          style: KlenzTheme.body(12.5, color: Colors.white.withValues(alpha: 0.78)),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 18),

                                // Pro Pricing Card
                                KlenzCard(
                                  radius: 26,
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('KLENZ Pro', style: KlenzTheme.heading(20)),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: KlenzColors.lime,
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              'PKR $price / mo',
                                              style: KlenzTheme.body(12.5, color: KlenzColors.ink, weight: FontWeight.w700),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      const _BenefitRow('Unlimited medical document scans'),
                                      const _BenefitRow('Full Groq AI & Policy RAG audit reports'),
                                      const _BenefitRow('PDF & JSON export on every audit version'),
                                      const _BenefitRow('Secure checkout powered by Safepay'),
                                      const SizedBox(height: 16),
                                      KlenzButton(
                                        label: isPro
                                            ? 'Extend Pro (PKR $price)'
                                            : 'Subscribe with Safepay',
                                        variant: KlenzButtonVariant.blue,
                                        isLoading: _processing,
                                        onPressed: _startSafepayCheckout,
                                      ),
                                      if (hasPending) ...[
                                        const SizedBox(height: 10),
                                        KlenzButton(
                                          label: "I've paid — Verify payment",
                                          variant: KlenzButtonVariant.lime,
                                          isLoading: _processing,
                                          onPressed: _verifyPending,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),

                                if (!configured && setupNote.isNotEmpty) ...[
                                  const SizedBox(height: 14),
                                  KlenzCard(
                                    color: KlenzColors.missingBg,
                                    showShadow: false,
                                    child: Text(
                                      setupNote,
                                      style: KlenzTheme.body(12.5, color: KlenzColors.missingText, weight: FontWeight.w500),
                                    ),
                                  ),
                                ],

                                const SizedBox(height: 22),
                                Text('Payment history', style: KlenzTheme.heading(18)),
                                const SizedBox(height: 10),
                                if (_history.isEmpty)
                                  KlenzCard(
                                    child: Text('No payments yet.', style: KlenzTheme.body(13.5)),
                                  )
                                else
                                  ..._history.map(
                                    (p) => Padding(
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
                                                    p['order_id']?.toString() ?? '',
                                                    style: KlenzTheme.body(14, color: KlenzColors.ink, weight: FontWeight.w600),
                                                  ),
                                                  Text(
                                                    'PKR ${p['amount_pkr']} · ${p['provider']}',
                                                    style: KlenzTheme.body(12),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            p['status'] == 'paid'
                                                ? StatusChip.ready('Paid')
                                                : StatusChip.missing(p['status']?.toString() ?? 'pending'),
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

class _BenefitRow extends StatelessWidget {
  final String text;
  const _BenefitRow(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: KlenzColors.blue, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: KlenzTheme.body(13, color: KlenzColors.ink))),
        ],
      ),
    );
  }
}
