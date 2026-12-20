import 'dart:math' as math;

/// A latitude/longitude pair in degrees.
///
/// Only places (hospitals) and the user's own position on their own phone
/// use this. Other people's locations are never shown as coordinates.
class GeoCoord {
  const GeoCoord(this.lat, this.lng);

  final double lat;
  final double lng;

  static const double _earthRadiusKm = 6371.0088;

  /// Great-circle (haversine) distance in kilometres.
  double distanceKmTo(GeoCoord other) {
    double rad(double deg) => deg * math.pi / 180;
    final dLat = rad(other.lat - lat);
    final dLng = rad(other.lng - lng);
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat)) *
            math.cos(rad(other.lat)) *
            math.pow(math.sin(dLng / 2), 2);
    return 2 * _earthRadiusKm * math.asin(math.sqrt(a));
  }

  @override
  bool operator ==(Object other) =>
      other is GeoCoord && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);

  @override
  String toString() => 'GeoCoord($lat, $lng)';
}
