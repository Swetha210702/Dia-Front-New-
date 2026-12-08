import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;
import 'package:dietograms/design.dart';
import 'package:dietograms/brand.dart';
import 'package:dietograms/document_content.dart';
import 'package:dietograms/document_table.dart';
import 'package:dietograms/report.dart';
import 'package:dietograms/shell.dart';
import 'package:dietograms/workflow_test_plan.dart';
import 'package:dietograms/workspace.dart';

import 'support/website_preview.dart';

void main() {
  for (final (width, scale, generator) in [
    (320.0, 1.5, false),
    (393.0, 1.0, false),
    (768.0, 1.3, false),
    (1440.0, 1.0, false),
    (320.0, 1.5, true),
    (393.0, 1.0, true),
    (768.0, 1.3, true),
  ]) {
    testWidgets(
      'all modules remain usable at $width with text scale $scale generator=$generator',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final w = Workspace.preview();
        await tester.runAsync(() => seedWebsitePreview(w));
        addTearDown(w.dispose);
        for (final route in destinations.map((d) => d.$3)) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            MaterialApp(
              theme: practiceTheme(Brightness.light),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: PracticeShell(
                workspace: w,
                dark: false,
                toggle: () {},
                signOut: () {},
                initialRoute: '/$route',
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '$route at $width / $scale',
          );
          final scroll = find.byType(ListView).first;
          await tester.drag(scroll, const Offset(0, -750));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Scrolled $route at $width / $scale',
          );
        }
      },
    );
  }
  test('long tables preserve all rows and rich-cell paragraph boundaries', () {
    final source =
        '<table><tr><th>Meal</th><th>Food</th></tr>${List.generate(80, (i) => '<tr><td>Meal $i</td><td><strong>Food $i</strong><p>Portion $i</p><p>Notes $i</p></td></tr>').join()}</table>';
    final grid = DocumentTableGrid(
      html.parseFragment(source).querySelector('table')!,
    );
    expect(grid.rowCount, 81);
    expect(grid.toElement().querySelectorAll('tr').length, 81);
    expect(
      documentCellText(grid.at(80, 1)!.element),
      'Food 79\nPortion 79\n\nNotes 79',
    );
    final exported = extractDocumentContent([source])
        .whereType<DocumentTable>()
        .single;
    expect(exported.rows.length, 80);
    expect(exported.rows.last.last, contains('Notes 79'));
  });
  testWidgets(
    'phone report has a single vertical document flow and visible actions',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final w = Workspace.preview();
      await tester.runAsync(() => seedWebsitePreview(w));
      addTearDown(w.dispose);
      final p = workflowTestPlan(w.list('clients').first);
      await tester.pumpWidget(
        MaterialApp(
          theme: practiceTheme(Brightness.light),
          home: ReportEditor(w, p, testSession: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('flowing-document-content')),
        findsOneWidget,
      );
      final document = find.byKey(const ValueKey('document-sheet'));
      expect(
        find.descendant(of: document, matching: find.byType(ListView)),
        findsNothing,
      );
      expect(
        find
            .descendant(
              of: document,
              matching: find.byType(SingleChildScrollView),
            )
            .evaluate()
            .every(
              (e) =>
                  (e.widget as SingleChildScrollView).scrollDirection ==
                  Axis.horizontal,
            ),
        isTrue,
      );
      final export = find.widgetWithText(OutlinedButton, 'Export PDF');
      expect(export.hitTestable(), findsOneWidget);
      expect(find.byType(DietogramsLogo), findsOneWidget);
      await tester.tap(find.byTooltip('Preview document'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Document element actions'), findsNothing);
      expect(find.byType(EditableText), findsNothing);
      await tester.tap(find.byTooltip('Edit document'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Document element actions'), findsWidgets);

      await tester.tap(find.byTooltip('Jump to page'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Page 2'));
      await tester.pumpAndSettle();
      expect(find.text('Page 2 of 3'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('document-table-scroll')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('large text stays inside editable table cells', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final source =
        '<table><tr><th>Meal</th><th>Food and portion</th><th>Notes</th><th>Energy</th></tr><tr><td>Breakfast</td><td>${List.filled(18, 'Long food description').join(' ')}</td><td>Review\nthese notes</td><td>400</td></tr></table>';
    await tester.pumpWidget(
      MaterialApp(
        theme: practiceTheme(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.6)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: DocumentTableEditor(
              source: source,
              editable: true,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('document-table-scroll')), findsOneWidget);
    for (final field in find.byType(EditableText).evaluate()) {
      final scroll = find.descendant(
        of: find.byWidget(field.widget),
        matching: find.byType(Scrollable),
      );
      if (scroll.evaluate().isNotEmpty) {
        final state = tester.state<ScrollableState>(scroll.first);
        expect(
          state.position.maxScrollExtent,
          lessThanOrEqualTo(1),
          reason: 'Editable cell must not hide lines',
        );
      }
    }
    expect(tester.takeException(), isNull);
  });
}
