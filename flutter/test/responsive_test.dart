import 'package:dietograms/automation.dart';
import 'package:dietograms/design.dart';
import 'package:dietograms/forms.dart';
import 'package:dietograms/screens.dart';
import 'package:dietograms/report.dart';
import 'package:dietograms/shell.dart';
import 'package:dietograms/studio.dart';
import 'package:dietograms/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class TestWorkspace extends Workspace {
  TestWorkspace() : super.preview();
  @override
  List<Record> list(String collection) => collection == 'clients'
      ? [
          {
            'id': 'DIA-1001',
            'name': 'Test Client',
            'status': 'Active',
            'goal': 'Weight loss',
          },
          {
            'id': 'DIA-1002',
            'name': 'Another Client',
            'status': 'Active',
            'goal': 'Muscle gain',
          },
        ]
      : [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('Manrope')
          ..addFont(rootBundle.load('assets/manrope-400.ttf'))
          ..addFont(rootBundle.load('assets/manrope-600.ttf'))
          ..addFont(rootBundle.load('assets/manrope-700.ttf')))
        .load();
  });
  for (final width in [320.0, 390.0, 768.0, 1440.0]) {
    testWidgets('workspace screens fit a $width pixel viewport', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = TestWorkspace();
      addTearDown(workspace.dispose);
      for (final screen in <Widget>[
        Dashboard(workspace, (_) {}),
        Clients(workspace),
        IntakeStudio(workspace),
        Plans(workspace),
        Progress(workspace),
        PracticeAnalysis(workspace),
        Subscription(workspace),
        Billing(workspace),
        Notifications(workspace),
        SettingsScreen(workspace),
        ReportEditor(workspace, {
          'id': 'PLAN-TEST',
          'name': 'Client report',
          'status': 'Draft',
          'clientId': 'DIA-1001',
          'documentPages': [
            '<h1>Client report</h1><table><tr><th>Meal</th><th>Food</th></tr><tr><td>Breakfast</td><td>Oats</td></tr></table>',
            '<p>Follow-up notes</p>',
          ],
        }),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: practiceTheme(Brightness.light),
            home: Scaffold(body: screen),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${screen.runtimeType} overflowed at $width',
        );
      }
    });
  }

  testWidgets('trigger time stays inside its card on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final workspace = TestWorkspace();
    addTearDown(workspace.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: practiceTheme(Brightness.light),
        home: Scaffold(body: ListView(children: [FollowUpSettings(workspace)])),
      ),
    );
    await tester.pumpAndSettle();
    final card = tester.getRect(find.byType(Card));
    final time = tester.getRect(find.widgetWithText(TextFormField, '09:00'));
    expect(time.left, greaterThanOrEqualTo(card.left));
    expect(time.right, lessThanOrEqualTo(card.right));
    expect(tester.takeException(), isNull);
  });

  testWidgets('mandatory intake fields fit a small phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: practiceTheme(Brightness.light),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Form(child: Fields(intake.first.$2, {})),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('native shell exposes analysis and responds to theme changes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final workspace = TestWorkspace();
    addTearDown(workspace.dispose);
    var toggled = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: practiceTheme(Brightness.dark),
        home: PracticeShell(
          workspace: workspace,
          dark: true,
          toggle: () => toggled = true,
          signOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Client & business analysis').first);
    await tester.pumpAndSettle();
    expect(find.text('Client goals'), findsOneWidget);
    await tester.tap(find.byTooltip('Light theme'));
    expect(toggled, isTrue);
    expect(tester.takeException(), isNull);
  });
}
