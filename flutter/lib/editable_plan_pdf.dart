import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'document_content.dart';

/// Selectable text, real table structure and editable AcroForm values.
/// No screenshots, image placeholders or client-side invented clinical content.
Future<Uint8List> editablePlanPdf(
  List<String> pages, {
  required String title,
  PdfPageFormat format = PdfPageFormat.a4,
}) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/lato-400.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/lato-700.ttf'));
  final document = pw.Document(
    title: title,
    subject: 'Editable diet plan - text and tables',
  );
  var fields = 0;
  pw.Widget field(String value, {double minHeight = 20}) {
    // Keep checklist intent in PDF fields using glyphs available in bundled Lato.
    value = value.replaceAll('☐', '[ ]');
    final style = pw.TextStyle(font: font, fontSize: 9, color: PdfColors.black);
    return pw.TextField(
      name: 'content_${++fields}',
      value: value,
      defaultValue: value,
      textStyle: style,
      fieldFlags: const {PdfFieldFlags.multiline},
      backgroundColor: PdfColors.white,
      child: pw.Container(
        constraints: pw.BoxConstraints(minHeight: minHeight),
        padding: const pw.EdgeInsets.all(5),
        child: pw.Opacity(
          opacity: 0,
          child: pw.Text(value.isEmpty ? ' ' : value, style: style),
        ),
      ),
    );
  }

  List<String> split(String text) {
    final result = <String>[];
    var rest = text;
    while (rest.length > 240) {
      var end = rest.lastIndexOf(' ', 240);
      if (end < 1) end = 240;
      result.add(rest.substring(0, end));
      rest = rest.substring(end).trimLeft();
    }
    result.add(rest);
    return result;
  }

  final widgets = <pw.Widget>[];
  for (final block in extractDocumentContent(pages)) {
    switch (block) {
      case DocumentHeading():
        widgets.add(
          pw.Header(
            level: block.level == 1 ? 0 : 1,
            text: block.text,
            textStyle: pw.TextStyle(
              font: bold,
              fontSize: block.level == 1 ? 18 : 13,
              color: PdfColors.black,
            ),
          ),
        );
      case DocumentParagraph():
        for (final part in split(block.text)) {
          widgets.add(field(part));
          widgets.add(pw.SizedBox(height: 7));
        }
      case DocumentTable():
        widgets.add(
          pw.Header(
            level: 2,
            text: block.title,
            textStyle: pw.TextStyle(
              font: bold,
              fontSize: 12,
              color: PdfColors.black,
            ),
          ),
        );
        final count = block.headers.length;
        final rows = <pw.TableRow>[
          pw.TableRow(
            repeat: true,
            decoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xffedf3ef),
            ),
            children: [
              for (final text in block.headers)
                pw.Padding(
                  padding: const pw.EdgeInsets.all(6),
                  child: pw.Text(
                    text,
                    style: pw.TextStyle(
                      font: bold,
                      fontSize: 9,
                      color: PdfColors.black,
                    ),
                  ),
                ),
            ],
          ),
        ];
        for (final row in block.rows) {
          final parts = List.generate(
            count,
            (i) => split(i < row.length ? row[i] : ''),
          );
          final length = parts.fold<int>(
            1,
            (n, p) => p.length > n ? p.length : n,
          );
          for (var i = 0; i < length; i++) {
            rows.add(
              pw.TableRow(
                children: [
                  for (var c = 0; c < count; c++)
                    field(i < parts[c].length ? parts[c][i] : ''),
                ],
              ),
            );
          }
        }
        widgets.add(
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: .5),
            columnWidths: {
              for (var i = 0; i < count; i++)
                i: pw.FlexColumnWidth(
                  RegExp(
                        r'food|portion',
                        caseSensitive: false,
                      ).hasMatch(block.headers[i])
                      ? 2
                      : 1,
                ),
            },
            children: rows,
          ),
        );
        widgets.add(pw.SizedBox(height: 10));
    }
  }
  document.addPage(
    pw.MultiPage(
      maxPages: 200,
      pageFormat: format,
      margin: const pw.EdgeInsets.all(36),
      theme: pw.ThemeData.withFont(base: font, bold: bold),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          '${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8),
        ),
      ),
      build: (_) => widgets,
    ),
  );
  return document.save();
}
