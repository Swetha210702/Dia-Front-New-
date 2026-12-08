import 'support/practice_assets.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:dietograms/report.dart';

import 'support/website_preview.dart';

import 'package:dietograms/design.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dietograms/template_library.dart';
import 'package:dietograms/workspace.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader('Lato')
          ..addFont(rootBundle.load('assets/lato-400.ttf'))
          ..addFont(rootBundle.load('assets/lato-700.ttf')))
        .load();
  });
  testWidgets(
    'template picker creates a blank revision and preserves the original',
    (tester) async {
      final workspace = Workspace.preview();
      addTearDown(workspace.dispose);
      await tester.runAsync(() => seedWebsitePreview(workspace));
      final plan = workspace.list('plans').last;
      final original = jsonEncode(plan);
      final count = workspace.list('plans').length;
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: practiceTheme(Brightness.light),
          home: ReportEditor(workspace, plan),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Templates'));
      await tester.pumpAndSettle();
      expect(find.text('Signature booklet'), findsOneWidget);
      expect(find.text('Clinical clarity'), findsOneWidget);
      await tester.tap(find.text('Blank custom document'));
      await tester.pumpAndSettle();
      expect(workspace.list('plans').length, count + 1);
      expect(jsonEncode(plan), original);
      final draft = workspace
          .list('plans')
          .firstWhere((p) => p['parentId'] == plan['id']);
      expect(record(draft['style'])['templateId'], 'custom-v1');
      expect(draft['cost'], plan['cost']);
      expect(find.text('Add text'), findsOneWidget);
      final dynamic state = tester.state(find.byType(ReportEditor));
      await tester.tap(find.byTooltip('Document element actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Duplicate element'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Document element actions'), findsNWidgets(2));
      await tester.tap(find.byTooltip('Undo document change'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Document element actions'), findsOneWidget);
      expect((state.pages as List).length, 1);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('template picker fits a phone viewport', (tester) async {
    final workspace = Workspace.preview();
    addTearDown(workspace.dispose);
    await tester.runAsync(() => seedWebsitePreview(workspace));
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        scrollBehavior: const MaterialScrollBehavior().copyWith(
          scrollbars: false,
        ),
        theme: practiceTheme(Brightness.light),
        home: ReportEditor(workspace, workspace.list('plans').last),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Templates'));
    await tester.tap(find.text('Templates'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a document template'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await settlePracticeAssets(tester);
    await expectLater(
      find.byType(AlertDialog),
      matchesGoldenFile('goldens/template-picker-phone.png'),
    );
  });
  test(
    'shared catalogue contains five built layouts and one blank document',
    () async {
      final asset = jsonDecode(
        await rootBundle.loadString('assets/template-library.json'),
      );
      expect(documentTemplates, asset);
      expect(documentTemplates.length, 6);
      final plan = <String, dynamic>{
        'id': 'sample',
        'cost': 1,
        'style': <String, dynamic>{},
        'meals': [
          {'name': 'Breakfast', 'calories': 300},
        ],
      };
      final before = jsonEncode(plan);
      for (final template in documentTemplates) {
        final output = applySelectedTemplate(plan, {
          'name': '<Example>',
        }, templateId: label(template['id']));
        expect((output['documentPages'] as List).length, template['pages']);
        expect(output['cost'], 1);
        expect(output['meals'], plan['meals']);
        expect(record(output['style'])['templateId'], template['id']);
        expect(label(output['documentPages']), isNot(contains('<Example>')));
      }
      expect(jsonEncode(plan), before);
      final blank = applySelectedTemplate(plan, {}, templateId: 'custom-v1');
      expect(label(blank['documentPages']), contains('<p><br></p>'));
      expect(() => templateById('invalid'), throwsStateError);
    },
  );
}
