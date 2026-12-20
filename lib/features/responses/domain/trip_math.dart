import 'package:bloodlink/features/matching/domain/distance_band.dart';

/// Trip tuning values in one place.
abstract final class TripConfig {
  /// Closer than this to the hospital counts as arrived.
  static const int arrivalRadiusMeters = 150;

  /// Rough average city speed for the ETA estimate (not a route).
  static const double citySpeedKmh = 25;

  /// Least time between two progress writes.
  static const Duration progressWriteInterval = Duration(seconds: 30);
}

/// Rough minutes to cover [km] at city speed, rounded up.
int etaMinutes(double km) {
  if (km <= 0) return 0;
  final minutes = (km / TripConfig.citySpeedKmh * 60).ceil();
  return minutes < 1 ? 1 : minutes;
}

bool hasArrived(double km) => km * 1000 <= TripConfig.arrivalRadiusMeters;

/// Writes progress only when it changed, and not more often than
/// [TripConfig.progressWriteInterval].
class ProgressThrottle {
  DistanceBand? _band;
  int? _eta;
  DateTime? _at;

  bool shouldWrite({
    required DistanceBand band,
    required int eta,
    required DateTime now,
  }) {
    final last = _at;
    if (last == null) return true;
    if (band == _band && eta == _eta) return false;
    return now.difference(last) >= TripConfig.progressWriteInterval;
  }

  void recordWrite({
    required DistanceBand band,
    required int eta,
    required DateTime now,
  }) {
    _band = band;
    _eta = eta;
    _at = now;
  }
}
