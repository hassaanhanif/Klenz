import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../core/theme/klenz_theme.dart';
import '../core/widgets/klenz_widgets.dart';
import '../models/hospital_model.dart';
import '../services/hospital_search_service.dart';
import '../state/klenz_app_state.dart';
import 'hospital_details_screen.dart';

class HospitalFinderScreen extends StatefulWidget {
  final bool selectionMode;
  final String? initialInsurer;

  const HospitalFinderScreen({
    super.key,
    this.selectionMode = false,
    this.initialInsurer,
  });

  @override
  State<HospitalFinderScreen> createState() => _HospitalFinderScreenState();
}

class _HospitalFinderScreenState extends State<HospitalFinderScreen> {
  final MapController _mapCtrl = MapController();
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;

  // Fallback default center only used when user denies location permission
  // so they can immediately search any city manually (never presented as user GPS).
  LatLng _origin = const LatLng(33.6844, 73.0479);
  bool _hasRealLocation = false;
  bool _showPermissionPrompt = false;
  String _locationLabel = 'Locating...';
  String? _locationWarning;

  double _radiusKm = 5.0;
  String _facilityFilter = 'all'; // all | hospitals | clinics | medical_centres | network
  String _insurerFilter = 'All Providers';
  bool _showList = false;

  bool _loading = true;
  bool _loadingRoute = false;
  String? _error;
  String _networkMessage = '';

  List<HospitalModel> _hospitals = [];
  HospitalModel? _selected;
  RouteResult? _activeRoute;

