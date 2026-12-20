import 'package:bloodlink/features/shake/domain/shake_detector.dart';
import 'package:bloodlink/features/shake/domain/shake_service.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Shakes from the phone's accelerometer, gravity removed.
class SensorsShakeService implements ShakeService {
  const SensorsShakeService();

  @override
  Stream<void> shakes() {
    final detector = ShakeDetector();
    return userAccelerometerEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).where((e) => detector.add(e.x, e.y, e.z, e.timestamp));
  }
}
