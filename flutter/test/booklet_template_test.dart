import 'support/business_fixtures.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dietograms/plan_template.dart';
import 'package:dietograms/report.dart';
import 'package:dietograms/workspace.dart';
import 'support/website_preview.dart';
import 'package:dietograms/design.dart';
import 'package:dietograms/business_data.dart';

void main() {
  testWidgets(
    'booklet matches shared specification, keeps editable image slots and exports PDF',
    (tester) async {
      final asset = record(
        jsonDecode(
          await tester.runAsync(
                () => rootBundle.loadString('assets/diet-plan-template.json'),
              ) ??
              '{}',
        ),
      );
      expect(bookletTemplate, asset);
      expect((asset['pages'] as List).length, 21);
      final w = Workspace.preview();
      addTearDown(w.dispose);
      await tester.runAsync(() => seedWebsitePreview(w));
      final plan = w.list('plans').last;
      expect((plan['documentPages'] as List).length, 21);
      expect(label(plan['documentPages']), isNotEmpty);
      expect(label(plan['documentPages']), isNot(contains('Gowri')));
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: practiceTheme(Brightness.light),
          home: ReportEditor(w, plan),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Insert image'), findsWidgets);
      expect(find.text('Delete box'), findsOneWidget);
      final dynamic state = tester.state(find.byType(ReportEditor));
      final bytes = await tester.runAsync(
        () => state.pdfBytes() as Future<dynamic>,
      );
      expect(bytes, hasLength(greaterThan(10000)));
      if (Platform.isMacOS) {
        await tester.runAsync(()=>File('/tmp/dietograms-booklet-preview.pdf').writeAsBytes(List<int>.from(bytes)));
      }
      await tester.tap(find.text('Delete box'));
      await tester.pumpAndSettle();
      expect(find.text('Delete box'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  test('approved pricing and one-output credit allowance', () {
    expect(sampleTiers.keys, ['Standard', 'Plus', 'Pro']);
    expect(sampleTiers.values.map((p) => p.credits), [100, 400, 1000]);
    expect(sampleTiers.values.map((p) => p.cost), everyElement(1));
    expect(creditPacks[50]?.price, 5999);
    expect(creditPacks[10]?.price, 499);
  });
}
