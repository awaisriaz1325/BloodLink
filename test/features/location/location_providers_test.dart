import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:bloodlink/features/location/domain/location_service.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';
import '../../support/pump_app.dart';

const holyFamily = GeoCoord(33.64072, 73.05698);
const somewhere = GeoCoord(33.7, 73.0);

ProviderContainer _container({
  required FakeLocationService location,
  FakeLocalSettings? settings,
}) {
  final container = ProviderContainer.test(
    overrides: [
      locationServiceProvider.overrideWithValue(location),
      localSettingsProvider.overrideWithValue(
        settings ?? FakeLocalSettings(onboardingSeen: true),
      ),
      testHospitalCatalogOverride,
    ],
  );
  // Keep the location chain alive, as a screen would.
  container.listen(myLocationProvider, (_, _) {});
  return container;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('granted with a GPS fix uses it', () async {
    final location = FakeLocationService(access: LocationAccess.granted);
    final c = _container(location: location);
    await c.read(hospitalCatalogProvider.future);
    await _settle();
    location.positionsController.add(somewhere);
    await _settle();

    final me = c.read(myLocationProvider);
    expect(me?.source, LocationSource.gps);
    expect(me?.coord, somewhere);
  });

  test('denied falls back to the picked area', () async {
    final c = _container(
      location: FakeLocationService(),
      settings: FakeLocalSettings(
        areaHospitalId: 'rawalpindi-holy-family-hospital',
      ),
    );
    await c.read(hospitalCatalogProvider.future);
    await _settle();

    final me = c.read(myLocationProvider);
    expect(me?.source, LocationSource.area);
    expect(me?.coord, holyFamily);
    expect(me?.areaName, 'Holy Family Hospital');
  });

  test('denied with no area means no location', () async {
    final c = _container(location: FakeLocationService());
    await c.read(hospitalCatalogProvider.future);
    await _settle();
    expect(c.read(myLocationProvider), isNull);
  });

  test('an area that is no longer in the catalog means no location', () async {
    final c = _container(
      location: FakeLocationService(),
      settings: FakeLocalSettings(areaHospitalId: 'gone-hospital'),
    );
    await c.read(hospitalCatalogProvider.future);
    await _settle();
    expect(c.read(myLocationProvider), isNull);
  });

  test('a GPS error falls back to the area instead of failing', () async {
    final location = FakeLocationService(access: LocationAccess.granted);
    final c = _container(
      location: location,
      settings: FakeLocalSettings(
        areaHospitalId: 'rawalpindi-holy-family-hospital',
      ),
    );
    await c.read(hospitalCatalogProvider.future);
    await _settle();
    location.positionsController.add(somewhere);
    await _settle();
    location.positionsController.addError(Exception('provider disabled'));
    await _settle();

    final me = c.read(myLocationProvider);
    expect(me?.source, LocationSource.area);
    expect(me?.coord, holyFamily);
  });

  test('allowing location switches to GPS', () async {
    final location = FakeLocationService(
      grantOnRequest: LocationAccess.granted,
    );
    final c = _container(location: location);
    await c.read(locationAccessProvider.future);
    await c.read(locationAccessProvider.notifier).request();
    await _settle();
    location.positionsController.add(somewhere);
    await _settle();

    expect(location.requests, 1);
    expect(c.read(myLocationProvider)?.source, LocationSource.gps);
  });

  test('radius defaults to 10 and persists', () async {
    final settings = FakeLocalSettings(onboardingSeen: true);
    final c = _container(location: FakeLocationService(), settings: settings);
    expect(c.read(matchRadiusKmProvider), 10);
    await c.read(matchRadiusKmProvider.notifier).set(20);
    expect(c.read(matchRadiusKmProvider), 20);
    expect(settings.matchRadiusKm, 20);
  });

  test('picking and clearing an area persists', () async {
    final settings = FakeLocalSettings(onboardingSeen: true);
    final c = _container(location: FakeLocationService(), settings: settings);
    await c.read(areaHospitalIdProvider.notifier).set('islamabad-cda-hospital');
    expect(settings.areaHospitalId, 'islamabad-cda-hospital');
    await c.read(areaHospitalIdProvider.notifier).set(null);
    expect(c.read(areaHospitalIdProvider), isNull);
    expect(settings.areaHospitalId, isNull);
  });
}
