import 'package:dietograms/document_table.dart';
import 'package:dietograms/rich_document.dart';
import 'package:dietograms/design.dart';
import 'package:dietograms/screens.dart';
import 'package:dietograms/shell.dart';
import 'package:dietograms/studio.dart';
import 'package:dietograms/report.dart';
import 'package:dietograms/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

import 'sales_test.dart' show SalesMemory;

Record completeAnswers() => {
  'clientName': 'Alex',
  'gymName': 'Training club',
  'age': 30,
  'gender': 'Female',
  'height': 165,
  'weight': 65,
  'goal': 'Weight loss',
  'wakeTime': '07:00',
  'sleepTime': '22:00',
  'occupation': 'Work from home',
  'occupationalSchedule': '09:00–17:00',
  'lifestyle': 'Moderate',
  'workoutRoutine': 'Walk 30 minutes at 18:00',
  'medicalHistory': 'None',
  'medications': 'None',
  'procedures': 'None',
  'supplements': 'None',
  'supplementSuggestions': 'No',
  'breakfastRecall': 'Oats at 08:00',
  'lunchRecall': 'Rice at 13:00',
  'dinnerRecall': 'Vegetables at 19:00',
  'snacksRecall': 'None',
  'allergies': 'None',
  'dietPreference': 'Veg',
};
SalesMemory practice() {
  final w = SalesMemory();
  w.put('clients/C1', {
    'id': 'C1',
    'name': 'Alex',
    'age': 30,
    'gender': 'Female',
    'height': 165,
    'weight': 65,
    'target': 60,
    'goal': 'Weight loss',
    'diet': 'Vegetarian',
    'activity': 'Moderate',
    'status': 'Active',
    'email': 'alex@example.invalid',
    'notes': 'Follow up next month',
  });
  w.put('assessments/C1', {
    'id': 'C1',
    'step': 0,
    'answers': completeAnswers(),
  });
  return w;
}

