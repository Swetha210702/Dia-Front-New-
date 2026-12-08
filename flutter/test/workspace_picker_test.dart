import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dietograms/design.dart';
import 'package:dietograms/team.dart';
import 'package:dietograms/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'private setup waits for invite discovery before accepting a click',
    (tester) async {
      final stream = StreamController<List<Record>>();
      addTearDown(stream.close);
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkspaceAccessPicker(
              uid: 'owner-1',
              entries: stream.stream,
              onSelect: (id) => selected = id,
              onRetry: () {},
            ),
          ),
        ),
      );
      expect(find.text('My practice'), findsOneWidget);
      await tester.tap(find.text('My practice'));
      expect(selected, isNull);
      stream.add([]);
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('My practice'));
      expect(selected, 'owner-1');
    },
  );
  testWidgets(
    'stalled discovery times out, allows retry and recovers on a late result',
    (tester) async {
      final stream = StreamController<List<Record>>();
      addTearDown(stream.close);
      var retries = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkspaceAccessPicker(
              uid: 'owner-1',
              entries: stream.stream,
              timeout: const Duration(seconds: 2),
              onSelect: (_) {},
              onRetry: () => retries++,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.text('Checking shared workspaces…'), findsNothing);
      expect(find.textContaining('have not responded'), findsOneWidget);
      await tester.tap(find.text('Retry shared workspaces'));
      expect(retries, 1);
      stream.add([
        {'id': 'team-1', 'name': 'Shared practice'},
      ]);
      await tester.pump();
      await tester.pump();
      expect(find.text('Shared practice'), findsOneWidget);
      expect(find.textContaining('have not responded'), findsNothing);
    },
  );
  testWidgets(
    'permission errors are distinct and do not hide the private choice',
    (tester) async {
      final stream = StreamController<List<Record>>();
      addTearDown(stream.close);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkspaceAccessPicker(
              uid: 'owner-1',
              entries: stream.stream,
              onSelect: (_) {},
              onRetry: () {},
            ),
          ),
        ),
      );
      stream.addError(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      await tester.pump();
      await tester.pump();
      expect(
        find.textContaining('Publish the current Firestore rules'),
        findsOneWidget,
      );
      expect(find.text('My practice'), findsOneWidget);
      expect(find.text('Retry shared workspaces'), findsOneWidget);
    },
  );
  for (final width in [320.0, 1440.0]) {
    testWidgets('ready workspace choices fit a $width viewport', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final stream = StreamController<List<Record>>();
      addTearDown(stream.close);
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          theme: practiceTheme(Brightness.light),
          home: Scaffold(
            body: WorkspaceAccessPicker(
              uid: 'owner-1',
              entries: stream.stream,
              onSelect: (id) => selected = id,
              onRetry: () {},
            ),
          ),
        ),
      );
      stream.add([
        {'id': 'owner-1', 'name': 'Duplicate owner'},
        {'id': 'team-1', 'name': 'A shared nutrition practice'},
      ]);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('Duplicate owner'), findsNothing);
      await tester.tap(find.text('A shared nutrition practice'));
      expect(selected, 'team-1');
      expect(tester.takeException(), isNull);
    });
  }
}
