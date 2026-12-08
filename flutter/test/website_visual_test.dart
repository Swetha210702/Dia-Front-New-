import 'support/practice_assets.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dietograms/workspace.dart';

import 'support/website_preview.dart';

import 'package:dietograms/design.dart';
import 'package:dietograms/shell.dart';

void main() {
  setUpAll(() async {
    await (FontLoader('Lato')
          ..addFont(rootBundle.load('assets/lato-400.ttf'))
          ..addFont(rootBundle.load('assets/lato-700.ttf'))
          ..addFont(rootBundle.load('assets/lato-900.ttf')))
        .load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final (route, width) in [
    ('dashboard', 1440.0),
    ('credits', 1440.0),
    ('plans', 1440.0),
    ('subscription', 1440.0),
    ('credits', 390.0),
  ]) {
    testWidgets('approved website Dart $route at $width', (tester) async {
      tester.view.physicalSize = Size(width, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final w = Workspace.preview();
      await tester.runAsync(() => seedWebsitePreview(w));
      addTearDown(w.dispose);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: practiceTheme(Brightness.light),
            home: PracticeShell(
              workspace: w,
              dark: false,
              toggle: () {},
              signOut: () {},
              initialRoute: '/$route',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await settlePracticeAssets(tester);
      await expectLater(
        find.byKey(boundary),
        matchesGoldenFile('goldens/latest-$route-$width.png'),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
