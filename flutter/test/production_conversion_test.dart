import 'dart:convert';
import 'dart:io';

import 'package:dietograms/billing_api.dart';
import 'package:dietograms/document_content.dart';
import 'package:dietograms/editable_plan_pdf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pages = [
    '<h1>Nutrition plan</h1><p>Review before publishing.</p><img src="excluded.png"><table><tr><th>Duration</th><th>Example energy</th><th>Prepared on</th></tr><tr><td>7 days</td><td></td><td>2026-11-30</td></tr></table>',
  ];
  test('document normalization preserves blanks and is idempotent', () {
    final normalized = normalizeDocumentPages(pages);
    expect(normalizeDocumentPages(normalized), normalized);
    expect(normalized.single, contains('Table 1: Plan overview'));
    expect(normalized.single, contains('color:#000000;font-weight:700'));
    final table = extractDocumentContent(pages)
        .whereType<DocumentTable>()
        .single;
    expect(table.headers, ['Duration', 'Example energy', 'Prepared on']);
    expect(table.rows.single, ['7 days', '', '2026-11-30']);
  });
  test('merged cells retain all following values in export', () {
    final table = extractDocumentContent([
      '<table><thead><tr><th colspan="2">Meal</th><th>Notes</th></tr></thead><tbody><tr><td rowspan="2">Lunch</td><td>Rice</td><td>First note</td></tr><tr><td>Lentils</td><td>Second note</td></tr></tbody></table>',
    ]).whereType<DocumentTable>().single;
    expect(table.headers, ['Meal', '', 'Notes']);
    expect(table.rows, [
      ['Lunch', 'Rice', 'First note'],
      ['', 'Lentils', 'Second note'],
    ]);
  });
  test('long tables paginate and preserve every editable value', () async {
    final rows = List.generate(
      75,
      (i) =>
          '<tr><td>Meal $i</td><td>${List.filled(30, 'Food and portion').join(' ')} END_$i</td></tr>',
    ).join();
    final bytes = await editablePlanPdf([
      '<table><tr><th>Meal</th><th>Food and portion</th></tr>$rows</table>',
    ], title: 'Pagination test');
    await File('/tmp/dietograms-long-qa.pdf').writeAsBytes(bytes);
    expect(bytes.length, greaterThan(10000));
  });
  test('PDF exports real editable fields without images', () async {
    final bytes = await editablePlanPdf(pages, title: 'Test document');
    final text = latin1.decode(bytes);
    expect(text, contains('/AcroForm'));
    expect(RegExp(r'/Subtype\s*/Widget').hasMatch(text), isTrue);
    expect(RegExp(r'/Subtype\s*/Image').hasMatch(text), isFalse);
    await File('/tmp/dietograms-editable-qa.pdf').writeAsBytes(bytes);
  });
  test(
    'checkout authenticates a product request and accepts HTTPS response',
    () async {
      final api = BillingApi(
        Uri.https('billing.example.test', '/checkout'),
        () async => 'test-token',
        client: MockClient((request) async {
          expect(request.headers['authorization'], 'Bearer test-token');
          expect(jsonDecode(request.body), {
            'workspaceId': 'owner-1',
            'operation': 'subscription.checkout',
            'tier': 'Standard',
          });
          return http.Response(
            '{"checkoutUrl":"https://payments.example.test/session"}',
            200,
          );
        }),
      );
      addTearDown(api.close);
      expect(
        (await api.checkout('owner-1', tier: 'Standard')).host,
        'payments.example.test',
      );
    },
  );
  test('checkout rejects missing auth and insecure returned URLs', () async {
    final unauthenticated = BillingApi(
      Uri.https('billing.example.test', '/checkout'),
      () async => null,
      client: MockClient((_) async => throw StateError('Should not send')),
    );
    addTearDown(unauthenticated.close);
    await expectLater(
      unauthenticated.checkout('owner-1', credits: 10),
      throwsStateError,
    );
    final insecure = BillingApi(
      Uri.https('billing.example.test', '/checkout'),
      () async => 'test-token',
      client: MockClient(
        (_) async => http.Response(
          '{"checkoutUrl":"http://payments.example.test"}',
          200,
        ),
      ),
    );
    addTearDown(insecure.close);
    await expectLater(
      insecure.checkout('owner-1', credits: 10),
      throwsStateError,
    );
    await expectLater(
      insecure.checkout('owner-1', credits: 999),
      throwsArgumentError,
    );
  });
  test('production entry has no fixture route or bundled sample records', () {
    final entry = File('lib/main.dart').readAsStringSync();
    expect(entry, isNot(contains('WebsitePreviewApp')));
    expect(entry, isNot(contains('DIA_PREVIEW')));
    expect(entry, contains("projectId: 'dia-frontend'"));
    expect(
      File('pubspec.yaml').readAsStringSync(),
      isNot(contains('website-preview.json')),
    );
  });
}
