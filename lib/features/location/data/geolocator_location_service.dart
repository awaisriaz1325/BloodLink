import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/location/domain/location_service.dart';
import 'package:geolocator/geolocator.dart';

/// [LocationService] on top of the geolocator plugin.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  /// Medium accuracy is enough for distance bands; a new reading only after
  /// moving about 250 m saves battery.
  static const LocationSettings settings = LocationSettings(
    accuracy: LocationAccuracy.medium,
    distanceFilter: 250,
  );

  static LocationAccess _map(LocationPermission p) => switch (p) {
    LocationPermission.whileInUse ||
    LocationPermission.always => LocationAccess.granted,
    LocationPermission.deniedForever => LocationAccess.deniedForever,
    LocationPermission.denied ||
    LocationPermission.unableToDetermine => LocationAccess.denied,
  };

  @override
  Future<LocationAccess> check() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceOff;
    }
    return _map(await Geolocator.checkPermission());
  }

  @override
  Future<LocationAccess> request() async {
    final now = await check();
    if (now != LocationAccess.denied) return now;
    return _map(await Geolocator.requestPermission());
  }

  /// While travelling: high accuracy, a reading about every 25 m, enough to
  /// notice arriving within 150 m of the hospital.
  static const LocationSettings tripSettings = LocationSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: 25,
  );

  @override
  Stream<GeoCoord> positions({bool precise = false}) =>
      Geolocator.getPositionStream(
        locationSettings: precise ? tripSettings : settings,
      ).map((p) => GeoCoord(p.latitude, p.longitude));

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}
