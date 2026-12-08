import 'dart:io';

import 'package:dietograms/design.dart';
import 'package:dietograms/generation_testing.dart';
import 'package:dietograms/generator_tools.dart';
import 'package:dietograms/report.dart';
import 'package:dietograms/studio.dart';
import 'package:dietograms/workflow_test_plan.dart';
import 'package:dietograms/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sales_test.dart' show SalesMemory;

class NoWriteWorkspace extends SalesMemory {
  int writes = 0;
  @override
  Future<void> save(
    Map<String, Record?> changes,
    Map<String, int> expected,
  ) async {
    writes++;
    throw StateError('Unexpected practice write during a workflow test');
  }
}

NoWriteWorkspace practice() {
  final w = NoWriteWorkspace();
  w.put('clients/C1', {'id': 'C1', 'name': 'Test client', 'status': 'Active'});
  w.put('entitlements/current', {'credits': 20});
  return w;
}

void main() {
  testWidgets(
    'four test stages open an isolated editor without writes or charges',
    (tester) async {
      final w = practice();
      addTearDown(w.dispose);
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: practiceTheme(Brightness.light),
          home: GenerationTestScreen(
            w,
            w.get('clients/C1'),
            stageDuration: const Duration(milliseconds: 100),
          ),
        ),
      );
      expect(find.text('Stage 1 of 4'), findsOneWidget);
      for (var stage = 2; stage <= 4; stage++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Stage $stage of 4'), findsOneWidget);
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.byType(ReportEditor), findsOneWidget);
      expect(
        tester.widget<ReportEditor>(find.byType(ReportEditor)).testSession,
        isTrue,
      );
      expect(find.textContaining('Test output ·'), findsOneWidget);
      final dynamic editor = tester.state(find.byType(ReportEditor));
      final initialPdf = await tester.runAsync(
        () => editor.pdfBytes() as Future<dynamic>,
      );
      await tester.runAsync(
        () =>
            File('/tmp/dia-workflow-initial-output.pdf')
                .writeAsBytes(initialPdf),
      );
      editor.pages = <String>['<p>User edited this test document</p>'];
      expect((editor.exportPages as List).single, contains(workflowTestNotice));
      await editor.save();
      await tester.pumpAndSettle();
      expect(w.writes, 0);
      expect(w.get('entitlements/current')['credits'], 20);
      expect(w.list('plans'), isEmpty);
      final bytes = await tester.runAsync(
        () => editor.pdfBytes() as Future<dynamic>,
      );
      await tester.runAsync(
        () => File('/tmp/dia-workflow-test-output.pdf').writeAsBytes(bytes),
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'cancelling test stops all stages and leaves practice unchanged',
    (tester) async {
      final w = practice();
      addTearDown(w.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: practiceTheme(Brightness.light),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    openGenerationTest(context, w, w.get('clients/C1')),
                child: const Text('Start test'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Start test'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.scrollUntilVisible(
        find.text('Cancel test'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Cancel test'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 8));
      expect(find.byType(GenerationTestScreen), findsNothing);
      expect(find.byType(ReportEditor), findsNothing);
      expect(w.writes, 0);
      expect(w.get('entitlements/current')['credits'], 20);
    },
  );
  testWidgets(
    'editor can be tested without existing plans and templates stay isolated',
    (tester) async {
      final w = practice();
      addTearDown(w.dispose);
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: practiceTheme(Brightness.light),
          home: Scaffold(body: DietPlanEditorTab(w)),
        ),
      );
      await tester.tap(find.text('Open editor test'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open editor'));
      await tester.pumpAndSettle();
      expect(find.byType(ReportEditor), findsOneWidget);
      await tester.tap(find.text('Templates'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Weekly planner'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weekly planner'));
      await tester.pumpAndSettle();
      final editor = tester.widget<ReportEditor>(find.byType(ReportEditor));
      expect(editor.testSession, isTrue);
      expect(editor.plan['workflowTest'], isTrue);
      expect(label(editor.plan['documentPages']), contains(workflowTestNotice));
      expect(w.writes, 0);
      expect(w.list('plans'), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Create page exposes a test run before completing questionnaire',
    (tester) async {
      final w = practice();
      addTearDown(w.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: practiceTheme(Brightness.light),
          home: Scaffold(body: IntakeStudio(w, initialClientId: 'C1')),
        ),
      );
      await tester.pumpAndSettle();
      final start = find.widgetWithText(OutlinedButton, 'Run generation test');
      await tester.ensureVisible(start);
      await tester.pumpAndSettle();
      expect(tester.widget<OutlinedButton>(start).onPressed, isNotNull);
      await tester.tap(start);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Start test'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Stage 1 of 4'), findsOneWidget);
      expect(w.writes, 0);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump();
    },
  );
  test('repository rejects test outputs before any persistence', () async {
    final w = Workspace.preview();
    addTearDown(w.dispose);
    await expectLater(
      w.save({
        'plans/TEST': {'workflowTest': true},
      }, {}),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('Workflow test output'),
        ),
      ),
    );
  });
}