  static const _insurers = [
    'All Providers',
    'Jubilee Life',
    'Jubilee General',
    'EFU Life',
    'EFU General',
    'Adamjee',
    'IGI',
    'State Life',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialInsurer != null && widget.initialInsurer!.trim().isNotEmpty) {
      final matched = _insurers.firstWhere(
        (i) => widget.initialInsurer!.toLowerCase().contains(i.toLowerCase()),
        orElse: () => 'All Providers',
      );
      _insurerFilter = matched;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkInitialPermission();
    });
  }

  Future<void> _checkInitialPermission() async {
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied && !widget.selectionMode) {
        if (mounted) {
          setState(() {
            _showPermissionPrompt = true;
            _loading = false;
            _locationLabel = 'Location off';
          });
        }
        return;
      }
    } catch (_) {}
    if (mounted) await _resolveLocationAndFetch();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  HospitalSearchService get _service => HospitalSearchService(KlenzScope.of(context).api);

  Future<void> _resolveLocationAndFetch() async {
    setState(() {
      _loading = true;
      _error = null;
      _locationWarning = null;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _locationWarning = 'Location services disabled. Showing Islamabad — search any city manually.';
          _locationLabel = 'Islamabad (default)';
          _hasRealLocation = false;
        });
      } else {
        var perm = await Geolocator.checkPermission();
        if (perm == LocationPermission.denied) {
          perm = await Geolocator.requestPermission();
        }
        if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
          setState(() {
            _locationWarning = perm == LocationPermission.deniedForever
                ? 'Location permanently denied. Open Settings or search a city manually.'
                : 'Location permission denied. Search your city or area manually.';
            _locationLabel = 'Manual search';
            _hasRealLocation = false;
          });
        } else {
          final pos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.medium,
              timeLimit: Duration(seconds: 8),
            ),
          );
          _origin = LatLng(pos.latitude, pos.longitude);
          _hasRealLocation = true;
          final label = await _service.reverseGeocode(pos.latitude, pos.longitude);
          if (mounted) setState(() => _locationLabel = label);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _locationWarning = 'Could not get GPS fix. Search any city or area manually.';
          _locationLabel = 'Islamabad (default)';
          _hasRealLocation = false;
        });
      }
    }

    if (mounted) await _fetchNearby();
  }

  Future<void> _fetchNearby() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _service.fetchNearby(
        latitude: _origin.latitude,
        longitude: _origin.longitude,
        radiusKm: _radiusKm,
        facilityType: _facilityFilter,
        insurer: _insurerFilter,
      );
      if (!mounted) return;
      setState(() {
        _hospitals = res.hospitals;
        _networkMessage = res.networkMessage;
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

  void _onSearchChanged(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (val.trim().length >= 2) {
        _runSearch(val.trim());
      } else if (val.trim().isEmpty) {
        _fetchNearby();
      }
    });
  }

  Future<void> _runSearch(String query) async {
    setState(() {
      _loading = true;
      _error = null;
      _activeRoute = null;
    });
    try {
      final res = await _service.searchByQuery(
        query: query,
        insurer: _insurerFilter,
        radiusKm: _radiusKm,
      );
      if (!mounted) return;
      setState(() {
        _origin = LatLng(res.originLat, res.originLon);
        if (res.originLabel != null) _locationLabel = res.originLabel!;
        _hospitals = res.hospitals;
        _networkMessage = res.networkMessage;
        _selected = res.hospitals.isNotEmpty ? res.hospitals.first : null;
        _loading = false;
      });
      _mapCtrl.move(_origin, 13.0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _fetchDirections(HospitalModel h) async {
    setState(() {
      _loadingRoute = true;
      _selected = h;
      _showList = false;
    });
    try {
      final route = await _service.getDirections(
        originLat: _origin.latitude,
        originLon: _origin.longitude,
        destLat: h.latitude,
        destLon: h.longitude,
      );
      if (!mounted) return;
      setState(() {
        _activeRoute = route;
        _loadingRoute = false;
      });
      if (route.polyline.isNotEmpty) {
        _mapCtrl.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints([_origin, h.latLng, ...route.polyline]),
            padding: const EdgeInsets.all(48),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingRoute = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: KlenzColors.highText,
          content: Text('Routing failed: $e'),
        ),
      );
    }
  }

  Color _markerColor(HospitalModel h) {
    if (h.isVerifiedNetwork) return KlenzColors.lime;
    return switch (h.facilityType) {
      'hospital' => KlenzColors.blue,
      'medical_centre' => KlenzColors.ink,
      'doctor' => KlenzColors.blueLight,
      _ => const Color(0xFF009688),
    };
  }

  @override
  Widget build(BuildContext context) {
    const facChips = [
      ('all', 'All'),
      ('hospitals', 'Hospitals'),
      ('clinics', 'Clinics'),
      ('medical_centres', 'Medical Centres'),
      ('network', 'Network'),
    ];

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
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Find Healthcare', style: KlenzTheme.heading(20)),
                        Text(
                          _locationLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KlenzTheme.body(12, color: KlenzColors.muted),
                        ),
                      ],
                    ),
                  ),
                  KlenzCircleIconButton(
                    icon: _showList ? Icons.map_outlined : Icons.list_rounded,
                    tooltip: _showList ? 'Map view' : 'List view',
                    onPressed: () => setState(() => _showList = !_showList),
                  ),
                  const SizedBox(width: 8),
                  KlenzCircleIconButton(
                    icon: Icons.my_location_rounded,
                    tooltip: 'Refresh location',
                    onPressed: _resolveLocationAndFetch,
                  ),
                ],
              ),
            ),

            // Search bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: KlenzSpacing.side),
              child: TextField(
                controller: _searchCtrl,
                onChanged: _onSearchChanged,
                onSubmitted: (v) {
                  if (v.trim().length >= 2) _runSearch(v.trim());
                },
                decoration: InputDecoration(
                  hintText: 'Search hospital, city (Islamabad, Lahore, Karachi...)',
                  prefixIcon: const Icon(Icons.search_rounded, color: KlenzColors.blue),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            _fetchNearby();
                          },
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Facility type + radius + insurer chips
            SizedBox(
              height: 36,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: KlenzSpacing.side),
                scrollDirection: Axis.horizontal,
                itemCount: facChips.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  if (i < facChips.length) {
                    final (val, label) = facChips[i];
                    final sel = _facilityFilter == val;
                    return GestureDetector(
                      onTap: () {
                        setState(() => _facilityFilter = val);
                        _fetchNearby();
                      },
                      child: Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: sel ? KlenzColors.ink : KlenzColors.white,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          label,
                          style: KlenzTheme.body(12.5, color: sel ? Colors.white : KlenzColors.ink, weight: FontWeight.w600),
                        ),
                      ),
                    );
                  }
                  // Radius selector pill
                  return PopupMenuButton<double>(
                    onSelected: (r) {
                      setState(() => _radiusKm = r);
                      _fetchNearby();
                    },
                    itemBuilder: (_) => [5.0, 10.0, 20.0, 50.0]
                        .map((r) => PopupMenuItem(value: r, child: Text('${r.round()} km radius')))
                        .toList(),
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: KlenzColors.soft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${_radiusKm.round()} km ▾',
                        style: KlenzTheme.body(12, color: KlenzColors.blue, weight: FontWeight.w700),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),

            // Insurer filter row
            SizedBox(
              height: 32,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: KlenzSpacing.side),
                scrollDirection: Axis.horizontal,
                itemCount: _insurers.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final ins = _insurers[i];
                  final sel = _insurerFilter == ins;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _insurerFilter = ins);
                      _fetchNearby();
                    },
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      decoration: BoxDecoration(
                        color: sel ? KlenzColors.lime : KlenzColors.white,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        ins,
                        style: KlenzTheme.body(11.5, color: KlenzColors.ink, weight: FontWeight.w600),
                      ),
                    ),
                  );
                },
              ),
            ),

            if (_locationWarning != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 8, KlenzSpacing.side, 0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: KlenzColors.missingBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _locationWarning!,
                    style: KlenzTheme.body(11.5, color: KlenzColors.missingText, weight: FontWeight.w600),
                  ),
                ),
              ),

            if (_networkMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 6, KlenzSpacing.side, 0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: KlenzColors.soft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _networkMessage,
                    style: KlenzTheme.body(11.5, color: KlenzColors.ink, weight: FontWeight.w500),
                  ),
                ),
              ),

            const SizedBox(height: 10),

            // Map OR List OR First-time Permission Prompt body
            Expanded(
              child: _showPermissionPrompt
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: KlenzCard(
                          radius: 28,
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: const BoxDecoration(
                                  color: KlenzColors.lime,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.location_on_outlined,
                                  color: KlenzColors.ink,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                'Find hospitals near you.',
                                textAlign: TextAlign.center,
                                style: KlenzTheme.heading(22),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Allow location access to discover nearby hospitals and healthcare facilities.',
                                textAlign: TextAlign.center,
                                style: KlenzTheme.body(14),
                              ),
                              const SizedBox(height: 22),
                              KlenzButton(
                                label: 'Enable location',
                                variant: KlenzButtonVariant.blue,
                                onPressed: () {
                                  setState(() => _showPermissionPrompt = false);
                                  _resolveLocationAndFetch();
                                },
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _showPermissionPrompt = false;
                                    _locationLabel = 'Islamabad (default)';
                                  });
                                  _fetchNearby();
                                },
                                child: Text(
                                  'Search a city instead',
                                  style: KlenzTheme.body(13.5, color: KlenzColors.muted, weight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : _loading
                  ? const Center(child: CircularProgressIndicator(color: KlenzColors.blue))
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: KlenzCard(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.cloud_off_rounded, color: KlenzColors.highText, size: 36),
                                  const SizedBox(height: 10),
                                  Text('Could not load facilities', style: KlenzTheme.heading(18)),
                                  const SizedBox(height: 6),
                                  Text(_error!, textAlign: TextAlign.center, style: KlenzTheme.body(12.5)),
                                  const SizedBox(height: 14),
                                  KlenzButton(label: 'Retry', onPressed: _fetchNearby),
                                ],
                              ),
                            ),
                          ),
                        )
                      : _showList
                          ? _buildListView()
                          : _buildMapView(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapView() {
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapCtrl,
          options: MapOptions(
            initialCenter: _origin,
            initialZoom: 13.0,
            onTap: (_, _) => setState(() => _selected = null),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.klenz.klenz_app',
            ),
            if (_activeRoute != null && _activeRoute!.polyline.isNotEmpty)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: _activeRoute!.polyline,
                    color: KlenzColors.blue,
                    strokeWidth: 5,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                // User / Search origin marker
                Marker(
                  point: _origin,
                  width: 22,
                  height: 22,
                  child: Container(
                    decoration: BoxDecoration(
                      color: _hasRealLocation ? KlenzColors.blue : KlenzColors.ink,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                  ),
                ),
                // Hospital markers
                ..._hospitals.map(
                  (h) => Marker(
                    point: h.latLng,
                    width: _selected?.id == h.id ? 44 : 36,
                    height: _selected?.id == h.id ? 44 : 36,
                    child: GestureDetector(
                      onTap: () => setState(() => _selected = h),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _markerColor(h),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _selected?.id == h.id ? KlenzColors.ink : Colors.white,
                            width: _selected?.id == h.id ? 3 : 2,
                          ),
                        ),
                        child: Icon(
                          h.facilityType == 'hospital'
                              ? Icons.local_hospital_rounded
                              : Icons.medical_services_rounded,
                          color: h.isVerifiedNetwork ? KlenzColors.ink : Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),

        // Required OpenStreetMap attribution (always visible)
        Positioned(
          top: 8,
          right: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '© OpenStreetMap contributors',
              style: KlenzTheme.body(10, color: KlenzColors.ink, weight: FontWeight.w600),
            ),
          ),
        ),

        // Active OSRM route banner
        if (_activeRoute != null)
          Positioned(
            top: 8,
            left: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: KlenzColors.ink,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${_activeRoute!.distanceKm} km · ${_activeRoute!.durationMinutes} min drive',
                    style: KlenzTheme.body(12, color: KlenzColors.lime, weight: FontWeight.w700),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() => _activeRoute = null),
                    child: const Icon(Icons.close_rounded, color: Colors.white, size: 16),
                  ),
                ],
              ),
            ),
          ),

        // Floating selected hospital preview card
        if (_selected != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: _HospitalCard(
              hospital: _selected!,
              loadingRoute: _loadingRoute,
              selectionMode: widget.selectionMode,
              onSelect: () => Navigator.pop(context, _selected),
              onDirections: () => _fetchDirections(_selected!),
              onDetails: () async {
                final picked = await Navigator.push<HospitalModel>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HospitalDetailsScreen(
                      hospital: _selected!,
                      selectionMode: widget.selectionMode,
                      onDirections: () => _fetchDirections(_selected!),
                    ),
                  ),
                );
                if (picked != null && mounted) {
                  Navigator.pop(context, picked);
                }
              },
            ),
          ),
      ],
    );
  }

  Widget _buildListView() {
    if (_hospitals.isEmpty) {
      return Center(
        child: Text(
          'No healthcare facilities found within ${_radiusKm.round()} km.',
          style: KlenzTheme.body(14),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(KlenzSpacing.side, 4, KlenzSpacing.side, 24),
      itemCount: _hospitals.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final h = _hospitals[i];
        return _HospitalCard(
          hospital: h,
          loadingRoute: false,
          selectionMode: widget.selectionMode,
          onSelect: () => Navigator.pop(context, h),
          onDirections: () => _fetchDirections(h),
          onDetails: () async {
            final picked = await Navigator.push<HospitalModel>(
              context,
              MaterialPageRoute(
                builder: (_) => HospitalDetailsScreen(
                  hospital: h,
                  selectionMode: widget.selectionMode,
                  onDirections: () => _fetchDirections(h),
                ),
              ),
            );
            if (picked != null && mounted) {
              Navigator.pop(context, picked);
            }
          },
        );
      },
    );
  }
}

