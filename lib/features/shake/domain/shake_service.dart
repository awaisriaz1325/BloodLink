/// Emits once per shake gesture while listened to.
abstract interface class ShakeService {
  Stream<void> shakes();
}
