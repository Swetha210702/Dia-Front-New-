import 'support/practice_assets.dart';

import 'dart:convert';

import 'package:dietograms/design.dart';
import 'package:dietograms/report.dart';
import 'package:dietograms/shell.dart';
import 'package:dietograms/website_business.dart';
import 'package:dietograms/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/website_preview.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await (FontLoader('Lato')
          ..addFont(rootBundle.load('assets/lato-400.ttf'))
          ..addFont(rootBundle.load('assets/lato-700.ttf'))
          ..addFont(rootBundle.load('assets/lato-900.ttf')))
        .load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final width in [320.0, 393.0, 430.0]) {
    testWidgets('iPhone client directory uses full safe viewport at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 852);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      final w = Workspace.preview();
      await tester.runAsync(() => seedWebsitePreview(w));
      addTearDown(w.dispose);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: practiceTheme(Brightness.light),
          home: PracticeShell(
            workspace: w,
            dark: false,
            toggle: () {},
            signOut: () {},
            onSwitchWorkspace: () {},
            initialRoute: '/clients',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('phone-header')), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('phone-header'))).height,
        60,
      );
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('phone-header'))).dy,
        59,
      );
      expect(find.byKey(const ValueKey('phone-navigation')), findsOneWidget);
      expect(find.text('Switch workspace'), findsNothing);
      expect(
        find.widgetWithText(TextField, 'Search clients by name or ID'),
        findsNothing,
      );
      expect(
        find.widgetWithText(TextField, 'Search client name or ID'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      if (width == 393) {
        await settlePracticeAssets(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/iphone-clients-393.png'),
        );
      }
      final client = w.list('clients').first;
      await tester.tap(find.text(label(client['name'])).first);
      await tester.pumpAndSettle();
      expect(find.text('Client record'), findsOneWidget);
      expect(find.text('Client details'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
  testWidgets('iPhone editor retains templates images tables and publishing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final w = Workspace.preview();
    await tester.runAsync(() => seedWebsitePreview(w));
    addTearDown(w.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: practiceTheme(Brightness.light),
        home: ReportEditor(w, w.list('plans').last),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Save draft'), findsOneWidget);
    expect(find.text('Templates'), findsOneWidget);
    await tester.tap(find.text('Templates'));
    await tester.pumpAndSettle();
    for (final name in [
      'Signature booklet',
      'Clinical clarity',
      'Weekly planner',
    ]) {
      expect(find.text(name), findsOneWidget);
    }
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await settlePracticeAssets(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/iphone-editor-393.png'),
    );
    await tester.tap(find.text('Document tools'));
    await tester.pumpAndSettle();
    for (final title in [
      'Insert image',
      'Insert table',
      'Add text',
      'Move logo into document',
      'Publish',
      'Appearance',
    ]) {
      expect(find.text(title), findsWidgets);
    }
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'owner team retains real credential controls and client oversight',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final w = Workspace.preview();
      await tester.runAsync(() => seedWebsitePreview(w));
      addTearDown(w.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: practiceTheme(Brightness.light),
          home: Scaffold(body: TeamWorkspace(w)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Create a generator login'), findsOneWidget);
      await tester.tap(find.text('Team overview'));
      await tester.pumpAndSettle();
      expect(find.text('Client assignments & progress'), findsOneWidget);
      expect(find.text('Credits used'), findsOneWidget);
      expect(find.text('Token consumption'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  test('real generated JSON fills the chosen layout while saved documents stay intact', () {
    final source = <String, dynamic>{
      'id': 'P',
      'name': 'Nutrition plan',
      'style': {'templateId': 'clinical-v1'},
      'generatedOutput': {
        'days': [
          {
            'day': 'Monday',
            'meals': [
              {
                'type': 'Breakfast',
                'items': [
                  {'name': 'Oats', 'quantity': '50 g'},
                ],
              },
            ],
          },
        ],
        'sections': {
          'shopping': ['Oats'],
          'followUp': 'Next week',
        },
      },
    };
    final before = jsonEncode(source);
    final result = editorPlan(source, {'name': 'Client name'});
    expect(label(result['documentPages']), contains('Oats'));
    expect(label(result['documentPages']), contains('50 g'));
    expect(label(result['documentPages']), contains('Client name'));
    expect(jsonEncode(source), before);
    final saved = {
      ...source,
      'documentPages': ['<h1>My exact saved layout</h1>'],
    };
    expect(editorPlan(saved, {})['documentPages'], saved['documentPages']);
  });
}
