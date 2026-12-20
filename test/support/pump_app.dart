import 'package:bloodlink/app/app.dart';
import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:bloodlink/features/auth/data/firebase_auth_repository.dart';
import 'package:bloodlink/features/profile/data/firestore_profile_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

/// Pumps the whole app with in-memory fakes in place of Firebase.
Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  FakeLocalSettings? settings,
  FakeAuthRepository? auth,
  FakeProfileRepository? profiles,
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
      ],
      child: const BloodLinkApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(BloodLinkApp)));
}
