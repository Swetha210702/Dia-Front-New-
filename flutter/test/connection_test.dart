import 'dart:async';

import 'package:dietograms/connection.dart';
import 'package:dietograms/forms.dart';
import 'package:dietograms/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'initial session check times out once and accepts a late result',
    () async {
      final source = StreamController<String>();
      final events = <String>[], errors = <Object>[];
      final listener = initialResponseTimeout(
        source.stream,
        timeout: const Duration(milliseconds: 20),
      ).listen(events.add, onError: errors.add);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(errors.single, isA<TimeoutException>());
      source.add('signed-in');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(events, ['signed-in']);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(errors.length, 1);
      await listener.cancel();
      await source.close();
    },
  );
  test('a successful empty session does not time out later', () async {
    final source = StreamController<String?>();
    final errors = <Object>[];
    final listener = initialResponseTimeout(
      source.stream,
      timeout: const Duration(milliseconds: 20),
    ).listen((_) {}, onError: errors.add);
    source.add(null);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(errors, isEmpty);
    await listener.cancel();
    await source.close();
  });
  test('cancelling a session removes its initial-response timer', () async {
    final source = StreamController<String>();
    final errors = <Object>[];
    final listener = initialResponseTimeout(
      source.stream,
      timeout: const Duration(milliseconds: 20),
    ).listen((_) {}, onError: errors.add);
    await listener.cancel();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(errors, isEmpty);
    await source.close();
  });
  testWidgets(
    'slow saves return a pending-confirmation message and do not retry',
    (tester) async {
      final pending = Completer<void>();
      bool? confirmed;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () async {
                  confirmed = await persist(
                    context,
                    pending.future,
                    timeout: const Duration(seconds: 2),
                  );
                },
                child: const Text('Save'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Save'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(confirmed, isFalse);
      expect(find.textContaining('Changes may still sync'), findsOneWidget);
      pending.complete();
      await tester.pump();
      expect(find.text('Saved to workspace'), findsNothing);
    },
  );
  testWidgets(
    'connection failure keeps the original sign-in with a retry action',
    (tester) async {
      var retries = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Login(
            connectionError: 'Connection unavailable',
            onRetryConnection: () => retries++,
          ),
        ),
      );
      await tester.ensureVisible(find.text('Retry connection'));
      await tester.tap(find.text('Retry connection'));
      expect(retries, 1);
      expect(find.text('Welcome to your workspace.'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).enabled,
        isFalse,
      );
    },
  );
}
