import '../models/hospital_model.dart';
import 'api_client.dart';

class HospitalSearchService {
  final KlenzApiClient api;
  HospitalSearchService(this.api);

  Future<HospitalSearchResponse> fetchNearby({
    required double latitude,
    required double longitude,
    double radiusKm = 5.0,
    String facilityType = 'all',
    String insurer = 'All Providers',
  }) async {
    final qs = <String, String>{
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
      'radius': radiusKm.toString(),
      'facility_type': facilityType,
      if (insurer != 'All Providers') 'insurer': insurer,
    };
    final queryStr = Uri(queryParameters: qs).query;
    final data = await api.get('/hospitals/nearby?$queryStr') as Map<String, dynamic>;
    final meta = data['network_meta'] as Map<String, dynamic>? ?? const {};
    final list = (data['hospitals'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .map(HospitalModel.fromJson)
            .toList() ??
        const [];
    return HospitalSearchResponse(
      hospitals: list,
      originLat: latitude,
      originLon: longitude,
      hasVerifiedNetworkData: meta['has_verified_network_data'] == true,
      networkMessage: meta['message']?.toString() ?? '',
    );
  }

  Future<HospitalSearchResponse> searchByQuery({
    required String query,
    String insurer = 'All Providers',
    double radiusKm = 10.0,
  }) async {
    final qs = <String, String>{
      'query': query.trim(),
      'radius': radiusKm.toString(),
      if (insurer != 'All Providers') 'insurer': insurer,
    };
    final queryStr = Uri(queryParameters: qs).query;
    final data = await api.get('/hospitals/search?$queryStr') as Map<String, dynamic>;
    final meta = data['network_meta'] as Map<String, dynamic>? ?? const {};
    final origin = data['origin'] as Map<String, dynamic>?;
    final list = (data['hospitals'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .map(HospitalModel.fromJson)
            .toList() ??
        const [];
    return HospitalSearchResponse(
      hospitals: list,
      originLat: (origin?['latitude'] as num?)?.toDouble() ?? 33.6844,
      originLon: (origin?['longitude'] as num?)?.toDouble() ?? 73.0479,
      originLabel: origin?['label']?.toString(),
      hasVerifiedNetworkData: meta['has_verified_network_data'] == true,
      networkMessage: meta['message']?.toString() ?? '',
    );
  }

  Future<RouteResult> getDirections({
    required double originLat,
    required double originLon,
    required double destLat,
    required double destLon,
  }) async {
    final qs = Uri(queryParameters: {
      'origin_latitude': originLat.toString(),
      'origin_longitude': originLon.toString(),
      'dest_latitude': destLat.toString(),
      'dest_longitude': destLon.toString(),
    }).query;
    final data = await api.get('/hospitals/directions?$qs') as Map<String, dynamic>;
    return RouteResult.fromJson(data);
  }

  Future<String> reverseGeocode(double lat, double lon) async {
    try {
      final data = await api.get(
        '/hospitals/reverse-geocode?latitude=$lat&longitude=$lon',
      ) as Map<String, dynamic>;
      final suburb = data['suburb']?.toString() ?? '';
      final city = data['city']?.toString() ?? '';
      if (suburb.isNotEmpty && city.isNotEmpty) return '$suburb, $city';
      if (city.isNotEmpty) return city;
      return data['display_name']?.toString() ?? 'Current location';
    } catch (_) {
      return 'Current location';
    }
  }
}
