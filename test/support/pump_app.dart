import 'dart:io';

import 'package:bloodlink/app/app.dart';
import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/features/auth/data/firebase_auth_repository.dart';
import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:bloodlink/features/profile/data/firestore_profile_repository.dart';
import 'package:bloodlink/features/requests/data/firestore_request_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

/// The fixed "now" used by app tests unless a test passes its own clock.
final testNow = DateTime(2026, 12, 20, 12);

/// Pumps the whole app with in-memory fakes in place of Firebase.
Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  FakeLocalSettings? settings,
  FakeAuthRepository? auth,
  FakeProfileRepository? profiles,
  FakeRequestRepository? requests,
  DateTime Function()? clock,
}) async {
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
        requestRepositoryProvider.overrideWithValue(
          requests ?? FakeRequestRepository(),
        ),
        clockProvider.overrideWithValue(clock ?? () => testNow),
        // Asset loading is real IO, which widget tests' fake clock never
        // waits for, so read the same bundled file directly.
        hospitalCatalogProvider.overrideWith(
          (ref) async => AssetHospitalRepository.parse(
            File(AssetHospitalRepository.assetPath).readAsStringSync(),
          ),
        ),
      ],
      child: const BloodLinkApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(BloodLinkApp)));
}
