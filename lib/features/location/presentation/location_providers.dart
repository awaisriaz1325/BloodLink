import 'dart:async';

import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:bloodlink/features/location/data/geolocator_location_service.dart';
import 'package:bloodlink/features/location/domain/location_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final locationServiceProvider = Provider<LocationService>(
  (ref) => const GeolocatorLocationService(),
);

class LocationAccessController extends AsyncNotifier<LocationAccess> {
  @override
  Future<LocationAccess> build() => ref.watch(locationServiceProvider).check();

  /// Asks Android (if it still can) and records the answer.
  Future<void> request() async {
    state = AsyncData(await ref.read(locationServiceProvider).request());
  }

  /// Re-reads the state, e.g. after the user returns from settings.
  Future<void> recheck() async {
    final next = await ref.read(locationServiceProvider).check();
    if (state.value != next) state = AsyncData(next);
  }
}

final locationAccessProvider =
    AsyncNotifierProvider<LocationAccessController, LocationAccess>(
      LocationAccessController.new,
    );

/// Live GPS position while access is granted; null otherwise. A failing
/// GPS stream becomes null so the app falls back instead of breaking.
final gpsPositionProvider = StreamProvider<GeoCoord?>((ref) {
  final access = ref.watch(locationAccessProvider).value;
  if (access != LocationAccess.granted) return Stream.value(null);
  return ref
      .watch(locationServiceProvider)
      .positions()
      .cast<GeoCoord?>()
      .transform(
        StreamTransformer.fromHandlers(
          handleError: (_, _, sink) => sink.add(null),
        ),
      );
});

class AreaHospitalController extends Notifier<String?> {
  @override
  String? build() => ref.watch(localSettingsProvider).areaHospitalId;

  /// Stores (or with null, clears) the hospital used as "my area".
  Future<void> set(String? hospitalId) async {
    await ref.read(localSettingsProvider).setAreaHospitalId(hospitalId);
    state = hospitalId;
  }
}

final areaHospitalIdProvider =
    NotifierProvider<AreaHospitalController, String?>(
      AreaHospitalController.new,
    );

class MatchRadiusController extends Notifier<int> {
  static const List<int> options = [5, 10, 20];

  @override
  int build() {
    final stored = ref.watch(localSettingsProvider).matchRadiusKm;
    return options.contains(stored) ? stored : 10;
  }

  Future<void> set(int km) async {
    await ref.read(localSettingsProvider).setMatchRadiusKm(km);
    state = km;
  }
}

final matchRadiusKmProvider = NotifierProvider<MatchRadiusController, int>(
  MatchRadiusController.new,
);

enum LocationSource { gps, area }

/// Where "near me" is measured from. Lives only on this phone.
class MyLocation {
  const MyLocation(this.coord, this.source, {this.areaName});

  final GeoCoord coord;
  final LocationSource source;

  /// The picked hospital's name when [source] is [LocationSource.area].
  final String? areaName;
}

/// GPS when available, otherwise the picked area, otherwise null.
final myLocationProvider = Provider<MyLocation?>((ref) {
  final gps = ref.watch(gpsPositionProvider).value;
  if (gps != null) return MyLocation(gps, LocationSource.gps);
  final areaId = ref.watch(areaHospitalIdProvider);
  if (areaId == null) return null;
  final hospital = ref.watch(hospitalCatalogProvider).value?.byId(areaId);
  if (hospital == null) return null;
  return MyLocation(
    hospital.coord,
    LocationSource.area,
    areaName: hospital.name,
  );
});
