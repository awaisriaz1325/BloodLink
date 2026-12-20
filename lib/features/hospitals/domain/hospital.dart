import 'package:bloodlink/core/geo/geo_coord.dart';

/// A hospital or blood bank a request can be tied to. Public places, so
/// exact coordinates are fine here (unlike people's locations).
class Hospital {
  const Hospital({
    required this.id,
    required this.name,
    required this.city,
    required this.lat,
    required this.lng,
    this.osm,
  });

  factory Hospital.fromJson(Map<String, dynamic> json) => Hospital(
    id: json['id'] as String,
    name: json['name'] as String,
    city: json['city'] as String,
    lat: (json['lat'] as num).toDouble(),
    lng: (json['lng'] as num).toDouble(),
    osm: json['osm'] as String?,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'city': city,
    'lat': lat,
    'lng': lng,
    'osm': osm,
  };

  final String id;
  final String name;
  final String city;
  final double lat;
  final double lng;

  /// The OpenStreetMap element, e.g. `node/123`, when known.
  final String? osm;

  Hospital withCity(String city) =>
      Hospital(id: id, name: name, city: city, lat: lat, lng: lng, osm: osm);

  GeoCoord get coord => GeoCoord(lat, lng);
}

/// The hospital list plus the credit its data source requires.
class HospitalCatalog {
  HospitalCatalog({required this.hospitals, required this.attribution})
    : _byId = {for (final h in hospitals) h.id: h};

  final List<Hospital> hospitals;
  final String attribution;
  final Map<String, Hospital> _byId;

  Hospital? byId(String id) => _byId[id];

  /// The curated list plus places from the live source that it lacks
  /// (matched by OpenStreetMap element, then by name). A new place with
  /// no city takes the city of the nearest curated hospital.
  HospitalCatalog withLive(Iterable<Hospital> live) {
    final osmRefs = {for (final h in hospitals) ?h.osm};
    final names = {for (final h in hospitals) h.name.toLowerCase().trim()};
    final added = <Hospital>[];
    for (final h in live) {
      final name = h.name.toLowerCase().trim();
      if (_byId.containsKey(h.id) ||
          (h.osm != null && osmRefs.contains(h.osm)) ||
          names.contains(name)) {
        continue;
      }
      names.add(name);
      added.add(h.city.isNotEmpty ? h : h.withCity(_nearestCity(h)));
    }
    added.sort((a, b) => a.name.compareTo(b.name));
    return HospitalCatalog(
      hospitals: [...hospitals, ...added],
      attribution: attribution,
    );
  }

  String _nearestCity(Hospital h) {
    Hospital? best;
    var bestKm = double.infinity;
    for (final c in hospitals) {
      final km = c.coord.distanceKmTo(h.coord);
      if (km < bestKm) (best, bestKm) = (c, km);
    }
    return best?.city ?? 'Nearby';
  }
}
