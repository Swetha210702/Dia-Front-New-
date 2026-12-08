import 'support/business_fixtures.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dietograms/workspace.dart';
import 'package:dietograms/design.dart';

import 'support/website_preview.dart';

import 'package:dietograms/business_data.dart';
import 'package:dietograms/website_business.dart';
import 'package:dietograms/website_dashboard.dart';
import 'package:dietograms/website_plans.dart';
import 'package:dietograms/shell.dart';
import 'package:dietograms/report.dart';
import 'package:dietograms/generator_monitor.dart';
import 'package:dietograms/generator_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'website sample records, tiers and token attribution are preserved in Dart',
    () async {
      final w = Workspace.preview();
      addTearDown(w.dispose);
      await seedWebsitePreview(w);
      expect(w.list('plans').length, 3);
      expect(w.list('clients').length, 2);
      final usage = Consumption(w.list('usageEvents'));
      expect(usage.total, 16000);
      expect(usage.cached, 1500);
      expect(usage.credits, 8);
      expect(
        Consumption(w.list('usageEvents'), actor: 'demo-associate-1').total,
        6000,
      );
      sampleSubscription(w, 'Pro');
      expect(w.get('entitlements/current')['credits'], 1000);
      final p = samplePlan(
        w,
        clientId: 'DEMO-1001',
        actorId: 'demo-associate-1',
      );
      expect(w.get('entitlements/current')['credits'], 999);
      expect(p['model'], 'Pro');
      expect(p['status'], 'Draft');
      expect(
        w
            .list('usageEvents')
            .where((e) => e['planId'] == p['id'])
            .single['actorId'],
        'demo-associate-1',
      );
      expect(w.list('invoices').single['demo'], true);
      sampleTopUp(w);
      expect(w.get('entitlements/current')['credits'], 1009);
      expect(w.list('invoices').length, 2);
    },
  );
  test('associate role retains clinical work plus own usage and denies administration', () async {
    final owner = Workspace.preview();
    await seedWebsitePreview(owner);
    final sales = owner.previewAs(true);
    addTearDown(owner.dispose);
    addTearDown(sales.dispose);
    expect(sales.uid, 'demo-associate-1');
    expect(sales.isOwner, false);
    expect(sales.canOpen('credits'), true);
    for (final route in [
      'generators',
      'team',
      'employees',
      'billing',
      'subscription',
    ]) {
      expect(sales.canOpen(route), false);
    }
    expect(() => sampleSubscription(sales, 'Pro'), throwsStateError);
    expect(
      () =>
          samplePlan(sales, clientId: 'DEMO-1001', actorId: 'demo-associate-2'),
      throwsStateError,
    );
    await expectLater(
      sales.save({'usageEvents/forged': {}}, {}),
      throwsStateError,
    );
  });
  test('fixture workspaces cannot create real Firebase credentials', () async {
    final w = Workspace.preview();
    addTearDown(w.dispose);
    await seedWebsitePreview(w);
    await expectLater(
      createAssociate(
        w,
        name: 'Example colleague',
        email: 'example@example.invalid',
        password: 'Example-test-only-123!',
      ),
      throwsStateError,
    );
  });
  for (final width in [320.0, 390.0, 768.0, 1440.0]) {
    for (final route in [
      'dashboard',
      'plans',
      'usage',
      'generators',
      'subscription',
      'billing',
      'team',
    ]) {
      testWidgets('latest website $route fits width $width', (tester) async {
        tester.view.physicalSize = Size(width, 1100);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final w = Workspace.preview();
        await tester.runAsync(() => seedWebsitePreview(w));
        addTearDown(w.dispose);
        final page = switch (route) {
          'dashboard' => WebsiteDashboard(w, (_) {}),
          'plans' => WebsitePlans(w, onCreate: () {}),
          'usage' => WebsiteUsage(w),
          'generators' => GeneratorMonitor(w),
          'subscription' => WebsiteSubscription(w),
          'billing' => WebsiteBilling(w),
          _ => WebsiteTeam(w),
        };
        await tester.pumpWidget(
          MaterialApp(
            theme: practiceTheme(Brightness.light),
            home: Scaffold(body: page),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
  testWidgets('associate usage does not show another associate ledger', (
    tester,
  ) async {
    final w = Workspace.preview(salesAssociate: true);
    await tester.runAsync(() => seedWebsitePreview(w));
    addTearDown(w.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: practiceTheme(Brightness.light),
        home: Scaffold(body: WebsiteUsage(w)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Casey Patel'), findsNothing);
    expect(find.text('Jordan Lee'), findsOneWidget);
    expect(
      find.text('Your generation usage, by model and plan.'),
      findsOneWidget,
    );
  });
  testWidgets('shell keeps the approved module order and native Lato theme', (
    tester,
  ) async {
    final w = Workspace.preview();
    await tester.runAsync(() => seedWebsitePreview(w));
    addTearDown(w.dispose);
    tester.view.physicalSize = const Size(1440, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: practiceTheme(Brightness.light),
        home: PracticeShell(
          workspace: w,
          dark: false,
          toggle: () {},
          signOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(destinations.map((d) => d.$3), [
      'dashboard',
      'clients',
      'plans',
      'create',
      'progress',
      'analysis',
      'subscription',
      'billing',
      'notifications',
      'settings',
      'credits',
      'team',
      'report-editor',
    ]);
    expect(find.text('Workspace'), findsNothing);
    expect(find.byIcon(Icons.notifications_outlined), findsWidgets);
    expect(
      practiceTheme(Brightness.light).textTheme.bodyMedium?.fontFamily,
      'Lato',
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'production subscription screen never simulates checkout or grants credits',
    (tester) async {
      final w = Workspace.preview();
      addTearDown(w.dispose);
      await tester.runAsync(() => seedWebsitePreview(w));
      await tester.pumpWidget(
        MaterialApp(
          theme: practiceTheme(Brightness.light),
          home: Scaffold(body: WebsiteSubscription(w)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Confirm sample subscription'), findsNothing);
      expect(find.text('Try Pro'), findsNothing);
      final button = find.widgetWithText(FilledButton, 'Choose Pro');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Review subscription'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Continue to payment'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(w.get('entitlements/current')['credits'], 0);
      expect(w.list('invoices'), isEmpty);
    },
  );
  testWidgets('Lato PDF export embeds fonts for the approved sample reports', (
    tester,
  ) async {
    final w = Workspace.preview();
    await tester.runAsync(() => seedWebsitePreview(w));
    addTearDown(w.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: practiceTheme(Brightness.light),
        home: ReportEditor(w, w.list('plans').first),
      ),
    );
    await tester.pumpAndSettle();
    final dynamic editor = tester.state(find.byType(ReportEditor));
    final dynamic bytes = await tester.runAsync(
      () => editor.pdfBytes() as Future<dynamic>,
    );
    expect(bytes.take(4).toList(), [37, 80, 68, 70]);
    expect(bytes.length, greaterThan(10000));
    expect(tester.takeException(), isNull);
  });
  test('generator workload follows owner assignments while all practice clients remain accessible', () async {
    final w = Workspace.preview();
    await seedWebsitePreview(w);
    addTearDown(w.dispose);
    final first = GeneratorStats(w, actor: 'demo-associate-1');
    expect(first.clients.length, 1);
    expect(first.usage.total, 6000);
    expect(first.generated, 1);
    expect(first.checkins, 2);
    expect(progressFor(w, 'DEMO-1001')['change'], -.5);
    await assignClientGenerator(w, 'DEMO-1001', 'demo-associate-2');
    expect(GeneratorStats(w, actor: 'demo-associate-2').clients.length, 2);
    expect(GeneratorStats(w, actor: 'demo-associate-1').generated, 1);
    final generator = w.previewAs(true);
    addTearDown(generator.dispose);
    expect(generator.list('clients').length, 2);
    await expectLater(
      assignClientGenerator(generator, 'DEMO-1001', ''),
      throwsStateError,
    );
    expect(generator.canOpen('generators'), false);
    expect(generator.canOpen('clients'), true);
  });
}
