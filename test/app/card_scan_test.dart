import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/card_scan/presentation/card_scan_screen.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _user = AppUser(uid: 'me', email: 'me@example.com');

Future<List<int>> _openSetup(WidgetTester tester, BloodGroup? scanned) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final launches = <int>[];
  await pumpApp(
    tester,
    auth: FakeAuthRepository(signedIn: _user),
    profiles: FakeProfileRepository(),
    overrides: [
      cardScanLauncherProvider.overrideWithValue((context) async {
        launches.add(1);
        return scanned;
      }),
    ],
  );
  await tester.tap(find.text('I want to donate'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Scan donor card'));
  await tester.pumpAndSettle();
  return launches;
}

bool _selected(WidgetTester tester, String label) =>
    tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label)).selected;

void main() {
  testWidgets('a scanned group is used only after Use it', (tester) async {
    await _openSetup(tester, BloodGroup.oNegative);
    expect(find.text('We read O-. Use it?'), findsOneWidget);
    expect(_selected(tester, 'O-'), isFalse);

    await tester.tap(find.text('Use it'));
    await tester.pumpAndSettle();
    expect(_selected(tester, 'O-'), isTrue);
  });

  testWidgets('No keeps the chips as they were', (tester) async {
    await _openSetup(tester, BloodGroup.aPositive);
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    expect(_selected(tester, 'A+'), isFalse);
  });

  testWidgets('a cancelled scan asks nothing', (tester) async {
    final launches = await _openSetup(tester, null);
    expect(launches, hasLength(1));
    expect(find.byType(AlertDialog), findsNothing);
  });
}
