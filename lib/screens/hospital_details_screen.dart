import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../models/hospital_model.dart';

class HospitalDetailsScreen extends StatelessWidget {
  final HospitalModel hospital;
  final VoidCallback onDirections;
  final bool selectionMode;

  const HospitalDetailsScreen({
    super.key,
    required this.hospital,
    required this.onDirections,
    this.selectionMode = false,
  });

  Future<void> _callPhone(BuildContext context, String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri(scheme: 'tel', path: clean);
    if (!await launchUrl(uri)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open dialer.')),
        );
      }
    }
  }

  Future<void> _openWebsite(BuildContext context, String url) async {
    final normalized = url.startsWith('http') ? url : 'https://$url';
    final uri = Uri.tryParse(normalized);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open website.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPhone = hospital.phone != null && hospital.phone!.trim().isNotEmpty;
    final hasWeb = hospital.website != null && hospital.website!.trim().isNotEmpty;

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
                      'Facility details',
                      textAlign: TextAlign.center,
                      style: KlenzTheme.heading(19),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 10, KlenzSpacing.side, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Mini OpenStreetMap preview
                    ClipRRect(
                      borderRadius: BorderRadius.circular(KlenzRadii.card),
                      child: SizedBox(
                        height: 190,
                        width: double.infinity,
                        child: Stack(
                          children: [
                            FlutterMap(
                              options: MapOptions(
                                initialCenter: hospital.latLng,
                                initialZoom: 15,
                                interactionOptions: const InteractionOptions(flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag),
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName: 'com.klenz.klenz_app',
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: hospital.latLng,
                                      width: 44,
                                      height: 44,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: hospital.isVerifiedNetwork ? KlenzColors.lime : KlenzColors.blue,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: KlenzColors.ink, width: 2.5),
                                        ),
                                        child: Icon(
                                          Icons.local_hospital_rounded,
                                          color: hospital.isVerifiedNetwork ? KlenzColors.ink : Colors.white,
                                          size: 22,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Positioned(
                              right: 8,
                              bottom: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '© OpenStreetMap contributors',
                                  style: KlenzTheme.body(9.5, color: KlenzColors.ink, weight: FontWeight.w500),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Title & chips
                    Text(hospital.name, style: KlenzTheme.heading(24)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        StatusChip.check(hospital.facilityLabel),
                        StatusChip.check('${hospital.formattedDistance} away'),
                        if (hospital.emergency == true) StatusChip.high('Emergency'),
                        if (hospital.isVerifiedNetwork)
                          StatusChip.ready('Verified Network Hospital')
                        else
                          StatusChip.missing('Network unverified'),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Info card
                    KlenzCard(
                      child: Column(
                        children: [
                          _InfoRow(Icons.location_on_outlined, 'Address', hospital.displayAddress),
                          const Divider(color: KlenzColors.divider, height: 22),
                          _InfoRow(Icons.phone_outlined, 'Phone', hospital.displayPhone),
                          const Divider(color: KlenzColors.divider, height: 22),
                          _InfoRow(Icons.schedule_outlined, 'Hours', hospital.displayHours),
                          const Divider(color: KlenzColors.divider, height: 22),
                          _InfoRow(
                            Icons.public_rounded,
                            'Website',
                            hasWeb ? hospital.website! : 'Website not listed',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Insurance Network Verification Card (strict honesty rule)
                    KlenzCard(
                      color: hospital.isVerifiedNetwork ? KlenzColors.readyBg : KlenzColors.white,
                      showShadow: !hospital.isVerifiedNetwork,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hospital.isVerifiedNetwork
                                ? 'Verified Network Hospital'
                                : 'Insurance network status not verified.',
                            style: KlenzTheme.body(
                              14.5,
                              color: hospital.isVerifiedNetwork ? KlenzColors.readyText : KlenzColors.ink,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            hospital.isVerifiedNetwork
                                ? 'Confirmed for: ${hospital.verifiedProviders.join(', ')}'
                                : 'OpenStreetMap does not verify insurer panel affiliation. Check your official insurer directory or upload a verified network list.',
                            style: KlenzTheme.body(12.5),
                          ),
                          if (hospital.verificationSources.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            ...hospital.verificationSources.map(
                              (s) => Text(
                                'Source: ${s['insurer']} (${s['network_status']}) ${s['source_url'] ?? ''}',
                                style: KlenzTheme.body(11.5, color: KlenzColors.blue, weight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Quick Action Buttons (Call / Website / Directions)
                    Row(
                      children: [
                        if (hasPhone)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: KlenzButton(
                                label: 'Call',
                                variant: KlenzButtonVariant.ink,
                                leadingIcon: Icons.call_outlined,
                                height: 48,
                                onPressed: () => _callPhone(context, hospital.phone!),
                              ),
                            ),
                          ),
                        if (hasWeb)
                          Expanded(
                            child: KlenzButton(
                              label: 'Website',
                              variant: KlenzButtonVariant.white,
                              leadingIcon: Icons.open_in_new_rounded,
                              height: 48,
                              onPressed: () => _openWebsite(context, hospital.website!),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // Sticky Bottom Actions
            Padding(
              padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 8, KlenzSpacing.side, 18),
              child: Row(
                children: [
                  Expanded(
                    child: KlenzButton(
                      label: 'Directions',
                      variant: KlenzButtonVariant.blue,
                      leadingIcon: Icons.directions_outlined,
                      height: 54,
                      onPressed: () {
                        Navigator.pop(context);
                        onDirections();
                      },
                    ),
                  ),
                  if (selectionMode) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: KlenzButton(
                        label: 'Use for claim',
                        variant: KlenzButtonVariant.lime,
                        height: 54,
                        onPressed: () => Navigator.pop(context, hospital),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: KlenzColors.blue, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: KlenzTheme.body(11.5, color: KlenzColors.muted)),
              const SizedBox(height: 2),
              Text(value, style: KlenzTheme.body(13.5, color: KlenzColors.ink, weight: FontWeight.w500)),
            ],
          ),
        ),
      ],
    );
  }
}
