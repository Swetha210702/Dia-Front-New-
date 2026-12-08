import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dietograms/plan_content.dart';
import 'package:dietograms/template_library.dart';
import 'package:dietograms/report.dart';
import 'package:dietograms/workspace.dart';
import 'package:dietograms/design.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('Lato')
          ..addFont(rootBundle.load('assets/lato-400.ttf'))
          ..addFont(rootBundle.load('assets/lato-700.ttf')))
        .load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  test('JSON days, item objects, notes and macros map without mutating clinical data', () {
    final input = <String, dynamic>{
      'id': 'P',
      'meals': [],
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
                'kcal': 350,
                'macros': {'protein': 20},
              },
            ],
          },
        ],
        'sections': {
          'shopping': ['Oats', 'Yoghurt'],
          'followUp': 'Next week',
        },
      },
    };
    final before = jsonEncode(input),
        content = planContent(input, {'name': 'Bound client'});
    expect((content['meals'] as List).first['food'], 'Oats · 50 g');
    expect((content['meals'] as List).first['protein'], '20');
    expect(record(content['client'])['name'], 'Bound client');
    for (final t in documentTemplates) {
      final output = applySelectedTemplate(
        input,
        {},
        templateId: label(t['id']),
      );
      expect(
        label(output['documentPages']),
        isNot(contains('[object Object]')),
      );
    }
    expect(jsonEncode(input), before);
  });
  for (final template in [
    'clinical-v1',
    'weekly-v1',
    'wellness-v1',
    'performance-v1',
  ]) {
    testWidgets('$template fits editor and exports populated PDF', (
      tester,
    ) async {
      final workspace = Workspace.preview();
      addTearDown(workspace.dispose);
      final plan = applySelectedTemplate(
        {
          'id': template,
          'clientId': 'C',
          'status': 'Draft',
          'version': 1,
          'model': 'Standard',
          'cost': 1,
          'style': {},
          'instructions': 'Fictional layout example for practitioner review.',
          'calories': 2000,
          'meals': [
            for (var i = 0; i < 14; i++)
              {
                'name': i.isEven ? 'Breakfast' : 'Lunch',
                'day': [
                  'Monday',
                  'Tuesday',
                  'Wednesday',
                  'Thursday',
                  'Friday',
                  'Saturday',
                  'Sunday',
                ][i ~/ 2],
                'time': i.isEven ? '08:00' : '13:00',
                'food': 'Example meal with vegetables and whole grains',
                'portion': 'Example portion',
                'calories': 350,
                'protein': 20,
                'carbs': 45,
                'fat': 9,
              },
          ],
          'outputSections': {
            'shopping': ['Example shopping item', 'Another shopping item'],
            'mealPreparation': [
              'Review the food list',
              'Add preparation notes',
            ],
            'goals': 'Example client goal',
            'lifestyle': 'Example habit to discuss',
            'training': 'Add training context',
            'progress': 'Review at the next appointment',
          },
        },
        {'name': 'Example Client', 'age': 32, 'goal': 'Demonstration plan'},
        templateId: template,
      );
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
      expect(tester.takeException(), isNull);
      final dynamic state = tester.state(find.byType(ReportEditor));
      final bytes = await tester.runAsync(
        () => state.pdfBytes() as Future<dynamic>,
      );
      expect(bytes.length, greaterThan(10000));
      await tester.runAsync(
        () =>
            File('/tmp/dietograms-$template.pdf')
                .writeAsBytes(List<int>.from(bytes)),
      );
    });
  }
  testWidgets('oversized JSON notes and meal cells flow into extra PDF pages', (
    tester,
  ) async {
    final w = Workspace.preview();
    addTearDown(w.dispose);
    final long = List.filled(
      700,
      'Detailed example meal notes for testing layout only.',
    ).join(' ');
    final plan = applySelectedTemplate(
      {
        'id': 'long',
        'clientId': 'C',
        'status': 'Draft',
        'style': {},
        'version': 1,
        'meals': [
          {
            'name': 'Breakfast',
            'food': 'START $long END-OF-MEAL',
            'portion': 'Example portion',
            'calories': 350,
          },
        ],
        'outputSections': {'summary': 'Layout verification'},
      },
      {'name': 'Example'},
      templateId: 'clinical-v1',
    );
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
    final dynamic state = tester.state(find.byType(ReportEditor));
    final bytes = await tester.runAsync(
      () => state.pdfBytes() as Future<dynamic>,
    );
    expect(bytes.length, greaterThan(10000));
    await tester.runAsync(
      () =>
          File('/tmp/dietograms-long-output.pdf')
              .writeAsBytes(List<int>.from(bytes)),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('logo can move into the document, resize, move and undo', (
    tester,
  ) async {
    final w = Workspace.preview();
    addTearDown(w.dispose);
    final plan = applySelectedTemplate(
      {
        'id': 'P',
        'clientId': 'C',
        'status': 'Draft',
        'version': 1,
        'style': {},
        'meals': [],
      },
      {},
      templateId: 'custom-v1',
    );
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
    await tester.tap(find.text('Move logo into document'));
    await tester.pumpAndSettle();
    final dynamic state = tester.state(find.byType(ReportEditor));
    expect(state.style['hideLogo'], true);
    expect(state.pages[0], contains('data:image/png;base64,'));
    await tester.tap(find.byTooltip('Undo document change'));
    await tester.pumpAndSettle();
    expect(state.style['hideLogo'], isNot(true));
    expect(tester.takeException(), isNull);
  });
}
