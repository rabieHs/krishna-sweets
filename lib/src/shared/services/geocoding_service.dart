import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart' as os_geo;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../core/logging/app_logger.dart';

class GeoCoords {
  const GeoCoords(this.lat, this.lng);
  final double lat;
  final double lng;
}

/// Krishna Sweets store — fixed reference point used for Home Delivery
/// distance calculations. 193 Rue du Faubourg Saint-Denis, 75010 Paris.
const storeCoords = GeoCoords(48.8745205, 2.3528665);

/// One suggestion from the BAN autocomplete.
class AddressSuggestion {
  AddressSuggestion({
    required this.label,
    required this.street,
    required this.city,
    required this.postcode,
    required this.coords,
  });

  /// Human-readable label, e.g. "193 Rue du Faubourg Saint-Denis 75010 Paris"
  final String label;
  final String street;
  final String city;
  final String postcode;
  final GeoCoords coords;
}

/// Resolves a French postal address into lat/lng. Strategy:
///   1. Try the French government's BAN API (api-adresse.data.gouv.fr) —
///      free, no key, no rate limit, France-only by design, very forgiving
///      with typos / abbreviations / partial inputs.
///   2. If BAN is unreachable (offline, server down), fall back to the
///      OS-level geocoder (CLGeocoder on iOS, Geocoder on Android).
/// Returns null only when *both* paths fail.
class GeocodingService {
  /// Autocomplete-style search — used by the address form to suggest
  /// matches as the user types. Returns up to [limit] suggestions, ranked
  /// by BAN's relevance score. Empty list when nothing matches or on
  /// network failure (the caller treats both the same).
  Future<List<AddressSuggestion>> suggest(
    String query, {
    int limit = 5,
  }) async {
    final q = query.trim();
    // BAN expects at least 3 chars; shorter queries return noise.
    if (q.length < 3) return const [];

    final uri = Uri.https(
      'api-adresse.data.gouv.fr',
      '/search/',
      {
        'q': q,
        'limit': '$limit',
        'autocomplete': '1',
      },
    );

    try {
      final res = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return const [];
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final features = (data['features'] as List?) ?? const [];
      final out = <AddressSuggestion>[];
      for (final f in features) {
        final feat = f as Map<String, dynamic>;
        final geom = feat['geometry'] as Map<String, dynamic>?;
        final coords = geom?['coordinates'] as List?;
        final props = feat['properties'] as Map<String, dynamic>?;
        if (coords == null || coords.length < 2 || props == null) continue;

        final lng = (coords[0] as num).toDouble();
        final lat = (coords[1] as num).toDouble();
        final type = props['type'] as String? ?? '';
        final houseNumber = props['housenumber'] as String? ?? '';
        final name = props['name'] as String? ?? '';
        final city = props['city'] as String? ?? '';
        final postcode = props['postcode'] as String? ?? '';
        final label = props['label'] as String? ?? name;

        // Build a clean street string. For housenumber rows BAN's `name`
        // already includes the number (e.g. "193 Rue du Faubourg Saint-
        // Denis"); for street-only rows we just take `name`.
        final street = name.isNotEmpty
            ? name
            : (houseNumber.isNotEmpty ? '$houseNumber ' : '');

        out.add(AddressSuggestion(
          label: label,
          street: street,
          city: city,
          postcode: postcode,
          coords: GeoCoords(lat, lng),
        ));
        // Belt-and-suspenders: filter out city/locality results, BAN
        // sometimes still returns them despite the type filter.
        if (type == 'municipality' || type == 'locality') {
          out.removeLast();
        }
      }
      return out;
    } catch (e, s) {
      AppLogger.error('ban.suggest', error: e, stack: s, context: {'q': q});
      return const [];
    }
  }

  Future<GeoCoords?> resolve({
    required String street,
    required String city,
    required String postalCode,
    String country = 'France',
  }) async {
    final s = street.trim();
    final c = city.trim();
    final p = postalCode.trim();
    if (s.isEmpty && c.isEmpty && p.isEmpty) return null;

    // 1) BAN — the authoritative French address index.
    final banResult = await _tryBan(s, c, p);
    if (banResult != null) return banResult;

    // 2) OS geocoder fallback. May return 0 results on simulators or
    //    when offline — that's expected.
    return _tryOs(s, c, p, country);
  }

  Future<GeoCoords?> _tryBan(String street, String city, String postal) async {
    // BAN's `q` accepts free-form. We bias the result by also passing the
    // postcode and city, which dramatically improves match accuracy.
    final query = [street, postal, city]
        .where((e) => e.isNotEmpty)
        .join(' ')
        .trim();
    if (query.isEmpty) return null;

    final params = <String, String>{
      'q': query,
      'limit': '1',
      'autocomplete': '0',
      // BAN doesn't support a country filter (it's France-only by design),
      // but the postcode hint sharpens results when the city is ambiguous.
      if (postal.isNotEmpty) 'postcode': postal,
    };

    final uri = Uri.https(
      'api-adresse.data.gouv.fr',
      '/search/',
      params,
    );

    try {
      final res = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) {
        AppLogger.info('ban.nonOk', data: {
          'status': res.statusCode,
          'q': query,
        });
        return null;
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final features = data['features'] as List?;
      if (features == null || features.isEmpty) return null;
      final first = features.first as Map<String, dynamic>;
      final geom = first['geometry'] as Map<String, dynamic>?;
      final coords = geom?['coordinates'] as List?;
      if (coords == null || coords.length < 2) return null;
      final lng = (coords[0] as num).toDouble();
      final lat = (coords[1] as num).toDouble();
      return GeoCoords(lat, lng);
    } catch (e, s) {
      AppLogger.error('ban.resolve', error: e, stack: s, context: {
        'query': query,
      });
      return null;
    }
  }

  Future<GeoCoords?> _tryOs(
    String street,
    String city,
    String postal,
    String country,
  ) async {
    final query = '$street, $postal $city, $country'.trim();
    try {
      final list = await os_geo.locationFromAddress(query);
      if (list.isEmpty) return null;
      final loc = list.first;
      return GeoCoords(loc.latitude, loc.longitude);
    } catch (e, s) {
      AppLogger.error('os.geocode', error: e, stack: s, context: {
        'query': query,
      });
      return null;
    }
  }

  /// Straight-line distance in kilometres between two coordinates.
  double distanceKm(GeoCoords a, GeoCoords b) {
    final meters = Geolocator.distanceBetween(a.lat, a.lng, b.lat, b.lng);
    return meters / 1000.0;
  }
}

final geocodingServiceProvider = Provider<GeocodingService>((ref) {
  return GeocodingService();
});
