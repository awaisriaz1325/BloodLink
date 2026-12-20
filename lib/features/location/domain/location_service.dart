import 'package:bloodlink/core/geo/geo_coord.dart';

/// Whether the app can read this phone's location right now.
enum LocationAccess { granted, denied, deniedForever, serviceOff }

/// The phone's own location. Readings stay on the device: nothing here
/// writes to Firestore.
abstract interface class LocationService {
  /// Current state, without asking the user.
  Future<LocationAccess> check();

  /// Shows Android's permission prompt when it can still be shown.
  Future<LocationAccess> request();

  /// Position updates while the app is open. [precise] is for a donor on
  /// the way to a hospital: finer and more frequent, so arrival is noticed.
  Stream<GeoCoord> positions({bool precise = false});

  Future<void> openAppSettings();
  Future<void> openLocationSettings();
}
