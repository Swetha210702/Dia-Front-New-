import 'package:dietograms/design.dart';
import 'package:dietograms/screens.dart';
import 'package:dietograms/shell.dart';
import 'package:dietograms/team.dart';
import 'package:dietograms/sales.dart';
import 'package:dietograms/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('role permissions separate clinical work from owner administration', () {
    final owner = Workspace.preview();
    final sales = Workspace.preview(salesAssociate: true);
    addTearDown(owner.dispose);
    addTearDown(sales.dispose);
    expect(owner.isOwner, isTrue);
    expect(sales.isOwner, isFalse);
    for (final route in [
      'dashboard',
      'clients',
      'plans',
      'create',
      'progress',
      'analysis',
      'notifications',
      'settings',
      'report-editor',
    ]) {
      expect(sales.canOpen(route), isTrue);
    }
    for (final route in [
      'billing',
      'subscription',
      'team',
      'sales',
      'employees',
      'unknown',
    ]) {
      expect(sales.canOpen(route), isFalse);
      expect(
        owner.canOpen(route),
        !['sales', 'generators', 'usage'].contains(route),
      );
    }
    expect(
      sales.readableCollections,
      containsAll(['clients', 'assessments', 'plans', 'generations']),
    );
    for (final path in [
      'settings/profile',
      'members/user',
      'invoices/id',
      'trash/id',
      'entitlements/current',
      'employees/user',
      'salesTargets/user_2026-11',
      'salesPayments/payment',
    ]) {
      expect(sales.canWrite(path), isFalse);
    }
    expect(sales.canWrite('clients/id'), isTrue);
    expect(sales.canWrite('assessments/id'), isTrue);
    expect(sales.canWrite('plans/id'), isTrue);
  });

  for (final width in [320.0, 390.0, 768.0, 1440.0]) {
    testWidgets('sales shell hides owner screens and blocks routes at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final workspace = Workspace.preview(salesAssociate: true);
      addTearDown(workspace.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: practiceTheme(Brightness.light),
          home: PracticeShell(
            workspace: workspace,
            dark: false,
            toggle: () {},
            signOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your practice starts here.'), findsOneWidget);
      expect(find.byType(Billing, skipOffstage: false), findsNothing);
      expect(find.byType(SettingsScreen, skipOffstage: false), findsNothing);
      expect(find.byType(TeamAccess, skipOffstage: false), findsNothing);
      expect(find.byType(Subscription, skipOffstage: false), findsNothing);
      for (final path in ['/billing', '/subscription', '/team', '/employees']) {
        await (tester.state(find.byType(PracticeShell))
                as WidgetsBindingObserver)
            .didPushRouteInformation(RouteInformation(uri: Uri.parse(path)));
        await tester.pumpAndSettle();
        expect(find.text('Your practice starts here.'), findsOneWidget);
      }
      expect(
        find.byType(OwnerActivitySummary, skipOffstage: false),
        findsNothing,
      );
      expect(find.byType(SalesWorkspace, skipOffstage: false), findsNothing);
      expect(find.byType(EmployeePortal, skipOffstage: false), findsNothing);

      if (width < 761) {
        await tester.tap(find.byTooltip('Open navigation'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Team access'), findsNothing);
      expect(find.text('Sales & follow-ups'), findsNothing);
      expect(find.text('Employee portal'), findsNothing);
      expect(workspace.readableCollections, isNot(contains('salesLeads')));
      expect(workspace.canWrite('salesLeads/id'), isFalse);
      expect(find.text('Subscription & credits'), findsNothing);
      expect(find.text('Billing'), findsNothing);
      expect(find.text('Clients'), findsWidgets);
      expect(find.text('Create diet plan'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('owner sees team administration and billing', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final workspace = Workspace.preview();
    addTearDown(workspace.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: practiceTheme(Brightness.light),
        home: PracticeShell(
          workspace: workspace,
          dark: false,
          toggle: () {},
          signOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Billing'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Team access'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Team access'));
    await tester.pumpAndSettle();
    expect(
      find.text('Create generator logins and manage access to your practice.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Preview only — this creates a sample member, not a real sign-in account.',
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
