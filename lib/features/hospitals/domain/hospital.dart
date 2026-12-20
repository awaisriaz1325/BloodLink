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
  });

  factory Hospital.fromJson(Map<String, dynamic> json) => Hospital(
    id: json['id'] as String,
    name: json['name'] as String,
    city: json['city'] as String,
    lat: (json['lat'] as num).toDouble(),
    lng: (json['lng'] as num).toDouble(),
  );

  final String id;
  final String name;
  final String city;
  final double lat;
  final double lng;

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
}
