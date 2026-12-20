import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:bloodlink/features/hospitals/data/overpass_hospital_api.dart';
import 'package:bloodlink/features/hospitals/data/sqlite_hospital_cache.dart';
import 'package:bloodlink/features/hospitals/domain/hospital.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

/// The curated list shipped with the app.
final bundledHospitalsProvider = FutureProvider<HospitalCatalog>(
  (ref) => const AssetHospitalRepository().load(),
);

/// Overridden in main() with the SQLite cache; in memory otherwise.
final hospitalCacheProvider = Provider<HospitalCache>(
  (ref) => MemoryHospitalCache(),
);

final hospitalApiProvider = Provider<OverpassHospitalApi>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return OverpassHospitalApi(client);
});

/// Everything the app picks hospitals from: the curated list plus the
/// last list fetched from OpenStreetMap.
final hospitalCatalogProvider = FutureProvider<HospitalCatalog>((ref) async {
  final bundled = await ref.watch(bundledHospitalsProvider.future);
  final cached = await ref.watch(hospitalCacheProvider).read();
  return cached == null ? bundled : bundled.withLive(cached.hospitals);
});

/// Where the live list stands: when it was last fetched (null: never),
/// whether a fetch is running, and whether the last one failed.
class HospitalSyncState {
  const HospitalSyncState({
    this.fetchedAt,
    this.loading = false,
    this.failed = false,
  });

  final DateTime? fetchedAt;
  final bool loading;
  final bool failed;
}

/// Fetches the live list on demand. A failure keeps the lists as they
/// were and only sets [HospitalSyncState.failed].
class HospitalSync extends AsyncNotifier<HospitalSyncState> {
  /// Older than this, opening the Hospitals screen refreshes it.
  static const Duration maxAge = Duration(days: 30);

  @override
  Future<HospitalSyncState> build() async => HospitalSyncState(
    fetchedAt: (await ref.watch(hospitalCacheProvider).read())?.fetchedAt,
  );

  Future<void> refresh() async {
    final last = (await future).fetchedAt;
    state = AsyncData(HospitalSyncState(fetchedAt: last, loading: true));
    try {
      final live = await ref.read(hospitalApiProvider).fetch();
      final now = ref.read(clockProvider)();
      await ref.read(hospitalCacheProvider).write(live, now);
      ref.invalidate(hospitalCatalogProvider);
      state = AsyncData(HospitalSyncState(fetchedAt: now));
    } on Object {
      state = AsyncData(HospitalSyncState(fetchedAt: last, failed: true));
    }
  }

  /// Refreshes only if the cache is missing or older than [maxAge].
  Future<void> refreshIfStale() async {
    final current = await future;
    if (current.loading) return;
    final last = current.fetchedAt;
    final now = ref.read(clockProvider)();
    if (last == null || now.difference(last) > maxAge) await refresh();
  }
}

final hospitalSyncProvider =
    AsyncNotifierProvider<HospitalSync, HospitalSyncState>(HospitalSync.new);

class MemoryHospitalCache implements HospitalCache {
  CachedHospitals? _value;

  @override
  Future<CachedHospitals?> read() async => _value;

  @override
  Future<void> write(List<Hospital> hospitals, DateTime fetchedAt) async =>
      _value = (hospitals: hospitals, fetchedAt: fetchedAt);
}
