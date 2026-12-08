import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dietograms/design.dart';
import 'package:dietograms/workspace.dart';

import 'support/website_preview.dart';

import 'package:dietograms/shell.dart';
import 'package:dietograms/generator_tools.dart';
import 'package:dietograms/screens.dart';
import 'package:dietograms/report.dart';
import 'package:dietograms/automation.dart';

void main() {
  test(
    'generator notification receipt never changes owner read status',
    () async {
      final w = Workspace.preview(salesAssociate: true);
      addTearDown(w.dispose);
      w.applyPreview({
        'notificationReads/N1': {'id': 'N1', 'read': false},
      });
      final path = notificationReadPath(w, 'N1');
      await w.save({
        path: notificationReadPayload(w, 'N1', true),
      }, w.revisions());
      expect(w.get(path)['read'], true);
      expect(w.get('notificationReads/N1')['read'], false);
      expect(w.get(path)['actorId'], w.uid);
    },
  );
  testWidgets('generator sees own account and website notification detail', (
    tester,
  ) async {
    final w = Workspace.preview(salesAssociate: true);
    addTearDown(w.dispose);
    w.applyPreview({
      'notifications/N1': {
        'id': 'N1',
        'title': 'Review ready',
        'detail': 'Please review the client plan.',
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: practiceTheme(Brightness.light),
        home: Scaffold(body: PersonalSettings(w)),
      ),
    );
    expect(find.text('generator@example.invalid'), findsOneWidget);
    expect(find.text('Sample generator'), findsOneWidget);
    expect(find.text('owner@example.invalid'), findsNothing);
    await tester.pumpWidget(
      MaterialApp(
        theme: practiceTheme(Brightness.light),
        home: Scaffold(body: Notifications(w)),
      ),
    );
    expect(find.text('Please review the client plan.'), findsOneWidget);
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    expect(w.get(notificationReadPath(w, 'N1'))['read'], true);
    expect(w.get('notificationReads/N1'), isEmpty);
  });
  for (final width in [320.0, 390.0, 768.0, 1440.0]) {
    testWidgets('generator editor and personal pages fit $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final owner = Workspace.preview();
      await tester.runAsync(() => seedWebsitePreview(owner));
      final w = owner.previewAs(true);
      addTearDown(owner.dispose);
      addTearDown(w.dispose);
      Future<void> show(String route) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          MaterialApp(
            theme: practiceTheme(Brightness.light),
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
        expect(tester.takeException(), isNull);
      }

      await show('report-editor');
      expect(find.byType(DietPlanEditorTab), findsOneWidget);
      await tester.tap(
        find
            .descendant(
              of: find.byType(DietPlanEditorTab),
              matching: find.byType(ListTile),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReportEditor), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Dispose the pushed editor before checking the next shell.
      await show('settings');
      expect(find.byType(PersonalSettings), findsOneWidget);
      expect(find.byType(SettingsScreen), findsNothing);
      await show('notifications');
      expect(find.byType(FollowUpSettings), findsNothing);
      await show('analysis');
      expect(find.text('Current subscription:'), findsNothing);
      expect(
        find.text(
          'Payment totals are available from confirmed invoice records only.',
        ),
        findsNothing,
      );
    });
  }
}
