import 'support/practice_assets.dart';

import 'package:dietograms/design.dart';
import 'package:dietograms/screens.dart';
import 'package:dietograms/studio.dart';
import 'package:dietograms/report.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'restoration_test.dart' show practice;

void main() {
  setUpAll(() async {
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader('Lato')
          ..addFont(rootBundle.load('assets/lato-400.ttf'))
          ..addFont(rootBundle.load('assets/lato-700.ttf'))
          ..addFont(rootBundle.load('assets/lato-900.ttf')))
        .load();
    await (FontLoader('Manrope')
          ..addFont(rootBundle.load('assets/manrope-400.ttf'))
          ..addFont(rootBundle.load('assets/manrope-500.ttf'))
          ..addFont(rootBundle.load('assets/manrope-600.ttf'))
          ..addFont(rootBundle.load('assets/manrope-700.ttf'))
          ..addFont(rootBundle.load('assets/manrope-800.ttf')))
        .load();
  });
  for (final (name, width) in [
    ('assessment-desktop', 1440.0),
    ('assessment-phone', 390.0),
    ('client-history', 1100.0),
    ('document-editor', 1100.0),
  ]) {
    testWidgets('restored $name visual layout', (tester) async {
      tester.view.physicalSize = Size(width, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final w = practice();
      addTearDown(w.dispose);
      final plan = {
        'id': 'P1',
        'clientId': 'C1',
        'name': 'Personalised nutrition plan',
        'status': 'Draft',
        'model': 'Plus',
        'version': 2,
        'calories': 1800,
        'days': 7,
        'style': {'font': 'Manrope', 'colour': '#155540', 'size': 14},
        'documentPages': [
          '<h1>Personalised nutrition plan</h1><p>Prepared for Alex · Review before publishing.</p><table><tr><th>Meal</th><th>Food and portion</th></tr><tr><td>Breakfast</td><td>Oats with yoghurt and berries</td></tr><tr><td>Lunch</td><td>Rice, vegetables and lentils</td></tr></table><p>Record any changes in your next check-in.</p>',
        ],
      };
      w.put('plans/P1', plan);
      final key = GlobalKey();
      final screen = name == 'client-history'
          ? Clients(w, initialClientId: 'C1', initialTab: 4)
          : name == 'document-editor'
          ? ReportEditor(w, plan)
          : IntakeStudio(w, initialClientId: 'C1');
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: practiceTheme(Brightness.light),
            home: Scaffold(body: screen),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/dietograms-logo.png'),
          tester.element(find.byType(Scaffold).first),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await settlePracticeAssets(tester);
      await expectLater(
        find.byKey(key),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }
}
