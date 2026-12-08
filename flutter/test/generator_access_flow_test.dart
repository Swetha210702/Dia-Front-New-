import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dietograms/team.dart';
import 'package:dietograms/workspace.dart';
import 'package:dietograms/main.dart' show requiresOwnerSetup;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> openGrant(
  WidgetTester tester,
  Future<void> Function(String, String) save,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<bool>(
              context: context,
              barrierDismissible: false,
              builder: (_) =>
                  GeneratorAccessDialog(ownerUid: 'owner', onSave: save),
            ),
            child: const Text('Add user'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Add user'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).at(0), 'Pat');
  await tester.enterText(find.byType(TextFormField).at(1), 'generator-uid');
}

void main() {
  test('an invited generator opens the assigned practice, including an account with its own empty practice', () {
    expect(
      preferredGeneratorWorkspace('generator', [
        {'id': 'generator'},
        {'id': 'practice-owner'},
      ]),
      'practice-owner',
    );
    expect(preferredGeneratorWorkspace('owner', []), isNull);
    expect(
      preferredGeneratorWorkspace('generator', [
        {'id': 'first-owner'},
        {'id': 'second-owner'},
      ]),
      isNull,
    );
    final generator = Workspace.preview(salesAssociate: true);
    final owner = Workspace.preview();
    addTearDown(generator.dispose);
    addTearDown(owner.dispose);
    expect(requiresOwnerSetup(generator), isFalse);
    expect(requiresOwnerSetup(owner), isTrue);
  });

  testWidgets(
    'one grant stays pending until Firebase confirms and cannot submit twice',
    (tester) async {
      final confirmation = Completer<void>();
      var writes = 0;
      await openGrant(tester, (uid, name) {
        expect(uid, 'generator-uid');
        expect(name, 'Pat');
        writes++;
        return confirmation.future;
      });
      await tester.tap(find.text('Grant access'));
      await tester.pump();
      expect(writes, 1);
      expect(find.byType(GeneratorAccessDialog), findsOneWidget);
      await tester.tap(find.text('Saving…'));
      await tester.pump(const Duration(seconds: 16));
      expect(writes, 1);
      expect(
        find.textContaining('you do not need to add the user again'),
        findsOneWidget,
      );
      confirmation.complete();
      await tester.pumpAndSettle();
      expect(find.byType(GeneratorAccessDialog), findsNothing);
    },
  );

  testWidgets(
    'denied grant retains entered values and exposes the actual Firebase failure',
    (tester) async {
      var attempts = 0;
      await openGrant(tester, (_, _) async {
        attempts++;
        if (attempts == 1) {
          throw FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          );
        }
      });
      await tester.tap(find.text('Grant access'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Firebase denied this save'), findsOneWidget);
      expect(find.text('Pat'), findsOneWidget);
      expect(find.text('generator-uid'), findsOneWidget);
      await tester.tap(find.text('Grant access'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.byType(GeneratorAccessDialog), findsNothing);
    },
  );
}
