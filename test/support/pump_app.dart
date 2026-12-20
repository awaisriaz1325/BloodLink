import 'dart:io';

import 'package:bloodlink/app/app.dart';
import 'package:bloodlink/features/admin/data/firestore_admin_repository.dart';
import 'package:bloodlink/core/network/connectivity_service.dart';
import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:bloodlink/features/impact/domain/donation_log.dart';
import 'package:bloodlink/features/requests/domain/pending_request_store.dart';
import 'package:bloodlink/features/shake/presentation/shake_providers.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/features/auth/data/firebase_auth_repository.dart';
import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:bloodlink/features/share/presentation/share_providers.dart';
import 'package:bloodlink/features/hospitals/data/hospital_providers.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/radar/presentation/map_tiles.dart';
import 'package:bloodlink/features/responses/data/firestore_response_repository.dart';
import 'package:bloodlink/features/profile/data/firestore_profile_repository.dart';
import 'package:bloodlink/features/requests/data/firestore_request_repository.dart';
import 'package:bloodlink/features/hospitals/data/overpass_hospital_api.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

/// The fixed "now" used by app tests unless a test passes its own clock.
final testNow = DateTime(2026, 12, 20, 12);

/// Asset loading is real IO, which widget tests' fake clock never waits
/// for, so tests read the same bundled file directly.
final testHospitalCatalogOverride = bundledHospitalsProvider.overrideWith(
  (ref) async => AssetHospitalRepository.parse(
    File(AssetHospitalRepository.assetPath).readAsStringSync(),
  ),
);

/// No network in tests: the live hospital source returns nothing.
final _noHospitalsClient = MockClient(
  (_) async => http.Response('{"elements": []}', 200),
);

/// Pumps the whole app with in-memory fakes in place of Firebase.
Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  FakeLocalSettings? settings,
  FakeAuthRepository? auth,
  FakeProfileRepository? profiles,
  FakeRequestRepository? requests,
  FakeLocationService? location,
  FakeResponseRepository? responses,
  DateTime Function()? clock,
  FakeConnectivityService? connectivity,
  FakePendingRequestStore? pendingRequests,
  FakeDonationLogStore? donationLog,
  FakeShakeService? shakes,
  FakeAdminRepository? admin,
  OverpassHospitalApi? hospitalApi,
  FakeTextSharer? sharer,
  List<Override> overrides = const [],
}) async {
  final requestRepo = requests ?? FakeRequestRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        localSettingsProvider.overrideWithValue(
          settings ?? FakeLocalSettings(onboardingSeen: true),
        ),
        authRepositoryProvider.overrideWithValue(auth ?? FakeAuthRepository()),
        profileRepositoryProvider.overrideWithValue(
          profiles ?? FakeProfileRepository(),
        ),
        requestRepositoryProvider.overrideWithValue(requestRepo),
        adminRepositoryProvider.overrideWithValue(
          admin ?? FakeAdminRepository(requestRepo),
        ),
        clockProvider.overrideWithValue(clock ?? () => testNow),
        responseRepositoryProvider.overrideWithValue(
          responses ?? FakeResponseRepository(),
        ),
        locationServiceProvider.overrideWithValue(
          location ?? FakeLocationService(),
        ),
        testHospitalCatalogOverride,
        textSharerProvider.overrideWithValue(sharer ?? FakeTextSharer()),
        hospitalApiProvider.overrideWithValue(
          hospitalApi ?? OverpassHospitalApi(_noHospitalsClient),
        ),
        // No map tile downloads in tests.
        mapTileLayerProvider.overrideWithValue(const SizedBox.shrink()),
        connectivityServiceProvider.overrideWithValue(
          connectivity ?? FakeConnectivityService(),
        ),
        pendingRequestStoreProvider.overrideWithValue(
          pendingRequests ?? FakePendingRequestStore(),
        ),
        donationLogStoreProvider.overrideWithValue(
          donationLog ?? FakeDonationLogStore(),
        ),
        // No real sensors in tests.
        shakeServiceProvider.overrideWithValue(shakes ?? FakeShakeService()),
        ...overrides,
      ],
      child: const BloodLinkApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(BloodLinkApp)));
}
