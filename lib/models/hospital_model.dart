import 'package:latlong2/latlong.dart';

class HospitalModel {
  final String id;
  final int osmId;
  final String osmType;
  final String name;
  final String facilityType; // hospital | clinic | medical_centre | doctor
  final double latitude;
  final double longitude;
  final String? address;
  final String? city;
  final String? phone;
  final String? website;
  final String? openingHours;
  final bool? emergency;
  final double distanceKm;
  final String insuranceNetworkStatus; // verified | unverified
  final List<String> verifiedProviders;
  final List<Map<String, dynamic>> verificationSources;
  final String dataSource;
  final String lastUpdated;

  const HospitalModel({
    required this.id,
    required this.osmId,
    required this.osmType,
    required this.name,
    required this.facilityType,
    required this.latitude,
    required this.longitude,
    this.address,
    this.city,
    this.phone,
    this.website,
    this.openingHours,
    this.emergency,
    required this.distanceKm,
    required this.insuranceNetworkStatus,
    required this.verifiedProviders,
    required this.verificationSources,
    required this.dataSource,
    required this.lastUpdated,
  });

  LatLng get latLng => LatLng(latitude, longitude);
  bool get isVerifiedNetwork => insuranceNetworkStatus == 'verified';

  String get facilityLabel => switch (facilityType) {
        'hospital' => 'Hospital',
        'medical_centre' => 'Medical Centre',
        'doctor' => 'Doctor',
        _ => 'Clinic',
      };

  String get formattedDistance {
    if (distanceKm < 1.0) {
      final m = (distanceKm * 1000).round();
      return '$m m';
    }
    return '${distanceKm.toStringAsFixed(1)} km';
  }

  String get displayPhone =>
      (phone != null && phone!.trim().isNotEmpty) ? phone! : 'Phone number not available';

  String get displayHours =>
      (openingHours != null && openingHours!.trim().isNotEmpty) ? openingHours! : 'Hours not listed';

  String get displayAddress =>
      (address != null && address!.trim().isNotEmpty)
          ? address!
          : (city != null && city!.trim().isNotEmpty ? city! : 'Address not listed');

  factory HospitalModel.fromJson(Map<String, dynamic> j) => HospitalModel(
        id: j['id']?.toString() ?? '',
        osmId: (j['osm_id'] as num?)?.toInt() ?? 0,
        osmType: j['osm_type']?.toString() ?? 'node',
        name: j['name']?.toString() ?? 'Unnamed Facility',
        facilityType: j['facility_type']?.toString() ?? 'clinic',
        latitude: (j['latitude'] as num?)?.toDouble() ?? 0.0,
        longitude: (j['longitude'] as num?)?.toDouble() ?? 0.0,
        address: j['address']?.toString(),
        city: j['city']?.toString(),
        phone: j['phone']?.toString(),
        website: j['website']?.toString(),
        openingHours: j['opening_hours']?.toString(),
        emergency: j['emergency'] as bool?,
        distanceKm: (j['distance_km'] as num?)?.toDouble() ?? 0.0,
        insuranceNetworkStatus: j['insurance_network_status']?.toString() ?? 'unverified',
        verifiedProviders: (j['verified_providers'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        verificationSources: (j['verification_sources'] as List?)
                ?.whereType<Map<String, dynamic>>()
                .toList() ??
            const [],
        dataSource: j['data_source']?.toString() ?? 'OpenStreetMap',
        lastUpdated: j['last_updated']?.toString() ?? '',
      );
}

class RouteResult {
  final double distanceKm;
  final int durationMinutes;
  final List<LatLng> polyline;
  final String attribution;

  const RouteResult({
    required this.distanceKm,
    required this.durationMinutes,
    required this.polyline,
    required this.attribution,
  });

  factory RouteResult.fromJson(Map<String, dynamic> j) {
    final pts = (j['polyline'] as List?)
            ?.whereType<List>()
            .where((p) => p.length >= 2)
            .map((p) => LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble()))
            .toList() ??
        const <LatLng>[];
    return RouteResult(
      distanceKm: (j['distance_km'] as num?)?.toDouble() ?? 0.0,
      durationMinutes: (j['duration_minutes'] as num?)?.toInt() ?? 1,
      polyline: pts,
      attribution: j['attribution']?.toString() ?? '© OpenStreetMap contributors / OSRM',
    );
  }
}

class HospitalSearchResponse {
  final List<HospitalModel> hospitals;
  final double originLat;
  final double originLon;
  final String? originLabel;
  final bool hasVerifiedNetworkData;
  final String networkMessage;

  const HospitalSearchResponse({
    required this.hospitals,
    required this.originLat,
    required this.originLon,
    this.originLabel,
    required this.hasVerifiedNetworkData,
    required this.networkMessage,
  });
}