class _HospitalCard extends StatelessWidget {
  final HospitalModel hospital;
  final bool loadingRoute;
  final bool selectionMode;
  final VoidCallback onDirections;
  final VoidCallback onDetails;
  final VoidCallback onSelect;

  const _HospitalCard({
    required this.hospital,
    required this.loadingRoute,
    required this.selectionMode,
    required this.onDirections,
    required this.onDetails,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return KlenzCard(
      padding: const EdgeInsets.all(14),
      onTap: onDetails,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: hospital.isVerifiedNetwork ? KlenzColors.lime : KlenzColors.soft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  hospital.facilityType == 'hospital'
                      ? Icons.local_hospital_outlined
                      : Icons.medical_services_outlined,
                  color: hospital.isVerifiedNetwork ? KlenzColors.ink : KlenzColors.blue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hospital.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KlenzTheme.body(14.5, color: KlenzColors.ink, weight: FontWeight.w700),
                    ),
                    Text(
                      '${hospital.facilityLabel} · ${hospital.formattedDistance}',
                      style: KlenzTheme.body(12),
                    ),
                  ],
                ),
              ),
              if (hospital.isVerifiedNetwork)
                StatusChip.ready('Verified')
              else
                StatusChip.check(hospital.formattedDistance),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: KlenzButton(
                  label: loadingRoute ? 'Routing...' : 'Directions',
                  variant: KlenzButtonVariant.blue,
                  height: 40,
                  onPressed: loadingRoute ? null : onDirections,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: KlenzButton(
                  label: selectionMode ? 'Select' : 'Details',
                  variant: selectionMode ? KlenzButtonVariant.lime : KlenzButtonVariant.ink,
                  height: 40,
                  onPressed: selectionMode ? onSelect : onDetails,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
