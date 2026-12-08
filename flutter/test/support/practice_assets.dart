import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A settled animation does not guarantee asynchronous image decoding finished.
Future<void> settlePracticeAssets(WidgetTester tester) async {
  final context = tester.element(find.byType(MaterialApp).first);
  await tester.runAsync(
    () => precacheImage(
      const AssetImage('assets/dietograms-logo.png'),
      context,
      onError: (error, stack) =>
          Error.throwWithStackTrace(error, stack ?? StackTrace.current),
    ),
  );
  await tester.pumpAndSettle();
}
