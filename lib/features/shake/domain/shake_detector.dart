import 'dart:math' as math;

/// Turns accelerometer readings (gravity removed, m/s²) into shakes.
///
/// A shake is a jolt above [threshold] followed by a second jolt
/// [minGap]–[maxGap] later; then nothing counts for [cooldown].
/// TODO(verify): tune [threshold] on real phones.
class ShakeDetector {
  static const double threshold = 15;
  static const Duration minGap = Duration(milliseconds: 250);
  static const Duration maxGap = Duration(seconds: 1);
  static const Duration cooldown = Duration(seconds: 3);

  DateTime? _firstJolt;
  DateTime? _lastShake;

  /// True when this reading completes a shake.
  bool add(double x, double y, double z, DateTime at) {
    final last = _lastShake;
    if (last != null && at.difference(last) < cooldown) return false;
    if (math.sqrt(x * x + y * y + z * z) < threshold) return false;

    final first = _firstJolt;
    if (first == null || at.difference(first) > maxGap) {
      _firstJolt = at;
      return false;
    }
    if (at.difference(first) < minGap) return false; // the same jolt
    _firstJolt = null;
    _lastShake = at;
    return true;
  }
}
