import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the phone has a network. "A network" is not "the internet": a
/// dead Wi-Fi still reads as online, and Firestore then holds the write.
abstract interface class ConnectivityService {
  Future<bool> isOnline();

  /// Emits when being online changes.
  Stream<bool> changes();
}

class PlusConnectivityService implements ConnectivityService {
  PlusConnectivityService([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  static bool _online(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  @override
  Future<bool> isOnline() async =>
      _online(await _connectivity.checkConnectivity());

  @override
  Stream<bool> changes() =>
      _connectivity.onConnectivityChanged.map(_online).distinct();
}

final connectivityServiceProvider = Provider<ConnectivityService>(
  (ref) => PlusConnectivityService(),
);
