import 'dart:typed_data';

import 'package:html/dom.dart' as dom;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

typedef ImageDecoder = Uint8List? Function(Object? value);
pw.Page bookletPdfPage(
  dom.Element root, {
  required Uint8List logo,
  required ImageDecoder decode,
  required pw.ThemeData theme,
  required int number,
  required int total,
}) {
  final id = root.attributes['data-template-section'] ?? '',
      green = PdfColor.fromHex('#679900'),
      lime = PdfColor.fromHex('#8fca24');
  final title = root.querySelector('h1')?.text ?? '';
  final slots = root.querySelectorAll('[data-image-slot]');
  final text =
      root.querySelector('.template-copy')?.text ??
      root.children
          .where((e) => e.localName == 'p' && e.text != 'DIETOGRAMS')
          .map((e) => e.text)
          .join('\n\n');
  final widgets = <pw.Widget>[];
  void textAt(
    String value,
    double x,
    double y,
    double width,
    double height, {
    double size = 13,
    bool bold = false,
    PdfColor? color,
  }) {
    if (value.trim().isEmpty) return;
    widgets.add(
      pw.Positioned(
        left: x,
        top: y,
        child: pw.Container(
          width: width,
          height: height,
          alignment: pw.Alignment.topLeft,
          child: pw.FittedBox(
            fit: pw.BoxFit.scaleDown,
            alignment: pw.Alignment.topLeft,
            child: pw.SizedBox(
              width: width,
              child: pw.Text(
                value,
                style: pw.TextStyle(
                  fontSize: size,
                  fontWeight: bold ? pw.FontWeight.bold : null,
                  color: color ?? PdfColors.black,
                  lineSpacing: 3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void box(dom.Element slot, double x, double y, double width, double height) {
    final image = decode(slot.querySelector('img')?.attributes['src']);
    widgets.add(
      pw.Positioned(
        left: x,
        top: y,
        child: pw.Container(
          width: width,
          height: height,
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: PdfColor.fromHex('#f7faef'),
            border: pw.Border.all(color: PdfColor.fromHex('#8bad58')),
          ),
          child: image == null
              ? pw.Center(
                  child: pw.Text(
                    'Image',
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey,
                    ),
                  ),
                )
              : pw.Image(pw.MemoryImage(image), fit: pw.BoxFit.contain),
        ),
      ),
    );
  }

  void images(
    double x,
    double y,
    double width,
    double height, {
    double gap = 18,
  }) {
    for (var i = 0; i < slots.length; i++) {
      box(slots[i], x, y + i * (height + gap), width, height);
    }
  }

  widgets.add(
    pw.Positioned(
      left: 8,
      top: 12,
      child: pw.Container(
        width: 9,
        height: 20,
        decoration: pw.BoxDecoration(
          color: green,
          borderRadius: pw.BorderRadius.circular(9),
        ),
      ),
    ),
  );
  widgets.add(
    pw.Positioned(
      right: 18,
      top: 20,
      child: pw.Image(
        pw.MemoryImage(logo),
        width: 112,
        height: 35,
        fit: pw.BoxFit.contain,
      ),
    ),
  );
  widgets.add(
    pw.Positioned(
      left: -25,
      bottom: 48,
      child: pw.Container(
        width: 85,
        height: 85,
        decoration: pw.BoxDecoration(color: lime, shape: pw.BoxShape.circle),
      ),
    ),
  );
  widgets.add(
    pw.Positioned(
      right: 40,
      top: 108,
      child: pw.Container(
        width: 18,
        height: 18,
        decoration: pw.BoxDecoration(color: lime, shape: pw.BoxShape.circle),
      ),
    ),
  );
  switch (id) {
    case 'cover':
      textAt(title, 30, 65, 500, 100, size: 34, bold: true, color: green);
      textAt(
        root.children
            .where((e) => e.localName == 'p')
            .where((p) => p.text != 'DIETOGRAMS')
            .map((p) => p.text)
            .join(),
        32,
        174,
        400,
        40,
        size: 16,
      );
      if (slots.isNotEmpty) box(slots.first, 140, 300, 410, 340);
    case 'welcome':
      textAt(title, 35, 165, 470, 105, size: 28, bold: true, color: green);
      textAt(text, 35, 290, 315, 420, size: 15);
      images(375, 290, 175, 250);
    case 'contents':
      textAt(title, 35, 70, 500, 65, size: 28, bold: true, color: green);
      widgets.add(
        pw.Positioned(
          left: 35,
          top: 155,
          child: pw.Container(
            width: 450,
            height: 280,
            padding: const pw.EdgeInsets.all(25),
            decoration: pw.BoxDecoration(
              color: green,
              borderRadius: pw.BorderRadius.circular(22),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                for (final (i, e) in root.querySelectorAll('li').indexed)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 14),
                    child: pw.Text(
                      '${i + 1}. ${e.text}',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      images(100, 595, 300, 155);
    case 'client':
      images(75, 75, 450, 190);
      textAt(title, 35, 330, 450, 70, size: 32, bold: true, color: green);
      var y = 440.0;
      for (final row in root.querySelectorAll('tr')) {
        textAt(row.children.first.text, 35, y + 7, 145, 26, size: 12);
        widgets.add(
          pw.Positioned(
            left: 190,
            top: y,
            child: pw.Container(
              width: 355,
              height: 35,
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#afe04d'),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                row.children.last.text,
                style: const pw.TextStyle(fontSize: 13),
              ),
            ),
          ),
        );
        y += 45;
      }
      textAt(
        'Here’s your customised diet plan.',
        35,
        710,
        500,
        40,
        size: 15,
        bold: true,
        color: green,
      );
    case 'thanks':
      textAt(
        'Thank You',
        190,
        390,
        300,
        70,
        size: 36,
        bold: true,
        color: green,
      );
      textAt('Your personalised diet plan.', 195, 465, 300, 30, size: 12);
      widgets.add(
        pw.Positioned(
          left: 80,
          top: 530,
          child: pw.Image(
            pw.MemoryImage(logo),
            width: 420,
            height: 140,
            fit: pw.BoxFit.contain,
          ),
        ),
      );
    default:
      if (id.startsWith('meals-')) {
        textAt(title, 35, 70, 520, 80, size: 30, bold: true, color: green);
        final rows = root.querySelectorAll('tr');
        final count = (rows.length - 1).clamp(1, 20);
        widgets.add(
          pw.Positioned(
            left: 0,
            top: 190,
            right: 0,
            child: pw.Table(
              columnWidths: {
                0: const pw.FlexColumnWidth(1.1),
                1: const pw.FlexColumnWidth(3.7),
                2: const pw.FlexColumnWidth(3.8),
                3: const pw.FlexColumnWidth(.9),
              },
              border: pw.TableBorder.all(color: PdfColors.grey700, width: .6),
              children: [
                for (final (i, row) in rows.indexed)
                  pw.TableRow(
                    children: [
                      for (final c in row.children)
                        pw.Container(
                          width:
                              595.28 /
                              9.5 *
                              (c == row.children.first ? 1.1 : 3.7),
                          height: i == 0 ? 38 : 540 / count,
                          padding: const pw.EdgeInsets.all(9),
                          child: pw.FittedBox(
                            fit: pw.BoxFit.scaleDown,
                            alignment: pw.Alignment.topLeft,
                            child: pw.SizedBox(
                              width: c == row.children.first
                                  ? 48
                                  : c == row.children.last
                                  ? 38
                                  : 200,
                              child: pw.Text(
                                c.text.trim().isEmpty
                                    ? '—'
                                    : c.nodes
                                          .map((n) => n.text ?? '')
                                          .join('\n'),
                                style: pw.TextStyle(
                                  fontSize: i == 0 ? 11 : 13,
                                  fontWeight: i == 0
                                      ? pw.FontWeight.bold
                                      : null,
                                  lineSpacing: 3,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      } else if (id.startsWith('notes-')) {
        textAt(title, 35, 155, 510, 110, size: 34, bold: true, color: green);
        textAt(text, 35, 300, 330, 410, size: 15);
        images(400, 320, 150, 270);
      } else if (id == 'disclaimer') {
        textAt(title, 35, 260, 520, 80, size: 40, bold: true, color: green);
        textAt(text, 35, 365, 330, 350, size: 14);
        images(410, 360, 145, 270);
      } else if (id == 'closing') {
        textAt(title, 35, 290, 520, 70, size: 32, bold: true, color: green);
        images(55, 420, 270, 190);
        textAt(text, 365, 420, 185, 190, size: 14);
      } else if (id == 'budget' || id == 'lifestyle') {
        textAt(title, 35, 70, 520, 80, size: 28, bold: true, color: green);
        textAt(text, 35, 160, 520, 310, size: 14);
        images(50, 510, 495, 240);
      } else if (id == 'goals' || id == 'progress') {
        textAt(title, 35, 70, 520, 95, size: 27, bold: true, color: green);
        images(35, 200, 155, 145, gap: 20);
        textAt(text, 225, 200, 330, 490, size: 14);
      } else {
        textAt(title, 35, 70, 520, 80, size: 28, bold: true, color: green);
        textAt(text, 35, 170, 325, 520, size: 14);
        images(400, 180, 155, 145, gap: 25);
      }
  }
  widgets.add(
    pw.Positioned(
      left: 35,
      bottom: 15,
      child: pw.Text(
        'Dietograms · Nutrition Intelligence',
        style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
      ),
    ),
  );
  widgets.add(
    pw.Positioned(
      right: 25,
      bottom: 15,
      child: pw.Text(
        '$number / $total',
        style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
      ),
    ),
  );
  return pw.Page(
    pageTheme: pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      theme: theme,
    ),
    build: (_) => pw.Stack(children: widgets),
  );
}
