import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pdf;
import 'package:printing/printing.dart';

import 'workspace.dart';

String invoiceCsv(List<Record> invoices) {
  String quote(Object? value) {
    var s = label(value).replaceAll('"', '""');
    if (RegExp(r'^[=+@\-\t\r]').hasMatch(s)) s = "'$s";
    return '"$s"';
  }

  return [
    ['Invoice', 'Date', 'Status', 'Currency', 'Amount'],
    for (final i in invoices)
      [
        i['number'] ?? i['id'],
        i['date'] ?? i['at'],
        i['status'],
        i['currency'],
        i['amount'] ?? i['total'],
      ],
  ].map((row) => row.map(quote).join(',')).join('\r\n');
}

Future<void> downloadInvoices(
  BuildContext context,
  List<Record> invoices,
) async {
  try {
    await FilePicker.saveFile(
      fileName: 'dietograms-invoices.csv',
      bytes: Uint8List.fromList(utf8.encode(invoiceCsv(invoices))),
      mimeType: 'text/csv',
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not export invoices.')),
      );
    }
  }
}

Future<void> showInvoice(BuildContext context, Record invoice) async {
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Invoice ${invoice['number'] ?? invoice['id']}'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (label, key) in [
                ('Date', 'date'),
                ('Status', 'status'),
                ('Currency', 'currency'),
                ('Subtotal', 'subtotal'),
                ('Tax', 'tax'),
                ('Total', 'total'),
                ('Amount', 'amount'),
                ('Payment reference', 'paymentId'),
              ])
                if (invoice[key] != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: SelectableText('$label: ${invoice[key]}'),
                  ),
              for (final item in (invoice['items'] as List? ?? []).map(record))
                ListTile(
                  title: Text(label(item['description'] ?? item['name'])),
                  subtitle: Text('Quantity: ${item['quantity'] ?? 1}'),
                  trailing: Text(label(item['amount'])),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: () async {
            try {
              final document = pdf.Document();
              document.addPage(
                pdf.MultiPage(
                  build: (_) => [
                    pdf.Text(
                      'Dietograms',
                      style: const pdf.TextStyle(
                        fontSize: 24,
                        fontWeight: pdf.FontWeight.bold,
                      ),
                    ),
                    pdf.Text('Invoice ${invoice['number'] ?? invoice['id']}'),
                    pdf.SizedBox(height: 20),
                    for (final key in [
                      'date',
                      'status',
                      'currency',
                      'subtotal',
                      'tax',
                      'total',
                      'amount',
                      'paymentId',
                    ])
                      if (invoice[key] != null)
                        pdf.Padding(
                          padding: const pdf.EdgeInsets.only(bottom: 10),
                          child: pdf.Text('$key: ${invoice[key]}'),
                        ),
                    for (final item in (invoice['items'] as List? ?? []).map(
                      record,
                    ))
                      pdf.Text(
                        '${item['description'] ?? item['name']} · ${item['quantity'] ?? 1} · ${item['amount'] ?? ''}',
                      ),
                  ],
                ),
              );
              await Printing.sharePdf(
                bytes: await document.save(),
                filename: 'dietograms-invoice.pdf',
              );
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Could not export this invoice.'),
                  ),
                );
              }
            }
          },
          child: const Text('Download PDF'),
        ),
      ],
    ),
  );
}