Future<void> show(
  WidgetTester tester,
  Widget screen, {
  double width = 1100,
}) async {
  tester.view.physicalSize = Size(width, 1000);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    MaterialApp(
      theme: practiceTheme(Brightness.light),
      home: Scaffold(body: screen),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await (FontLoader('Manrope')
          ..addFont(rootBundle.load('assets/manrope-400.ttf'))
          ..addFont(rootBundle.load('assets/manrope-600.ttf'))
          ..addFont(rootBundle.load('assets/manrope-700.ttf')))
        .load();
  });
  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.clearAllTestValues();
  });
  test('selected-text formatting survives insertion without formatting adjacent text', () {
    final c = DocumentTextController('<p>Hello world</p>');
    addTearDown(c.dispose);
    c.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    c.format('font-weight', 'bold');
    expect(
      c.toHtml(),
      contains('<span style="font-weight:bold">Hello</span> world'),
    );
    c.value = const TextEditingValue(
      text: 'Hello world!',
      selection: TextSelection.collapsed(offset: 12),
    );
    expect(c.attributes.last['font-weight'], isNull);
    expect(c.toHtml(), contains('world!'));
    c.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    c.clearFormatting();
    expect(c.toHtml(), 'Hello world!');
  });
  test('published preview keeps inline colour, highlight and emphasis', () {
    final controller = DocumentTextController(
      '<p style="color:#123456"><strong>Important</strong><span style="background-color:#ffff00"> note</span></p>',
    );
    addTearDown(controller.dispose);
    expect(controller.toHtml(), contains('color:#123456'));
    expect(controller.toHtml(), contains('background-color:#ffff00'));
    expect(controller.attributes.first['font-weight'], 'bold');
  });
  test(
    'table merge/split and row/column editing preserve existing content',
    () {
      var grid = DocumentTableGrid(
        html
            .parseFragment(
              '<table><tr><td>A</td><td>B</td></tr><tr><td>C</td><td>D</td></tr></table>',
            )
            .children
            .first,
      );
      expect(grid.mergeRight(0, 0), isTrue);
      expect(grid.toElement().outerHtml, contains('colspan="2"'));
      grid = DocumentTableGrid(grid.toElement());
      expect(grid.columnCount, 2);
      expect(grid.at(0, 1)!.element.text, 'AB');
      grid.split(0, 0);
      grid.insertRow(1);
      grid.insertColumn(1);
      grid.deleteRow(1);
      grid.deleteColumn(1);
      final text = grid.toElement().text;
      expect(text, contains('AB'));
      expect(text, contains('C'));
      expect(text, contains('D'));
    },
  );
  test(
    'row-spanning cells retain coverage through row insertion and removal',
    () {
      final grid = DocumentTableGrid(
        html
            .parseFragment(
              '<table><tr><td rowspan="2">A</td><td>B</td></tr><tr><td>C</td></tr></table>',
            )
            .children
            .first,
      );
      grid.insertRow(1);
      expect(grid.at(2, 0)!.rows, 3);
      grid.deleteRow(0);
      expect(grid.at(0, 0)!.element.text, 'A');
      expect(grid.at(1, 1)!.element.text, 'C');
    },
  );
  test('page breaks preserve nested blocks and tables on both sides', () {
    final parts = splitDocumentAtMarker(
      html.parseFragment(
        '<div><h1>First</h1><p>Before</p><hr data-dia-page-break="true"><p>After</p><table><tr><td>Saved cell</td></tr></table></div>',
      ),
    );
    expect(parts.first, contains('Before'));
    expect(parts.first, isNot(contains('After')));
    expect(parts.last, contains('Saved cell'));
    expect(parts.last, contains('After'));
    expect(parts.join(), isNot(contains('data-dia-page-break')));
  });
  testWidgets('PDF export preserves a merged table and produces a document', (
    tester,
  ) async {
    final w = practice();
    addTearDown(w.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await show(
      tester,
      ReportEditor(w, {
        'id': 'P1',
        'clientId': 'C1',
        'name': 'Export check',
        'status': 'Draft',
        'documentPages': [
          '<div><h1>Nutrition plan</h1><p><strong>Review</strong> portions before publishing.</p><table><tr><th colspan="2">Meal guide</th></tr><tr><td>Breakfast</td><td>Oats</td></tr></table></div>',
        ],
      }),
    );
    final dynamic editor = tester.state(find.byType(ReportEditor));
    final dynamic bytes = await tester.runAsync(
      () => editor.pdfBytes() as Future<dynamic>,
    );
    expect(bytes.take(4).toList(), [37, 80, 68, 70]);
    expect(bytes.length, greaterThan(1000));
  });
  testWidgets('all seven client tabs show their original sections', (
    tester,
  ) async {
    final w = practice();
    addTearDown(w.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await show(tester, Clients(w, initialClientId: 'C1'));
    for (final title in [
      'Overview',
      'Client details',
      'Questionnaire',
      'Diet plans',
      'Plan history',
      'Progress',
      'Notes',
    ]) {
      expect(find.widgetWithText(ChoiceChip, title), findsOneWidget);
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, title));
      await tester.tap(find.widgetWithText(ChoiceChip, title));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Follow up next month'), findsOneWidget);
  });
  testWidgets(
    'assessment saves the next stage before showing it and resets consent',
    (tester) async {
      final w = practice();
      addTearDown(w.dispose);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await show(tester, IntakeStudio(w, initialClientId: 'C1'));
      expect(
        find.text('Questionnaire for a customised diet plan'),
        findsOneWidget,
      );
      final next = find.widgetWithText(FilledButton, 'Save & continue');
      await tester.drag(find.byType(ListView).first, const Offset(0, -2200));
      await tester.pumpAndSettle();
      await tester.ensureVisible(next);
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(w.get('assessments/C1')['step'], 1);
      expect(
        record(w.get('assessments/C1')['answers'])['privacyConsent'],
        isFalse,
      );
      expect(find.text('2. Routine and lifestyle'), findsOneWidget);
    },
  );
  testWidgets(
    'review settings update client details only with explicit opt-in',
    (tester) async {
      final w = practice();
      w.put('assessments/C1', {
        'id': 'C1',
        'step': 4,
        'answers': {...completeAnswers(), 'weight': 64},
      });
      addTearDown(w.dispose);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await show(tester, IntakeStudio(w, initialClientId: 'C1'));
      final save = find.widgetWithText(OutlinedButton, 'Save questionnaire');
      await tester.drag(find.byType(ListView).first, const Offset(0, -3500));
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(tester.element(save), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(w.get('clients/C1')['weight'], 65);
      final opt = find.text(
        'Also save updated questionnaire details to the client record',
      );
      await Scrollable.ensureVisible(tester.element(opt), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(opt);
      await tester.pump();
      await tester.drag(find.byType(ListView).first, const Offset(0, -3500));
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(tester.element(save), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(w.get('clients/C1')['weight'], 64);
    },
  );
  for (final route in [
    '/diet-plans',
    '/subscriptions',
    '/generation-history',
  ]) {
    testWidgets('old route $route opens its destination rather than Overview', (
      tester,
    ) async {
      final w = practice();
      addTearDown(w.dispose);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await show(
        tester,
        PracticeShell(workspace: w, dark: false, toggle: () {}, signOut: () {}),
      );
      await (tester.state(find.byType(PracticeShell)) as WidgetsBindingObserver)
          .didPushRouteInformation(RouteInformation(uri: Uri.parse(route)));
      await tester.pumpAndSettle();
      final index = route == '/diet-plans'
          ? 2
          : route == '/subscriptions'
          ? 6
          : 5;
      expect(
        tester.widget<IndexedStack>(find.byType(IndexedStack).first).index,
        index,
      );
    });
  }
  testWidgets(
    'direct report text supports editing on a small page without overflow',
    (tester) async {
      final w = practice();
      addTearDown(w.dispose);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await show(
        tester,
        ReportEditor(w, {
          'id': 'P1',
          'clientId': 'C1',
          'name': 'Alex plan',
          'status': 'Draft',
          'documentPages': ['<p>Review this plan</p>'],
        }),
        width: 390,
      );
      final field = find.byType(TextField);
      await tester.ensureVisible(field.first);
      await tester.tap(field.first);
      await tester.pumpAndSettle();
      await tester.enterText(field.first, 'Updated plan notes');
      await tester.pump();
      expect(find.byTooltip('Bold'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
