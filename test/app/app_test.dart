import 'package:bloodlink/app/app.dart';
import 'package:bloodlink/app/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<ProviderContainer> pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(const ProviderScope(child: BloodLinkApp()));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(BloodLinkApp)));
}

Brightness currentBrightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Scaffold).first)).brightness;

void main() {
  testWidgets('app boots to the home screen', (tester) async {
    await pumpApp(tester);
    expect(find.text('BloodLink'), findsOneWidget);
  });

  testWidgets('theme toggle switches between light and dark', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await pumpApp(tester);
    expect(currentBrightness(tester), Brightness.light);

    await tester.tap(find.byTooltip('Switch to dark theme'));
    await tester.pumpAndSettle();
    expect(currentBrightness(tester), Brightness.dark);

    await tester.tap(find.byTooltip('Switch to light theme'));
    await tester.pumpAndSettle();
    expect(currentBrightness(tester), Brightness.light);
  });

  testWidgets('follows the phone dark mode by default', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await pumpApp(tester);
    expect(currentBrightness(tester), Brightness.dark);
  });

  testWidgets('unknown route shows a not-found screen instead of crashing', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    container.read(routerProvider).go('/does-not-exist');
    await tester.pumpAndSettle();

    expect(find.text('Page not found'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Go to home'));
    await tester.pumpAndSettle();
    expect(find.text('BloodLink'), findsOneWidget);
  });
}
