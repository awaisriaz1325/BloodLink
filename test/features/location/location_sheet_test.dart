import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:bloodlink/features/location/domain/location_service.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/location/presentation/location_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/pump_app.dart';

const rationale =
    'BloodLink uses your location only while the app is open, to find '
    'requests near you. It never leaves your phone.';

Future<void> _pumpSheet(
  WidgetTester tester,
  FakeLocationService location,
  FakeLocalSettings settings,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        locationServiceProvider.overrideWithValue(location),
        localSettingsProvider.overrideWithValue(settings),
        testHospitalCatalogOverride,
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showLocationSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  late FakeLocalSettings settings;
  setUp(() => settings = FakeLocalSettings(onboardingSeen: true));

  testWidgets('explains first, then asks Android when allowed', (tester) async {
    final location = FakeLocationService(
      grantOnRequest: LocationAccess.granted,
    );
    await _pumpSheet(tester, location, settings);

    expect(find.text(rationale), findsOneWidget);
    expect(location.requests, 0);
    await tester.tap(find.text('Allow location'));
    await tester.pumpAndSettle();

    expect(location.requests, 1);
    expect(find.text(rationale), findsNothing); // sheet closed
  });

  testWidgets('a refusal keeps the sheet open with the area option', (
    tester,
  ) async {
    final location = FakeLocationService();
    await _pumpSheet(tester, location, settings);
    await tester.tap(find.text('Allow location'));
    await tester.pumpAndSettle();

    expect(location.requests, 1);
    expect(find.text(rationale), findsOneWidget);
    expect(find.text('Pick my area'), findsOneWidget);
  });

  testWidgets('refused for good: opens app settings', (tester) async {
    final location = FakeLocationService(access: LocationAccess.deniedForever);
    await _pumpSheet(tester, location, settings);
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(location.appSettingsOpened, 1);
    expect(location.requests, 0);
  });

  testWidgets('location off: opens location settings', (tester) async {
    final location = FakeLocationService(access: LocationAccess.serviceOff);
    await _pumpSheet(tester, location, settings);
    await tester.tap(find.text('Turn on location'));
    await tester.pumpAndSettle();
    expect(location.locationSettingsOpened, 1);
  });

  testWidgets('pick my area stores the hospital', (tester) async {
    await _pumpSheet(tester, FakeLocationService(), settings);
    await tester.tap(find.text('Pick my area'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'cda');
    await tester.pumpAndSettle();
    await tester.tap(find.text('CDA Hospital'));
    await tester.pumpAndSettle();

    expect(settings.areaHospitalId, 'islamabad-cda-hospital');
    expect(find.text(rationale), findsNothing);
  });

  testWidgets('not now stores nothing', (tester) async {
    final location = FakeLocationService();
    await _pumpSheet(tester, location, settings);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text(rationale), findsNothing);
    expect(location.requests, 0);
    expect(settings.areaHospitalId, isNull);
  });
}
