import 'package:dietograms/main.dart';
import 'package:flutter/material.dart';
import 'package:dietograms/forms.dart';
import 'package:dietograms/report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('sign-in validates empty credentials locally', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Login()));
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    expect(find.text('Enter your email address and password.'), findsOneWidget);
  });

  test('validates intake measurement and time boundaries', () {
    const age = Field('age', 'Age', min: 1, max: 120, whole: true);
    expect(age.validate('21'), isNull);
    expect(age.validate('21.5'), isNotNull);
    expect(age.validate('NaN'), isNotNull);
    expect(age.validate('121'), isNotNull);
    const time = Field('wakeTime', 'Wake-up time', time: true);
    expect(time.validate('06:20'), isNull);
    expect(time.validate('26:00'), isNotNull);
    expect(time.validate(''), isNotNull);
  });

  test('preserves report pages and table markup from Firestore', () {
    final pages = [
      '<h1>Report</h1>',
      '<table><tr><td>Breakfast</td></tr></table>',
    ];
    expect(reportPages({'documentPages': pages}), pages);
    expect(
      reportPages({
        'documentHtml': '<article><p>Notes</p><div class="report-footer">Footer</div></article>',
      }),
      ['<p>Notes</p>'],
    );
  });
}
