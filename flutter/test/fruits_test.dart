import 'package:dietograms/design.dart';
import 'package:dietograms/fruits.dart';
import 'package:dietograms/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('session loader centres the original three compact fruits', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: practiceTheme(Brightness.light),
        home: const Scaffold(body: Center(child: FruitLoader())),
      ),
    );
    final fruits = tester.widgetList<FruitArt>(find.byType(FruitArt)).toList();
    expect(fruits.map((fruit) => fruit.kind), [
      FruitKind.apple,
      FruitKind.orange,
      FruitKind.grapes,
    ]);
    expect(fruits.every((fruit) => fruit.size <= 18), isTrue);
    expect(tester.getCenter(find.byType(FruitLoader)).dx, 400);
    await tester.pump(const Duration(milliseconds: 450));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reduced motion leaves the fruit loader still', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: Center(child: FruitLoader())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(find.byType(FruitArt), findsNWidgets(3));
  });

  testWidgets('desktop sign-in restores the original fruit illustration', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(theme: practiceTheme(Brightness.light), home: const Login()),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginFruitIllustration), findsOneWidget);
    expect(
      tester
          .widgetList<FruitArt>(find.byType(FruitArt))
          .map((fruit) => fruit.kind),
      [FruitKind.apple, FruitKind.pear, FruitKind.orange],
    );
    expect(find.text('THE DAILY BALANCE'), findsOneWidget);
    expect(find.text('Good plans start\nwith good care.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
