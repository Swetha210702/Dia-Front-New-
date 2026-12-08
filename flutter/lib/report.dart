import 'brand.dart';
import 'design.dart' show logoBackground;
import 'workflow_test_plan.dart';
import 'document_content.dart';
import 'editable_plan_pdf.dart';
import 'plan_template.dart';
import 'template_library.dart';
import 'booklet_pdf.dart';

import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pdf;
import 'package:printing/printing.dart';

import 'forms.dart';
import 'workspace.dart';
import 'rich_document.dart';
import 'document_table.dart';
import 'screens.dart';
import 'studio.dart' show openIntake;

void openReport(
  BuildContext context,
  Workspace workspace,
  Record plan, {
  bool preparePdf = false,
}) {
  final output = preparePdf && (plan['documentPages'] as List? ?? []).isEmpty
      ? applySelectedTemplate(
          plan,
          workspace.get('clients/${plan['clientId']}'),
        )
      : plan;
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ReportEditor(workspace, output, preparePdf: preparePdf),
    ),
  );
}

List<String> reportPages(Record plan) {
  final pages = plan['documentPages'];
  if (pages is List && pages.isNotEmpty) return pages.map(label).toList();
  if (label(plan['documentHtml']).isNotEmpty) {
    final source = html.parse(label(plan['documentHtml']));
    final body = source.querySelector('article') ?? source.body!;
    for (final decoration in body.querySelectorAll(
      '.report-logo, .report-footer, .sheet-header, .sheet-footer',
    )) {
      decoration.remove();
    }
    return [body.innerHtml];
  }
  const escape = HtmlEscape();
  return [
    '<h1>${escape.convert(label(plan['name']))}</h1>'
        '<p>${escape.convert(label(plan['instructions']))}</p>'
        '${(plan['meals'] as List? ?? []).map((meal) => '<h2>${escape.convert(label(record(meal)['name'] ?? record(meal)['meal'] ?? record(meal)['title']))}</h2><p>${escape.convert(label(record(meal)['description'] ?? record(meal)['food'] ?? record(meal)['items'] ?? meal))}</p>').join()}',
  ];
}

List<String> splitDocumentAtMarker(dom.DocumentFragment fragment) {
  var after = false;
  final first = dom.DocumentFragment(), second = dom.DocumentFragment();
  (dom.Node?, dom.Node?) split(dom.Node node) {
    if (node is dom.Element &&
        node.attributes.containsKey('data-dia-page-break')) {
      after = true;
      return (null, null);
    }
    if (node.nodes.isEmpty) {
      return after ? (null, node.clone(true)) : (node.clone(true), null);
    }
    final beforeCopy = node.clone(false), afterCopy = node.clone(false);
    for (final child in node.nodes.toList()) {
      final pair = split(child);
      if (pair.$1 != null) beforeCopy.append(pair.$1!);
      if (pair.$2 != null) afterCopy.append(pair.$2!);
    }
    return (
      beforeCopy.nodes.isEmpty ? null : beforeCopy,
      afterCopy.nodes.isEmpty ? null : afterCopy,
    );
  }

  for (final node in fragment.nodes.toList()) {
    final pair = split(node);
    if (pair.$1 != null) first.append(pair.$1!);
    if (pair.$2 != null) second.append(pair.$2!);
  }
  return [first.outerHtml, second.outerHtml];
}

Uint8List? logoBytes(Object? value) {
  final match = RegExp(r'^data:image/(?:png|jpeg);base64,([A-Za-z0-9+/=]+)$')
      .firstMatch(label(value));
  if (match == null) return null;
  try {
    return base64Decode(match.group(1)!);
  } on FormatException {
    return null;
  }
}

double _number(
  Map<Object, Object?> style,
  String key,
  double fallback,
  double min,
  double max,
) => (double.tryParse(label(style[key])) ?? fallback).clamp(min, max);
Color _color(Object? raw, Color fallback) {
  final value = label(raw);
  if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(value)) return fallback;
  return Color(0xff000000 | int.parse(value.substring(1), radix: 16));
}

TextSpan reportSpan(dom.Node node, TextStyle inherited) {
  if (node is! dom.Element) return TextSpan(text: node.text, style: inherited);
  if (node.localName == 'br') return TextSpan(text: '\n', style: inherited);
  final css = <String, String>{};
  for (final part in (node.attributes['style'] ?? '').split(';')) {
    final i = part.indexOf(':');
    if (i > 0) css[part.substring(0, i).trim()] = part.substring(i + 1).trim();
  }
  final tag = node.localName;
  final formatted = inherited.copyWith(
    fontWeight: ['b', 'strong'].contains(tag) || css['font-weight'] == 'bold'
        ? FontWeight.bold
        : null,
    fontStyle: ['i', 'em'].contains(tag) || css['font-style'] == 'italic'
        ? FontStyle.italic
        : null,
    fontSize: double.tryParse((css['font-size'] ?? '').replaceAll('px', '')),
    fontFamily: css['font-family'],
    color: css['color'] == null ? null : _color(css['color'], Colors.black),
    backgroundColor: css['background-color'] == null
        ? null
        : _color(css['background-color'], Colors.white),
    decoration: TextDecoration.combine([
      if (tag == 'u' ||
          tag == 'a' ||
          (css['text-decoration'] ?? '').contains('underline'))
        TextDecoration.underline,
      if (['s', 'strike'].contains(tag) ||
          (css['text-decoration'] ?? '').contains('line-through'))
        TextDecoration.lineThrough,
    ]),
  );
  return TextSpan(
    style: formatted,
    children: [
      for (final (i, child) in node.nodes.indexed) ...[
        if (child is dom.Element && child.localName == 'li')
          TextSpan(text: tag == 'ol' ? '${i + 1}. ' : '• '),
        reportSpan(child, formatted),
        if (child is dom.Element && child.localName == 'li')
          const TextSpan(text: '\n'),
      ],
    ],
  );
}

pdf.TextSpan pdfSpan(dom.Node node, [pdf.TextStyle? inherited]) {
  var current = inherited ?? const pdf.TextStyle();
  if (node is! dom.Element) {
    return pdf.TextSpan(
      text: node.text?.replaceAll('☐', '[ ]'),
      style: current,
    );
  }
  final css = <String, String>{};
  for (final entry in (node.attributes['style'] ?? '').split(';')) {
    final i = entry.indexOf(':');
    if (i > 0) {
      css[entry.substring(0, i).trim()] = entry.substring(i + 1).trim();
    }
  }
  final tag = node.localName;
  current = current.copyWith(
    fontWeight: ['b', 'strong'].contains(tag) || css['font-weight'] == 'bold'
        ? pdf.FontWeight.bold
        : null,
    fontStyle: ['i', 'em'].contains(tag) || css['font-style'] == 'italic'
        ? pdf.FontStyle.italic
        : null,
    decoration: pdf.TextDecoration.combine([
      if (tag == 'u' ||
          tag == 'a' ||
          (css['text-decoration'] ?? '').contains('underline'))
        pdf.TextDecoration.underline,
      if (['s', 'strike'].contains(tag) ||
          (css['text-decoration'] ?? '').contains('line-through'))
        pdf.TextDecoration.lineThrough,
    ]),
    fontSize: double.tryParse((css['font-size'] ?? '').replaceAll('px', '')),
    color: css['color'] == null ? null : _pdfColor(css['color'], Colors.black),
    background: css['background-color'] == null
        ? null
        : pdf.BoxDecoration(
            color: _pdfColor(css['background-color'], Colors.white),
          ),
  );
  if (tag == 'br') return pdf.TextSpan(text: '\n', style: current);
  final href = node.attributes['href'];
  return pdf.TextSpan(
    style: current,
    annotation: href != null && Uri.tryParse(href)?.scheme == 'https'
        ? pdf.AnnotationUrl(href)
        : null,
    children: [
      for (final (i, child) in node.nodes.indexed) ...[
        if (child is dom.Element && child.localName == 'li')
          pdf.TextSpan(text: tag == 'ol' ? '${i + 1}. ' : '• '),
        pdfSpan(child, current),
        if (child is dom.Element && child.localName == 'li')
          const pdf.TextSpan(text: '\n'),
      ],
    ],
  );
}

PdfColor _pdfColor(Object? value, Color fallback) =>
    PdfColor.fromInt(_color(value, fallback).toARGB32());

/// Real generated JSON uses the same chosen layouts as the approved document workflow.
/// Saved documents are opened intact, including all manually positioned elements.
Record editorPlan(Record source, Record client) {
  if ((source['documentPages'] is List &&
          (source['documentPages'] as List).isNotEmpty) ||
      label(source['documentHtml']).isNotEmpty) {
    return {...source};
  }
  final intake = record(record(source['context'])['intake']);
  final requested = label(
    record(source['style'])['templateId'] ??
        source['templateId'] ??
        intake['templateId'],
  );
  final template = documentTemplates.any((t) => t['id'] == requested)
      ? requested
      : 'clinical-v1';
  return applySelectedTemplate(source, client, templateId: template);
}

class ReportEditor extends StatefulWidget {
  const ReportEditor(
    this.workspace,
    this.plan, {
    super.key,
    this.preparePdf = false,
    this.testSession = false,
  });
  final bool preparePdf;
  final bool testSession;
  final Workspace workspace;
  final Record plan;
  @override
  State<ReportEditor> createState() => _ReportEditorState();
}

class _ReportEditorState extends State<ReportEditor> {
  late Record plan = editorPlan(
    widget.plan,
    widget.workspace.get('clients/${widget.plan['clientId']}'),
  );
  late Record style = record(plan['style']);
  late List<String> pages = normalizeDocumentPages(reportPages(plan));
  late List<bool> breaks = List.generate(
    pages.length,
    (index) =>
        (plan['documentManualBreaks'] is List &&
            index < (plan['documentManualBreaks'] as List).length)
        ? plan['documentManualBreaks'][index] == true
        : index != 0,
  );
  late Map<String, int> expected;

  @override
  void initState() {
    super.initState();
    expected = widget.workspace.revisions();
    if (widget.preparePdf) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          await pdfBytes();
          if (mounted) {
            message(
              context,
              'PDF prepared. The editable output is ready for review.',
            );
          }
        } catch (_) {
          if (mounted) {
            message(
              context,
              'The editable output is ready. PDF preparation failed; try Export again.',
            );
          }
        }
      });
    }
  }

  int page = 0;
  bool busy = false, dirty = false, reading = false;
  bool get editable => plan['status'] == 'Draft' && !reading;
  String get id => label(plan['id']);

  final List<Record> undoHistory = [], redoHistory = [];
  Record snapshot() => {
    'pages': [...pages],
    'breaks': [...breaks],
    'style': {...style},
    'page': page,
  };
  void restoreSnapshot(Record s) {
    pages = List<String>.from(s['pages']);
    breaks = List<bool>.from(s['breaks']);
    style = Map<String, dynamic>.from(s['style']);
    page = (s['page'] as int).clamp(0, pages.length - 1);
    dirty = true;
  }

  void history(bool undo) {
    final from = undo ? undoHistory : redoHistory,
        to = undo ? redoHistory : undoHistory;
    if (from.isEmpty) return;
    setState(() {
      to.add(snapshot());
      restoreSnapshot(from.removeLast());
    });
  }

  void change(VoidCallback edit) => setState(() {
    undoHistory.add(snapshot());
    if (undoHistory.length > 100) undoHistory.removeAt(0);
    redoHistory.clear();
    edit();
    dirty = true;
  });

  Future<void> save({bool publish = false}) async {
    if (busy || !editable) return;
    if (widget.testSession) {
      if (publish) return;
      setState(() {
        plan = markWorkflowTest({
          ...plan,
          'style': style,
          'documentPages': pages.toList(),
          'documentManualBreaks': breaks.toList(),
        });
        dirty = false;
      });
      message(
        context,
        'Edits kept for this test session. Export a file to keep a copy.',
      );
      return;
    }
    if (publish) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Publish this report?'),
          content: const Text(
            'It will appear in the client’s plan history as published. You can create a new draft to revise it.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Publish'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() => busy = true);
    final path = 'plans/$id';
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final values = {
      ...plan,
      'style': style,
      'documentPages': pages.toList(),
      'documentManualBreaks': breaks.toList(),
      'documentHtml': pages.join(),
      'editedAt': timestamp,
      'updatedAt': timestamp,
      if (publish) ...{
        'status': 'Published',
        'published': DateTime.now().toUtc().toIso8601String(),
      },
    };
    final saved = await persist(
      context,
      widget.workspace.action(
        {path: values},
        expected,
        action: publish ? 'Published' : 'Saved',
        entity: 'Report',
        title: label(plan['name']),
      ),
    );
    if (!mounted) return;
    setState(() {
      busy = false;
      if (saved) {
        plan = values;
        expected[path] = (expected[path] ?? 0) + 1;
        dirty = false;
      }
    });
  }

  Future<void> duplicate({String? templateId}) async {
    final workspace = widget.workspace;
    final newPlanId = newId('PLAN');
    final related = workspace
        .list('plans')
        .where((p) => p['clientId'] == plan['clientId']);
    var version = (plan['version'] as num?)?.toInt() ?? 1;
    for (final item in related) {
      final other = (item['version'] as num?)?.toInt() ?? 0;
      if (other > version) version = other;
    }
    var draft = <String, dynamic>{
      ...plan,
      'id': newPlanId,
      'parentId': id,
      'status': 'Draft',
      'version': version + 1,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    }..remove('published');
    if (templateId != null) {
      draft = applySelectedTemplate(
        draft,
        workspace.get('clients/${plan['clientId']}'),
        templateId: templateId,
      );
    }
    if (widget.testSession) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ReportEditor(
            workspace,
            markWorkflowTest(draft),
            testSession: true,
          ),
        ),
      );
      return;
    }
    bool saved;
    if (workspace.preview) {
      workspace.applyPreview({'plans/$newPlanId': draft});
      saved = true;
    } else {
      saved = await persist(
        context,
        workspace.action(
          {'plans/$newPlanId': draft},
          workspace.revisions(),
          action: 'Created',
          entity: 'Report version',
          title: label(plan['name']),
        ),
      );
    }
    if (!saved || !mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(builder: (_) => ReportEditor(workspace, draft)),
    );
  }

  Future<void> layout() async {
    final values = await editFields(
      context,
      'Document appearance',
      const [
        Field('name', 'Report title'),
        Field('layout', 'Document layout', options: ['Pages', 'Pageless']),
        Field('repeatLogo', 'Repeat logo on each page', options: ['Yes', 'No']),
        Field('pageSize', 'Paper size', options: ['A4', 'Letter', 'Legal']),
        Field('orientation', 'Orientation', options: ['Portrait', 'Landscape']),
        Field('margin', 'Margin (mm)', min: 5, max: 45),
        Field('font', 'Font family', options: documentFonts),
        Field('size', 'Body size', min: 8, max: 72),
        Field('headingSize', 'Heading size', min: 12, max: 60),
        Field('lineHeight', 'Line spacing', min: 1, max: 3),
        Field('paragraphGap', 'Paragraph spacing', min: 0, max: 48),
        Field('colour', 'Heading color (#RRGGBB)'),
        Field('textColour', 'Text color (#RRGGBB)'),
        Field('pageColour', 'Page color (#RRGGBB)'),
        Field('footerText', 'Footer text', optional: true),
        Field(
          'logoAlign',
          'Logo alignment',
          options: ['left', 'center', 'right'],
        ),
        Field('logoWidth', 'Logo width', min: 40, max: 280),
        Field('logoHeight', 'Logo height', min: 20, max: 140),
      ],
      {
        'layout': 'Pages',
        'pageSize': 'A4',
        'orientation': 'Portrait',
        'margin': 15,
        'font': 'Lato',
        'size': 14,
        'headingSize': 30,
        'lineHeight': 1.6,
        'paragraphGap': 12,
        'colour': '#4a2574',
        'textColour': '#303039',
        'pageColour': '#ffffff',
        'logoAlign': 'left',
        'logoWidth': 150,
        'logoHeight': 70,
        ...style,
        'name': plan['name'],
        'repeatLogo': style['repeatLogo'] == false ? 'No' : 'Yes',
      },
    );
    if (values == null || !mounted) return;
    if (['colour', 'textColour', 'pageColour'].any(
      (key) => !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(label(values[key])),
    )) {
      message(context, 'Use six-digit hex colors, such as #4a2574.');
      return;
    }
    change(() {
      plan['name'] = values.remove('name');
      values['repeatLogo'] = values['repeatLogo'] == 'Yes';
      style = values;
    });
  }

  Future<void> pickLogo() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['png', 'jpg', 'jpeg'],
      );
      if (result.isEmpty || !mounted) return;
      final file = result.single;
      final length = await file.length();
      if (!mounted) return;
      if (length == null || length > 300000) {
        message(context, 'Choose a logo smaller than 300 KB.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final png =
          bytes.length >= 8 &&
          bytes.take(8).join(',') == '137,80,78,71,13,10,26,10';
      final jpeg =
          bytes.length > 3 &&
          bytes[0] == 255 &&
          bytes[1] == 216 &&
          bytes[2] == 255;
      if (bytes.length > 300000 || !(png || jpeg)) {
        message(context, 'Choose a PNG or JPEG logo smaller than 300 KB.');
        return;
      }
      change(() {
        style['hideLogo'] = false;
        style['logo'] =
            'data:image/${png ? 'png' : 'jpeg'};base64,${base64Encode(bytes)}';
      });
    } catch (_) {
      if (mounted) message(context, 'Could not read this image.');
    }
  }

  void update(dom.DocumentFragment fragment) => change(() {
    style['freeLayout'] = true;
    pages[page] = fragment.outerHtml;
  });

  Future<void> editText(
    dom.DocumentFragment fragment, [
    dom.Element? node,
  ]) async {
    final kind = node?.localName;
    final values = await editFields(
      context,
      'Text block',
      const [
        Field('text', 'Text', lines: 6, optional: true),
        Field(
          'type',
          'Style',
          options: [
            'Paragraph',
            'Heading',
            'Subheading',
            'Bold',
            'Italic',
            'Underlined',
          ],
        ),
      ],
      {
        'text': node?.text ?? '',
        'type': {'h1': 'Heading', 'h2': 'Subheading'}[kind] ?? 'Paragraph',
      },
    );
    if (values == null || !mounted) return;
    final type = values['type'];
    final element = dom.Element.tag(
      {'Heading': 'h1', 'Subheading': 'h2'}[type] ?? kind ?? 'p',
    );
    final tag = {'Bold': 'strong', 'Italic': 'em', 'Underlined': 'u'}[type];
    if (tag == null) {
      element.text = label(values['text']);
    } else {
      element.append(dom.Element.tag(tag)..text = label(values['text']));
    }
    if (node == null) {
      fragment.append(element);
    } else {
      node.replaceWith(element);
    }
    update(fragment);
  }

  Future<void> editTable(
    dom.DocumentFragment fragment, [
    dom.Element? table,
  ]) async {
    final rows =
        table
            ?.querySelectorAll('tr')
            .map((row) => row.children.map((cell) => cell.text).toList())
            .toList() ??
        [];
    final values = await editFields(
      context,
      'Table properties',
      const [
        Field('rows', 'Rows', min: 1, max: 30, whole: true),
        Field('cols', 'Columns', min: 1, max: 10, whole: true),
        Field('padding', 'Cell padding', min: 1, max: 24),
        Field('border', 'Border width', min: 1, max: 6),
        Field('borderColour', 'Border colour (#RRGGBB)'),
        Field('background', 'Cell background (#RRGGBB)'),
        Field('header', 'Header row', options: ['Yes', 'No']),
      ],
      {
        'rows': rows.isEmpty ? 3 : rows.length,
        'cols': rows.isEmpty ? 3 : rows.first.length,
        'padding': table?.attributes['data-padding'] ?? '8',
        'border': table?.attributes['data-border'] ?? '1',
        'borderColour': table?.attributes['data-colour'] ?? '#444444',
        'background': table?.attributes['data-background'] ?? '#ffffff',
        'header': table == null || table.querySelector('th') != null
            ? 'Yes'
            : 'No',
      },
    );
    if (values == null || !mounted) return;
    if (![
      'borderColour',
      'background',
    ].every((k) => RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(label(values[k])))) {
      message(context, 'Use six-digit hex colours.');
      return;
    }
    final rowCount = (values['rows'] as num).toInt(),
        columnCount = (values['cols'] as num).toInt();
    if (rows.length > rowCount || rows.any((row) => row.length > columnCount)) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Remove extra table cells?'),
          content: const Text(
            'Text outside the new table dimensions will be removed.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Resize'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    final grid = DocumentTableGrid(
      table ??
          html
              .parseFragment('<table><tr><td></td></tr></table>')
              .children
              .first,
    );
    while (grid.rowCount < rowCount) {
      grid.insertRow(grid.rowCount);
    }
    while (grid.rowCount > rowCount) {
      grid.deleteRow(grid.rowCount - 1);
    }
    while (grid.columnCount < columnCount) {
      grid.insertColumn(grid.columnCount);
    }
    while (grid.columnCount > columnCount) {
      grid.deleteColumn(grid.columnCount - 1);
    }
    final next = grid.toElement();
    next.attributes.addAll({
      'class': 'report-table custom-table',
      'data-padding': label(values['padding']),
      'data-border': label(values['border']),
      'data-colour': label(values['borderColour']),
      'data-background': label(values['background']),
      'style': 'border-collapse:collapse;width:100%',
    });
    for (final (i, row) in next.querySelectorAll('tr').indexed) {
      for (final cell in row.children.toList()) {
        final tag = i == 0 && values['header'] == 'Yes' ? 'th' : 'td';
        final replacement = dom.Element.tag(tag)
          ..attributes.addAll(cell.attributes)
          ..innerHtml = cell.innerHtml;
        replacement.attributes['style'] =
            'border:${values['border']}px solid ${values['borderColour']};padding:${values['padding']}px;background-color:${values['background']}';
        cell.replaceWith(replacement);
      }
    }
    if (table == null) {
      fragment.append(next);
    } else {
      table.replaceWith(next);
    }
    update(fragment);
  }

  PdfPageFormat get paper {
    final size = switch (style['pageSize']) {
      'Legal' => PdfPageFormat.legal,
      'Letter' => PdfPageFormat.letter,
      _ => PdfPageFormat.a4,
    };
    return style['orientation'] == 'Landscape' ? size.landscape : size;
  }

  pdf.Widget pdfTable(dom.Element table) {
    // Rectangular model-output tables flow across PDF pages and repeat headers.
    // Very long cell text is continued in extra rows; nothing is truncated.
    if (table.querySelector('[rowspan],[colspan]') == null) {
      List<String> splitCell(String value) {
        final parts = <String>[];
        var rest = value;
        while (rest.length > 260) {
          var cut = rest.lastIndexOf(' ', 260);
          if (cut < 1) cut = 260;
          parts.add(rest.substring(0, cut));
          rest = rest.substring(cut).trimLeft();
        }
        parts.add(rest);
        return parts;
      }

      final rows = <List<String>>[];
      for (final row in table.querySelectorAll('tr')) {
        final cells = row.children.map((c) => splitCell(c.text)).toList();
        final count = cells.fold<int>(1, (n, c) => c.length > n ? c.length : n);
        for (var i = 0; i < count; i++) {
          rows.add([for (final cell in cells) i < cell.length ? cell[i] : '']);
        }
      }
      final head = table.querySelector('th') != null;
      final heading = table.querySelector('th')?.attributes['style'] ?? '';
      final colour = RegExp(r'background-color:\s*(#[0-9a-fA-F]{6})')
          .firstMatch(heading)
          ?.group(1);
      return pdf.TableHelper.fromTextArray(
        data: rows,
        columnWidths: {
          for (var i = 0; i < (rows.isEmpty ? 0 : rows.first.length); i++)
            i: pdf.FlexColumnWidth(
              rows.first.first == 'Day'
                  ? (i == 0 ? 0.7 : 1.5)
                  : (rows.first.length >= 4 && i == 1 ? 2.0 : 1.0),
            ),
        },
        headerCount: head ? 1 : 0,
        cellStyle: const pdf.TextStyle(fontSize: 10),
        headerStyle: pdf.TextStyle(
          fontSize: 10,
          fontWeight: pdf.FontWeight.bold,
          color: colour == null ? PdfColors.black : PdfColors.white,
        ),
        headerDecoration: pdf.BoxDecoration(
          color: colour == null ? PdfColors.grey100 : PdfColor.fromHex(colour),
        ),
        cellPadding: const pdf.EdgeInsets.all(7),
        cellAlignment: pdf.Alignment.topLeft,
        border: pdf.TableBorder.all(color: PdfColors.grey400, width: .5),
      );
    }

    final grid = DocumentTableGrid(table);
    final width =
        paper.width -
        2 * _number(style, 'margin', 15, 5, 45) * PdfPageFormat.mm;
    final padding = _number(table.attributes, 'data-padding', 8, 1, 24);
    final border = _number(table.attributes, 'data-border', 1, 1, 6);
    final heights = List<double>.filled(grid.rowCount, 30);
    for (final c in grid.cells) {
      final charWidth =
          (width / grid.columnCount * c.columns - padding * 2) / 6;
      final lines = (c.element.text.length / (charWidth < 1 ? 1 : charWidth))
          .ceil();
      final height = ((lines < 1 ? 1 : lines) * 14 + padding * 2) / c.rows;
      for (
        var row = c.row;
        row < (c.row + c.rows).clamp(0, grid.rowCount);
        row++
      ) {
        if (height > heights[row]) heights[row] = height;
      }
    }
    double y(int r) => heights.take(r).fold<double>(0, (a, b) => a + b);
    // Break only between rows that are not covered by a spanning cell.
    final chunks = <List<int>>[];
    var start = 0;
    var height = 0.0;
    for (var r = 0; r < grid.rowCount; r++) {
      final boundary = !grid.cells.any((c) => c.row < r && c.row + c.rows > r);
      if (r > start && height + heights[r] > paper.height - 230 && boundary) {
        chunks.add([start, r]);
        start = r;
        height = 0;
      }
      height += heights[r];
    }
    chunks.add([start, grid.rowCount]);
    return pdf.Column(
      children: [
        for (final range in chunks)
          pdf.SizedBox(
            width: width,
            height: y(range[1]) - y(range[0]),
            child: pdf.Stack(
              children: [
                for (final c in grid.cells.where(
                  (c) => c.row >= range[0] && c.row < range[1],
                ))
                  pdf.Positioned(
                    left: c.column * width / grid.columnCount,
                    top: y(c.row) - y(range[0]),
                    child: pdf.Container(
                      width: c.columns * width / grid.columnCount,
                      height:
                          y((c.row + c.rows).clamp(0, grid.rowCount)) -
                          y(c.row),
                      padding: pdf.EdgeInsets.all(padding),
                      decoration: pdf.BoxDecoration(
                        color: _pdfColor(
                          table.attributes['data-background'],
                          Colors.white,
                        ),
                        border: pdf.Border.all(
                          color: _pdfColor(
                            table.attributes['data-colour'],
                            Colors.black,
                          ),
                          width: border,
                        ),
                      ),
                      child: pdf.RichText(
                        text: pdfSpan(
                          c.element,
                          pdf.TextStyle(
                            fontSize: 11,
                            fontWeight: c.element.localName == 'th'
                                ? pdf.FontWeight.bold
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  List<String> get exportPages => widget.testSession
      ? List<String>.from(
          markWorkflowTest({'documentPages': pages})['documentPages'],
        )
      : pages;

  Future<Uint8List> pdfBytes() =>
      editablePlanPdf(exportPages, title: label(plan['name']), format: paper);

  Future<Uint8List> visualPdfBytes() async {
    final document = pdf.Document(title: label(plan['name']));
    final logo =
        logoBytes(style['logo']) ??
        (await rootBundle.load(dietogramsLogoAsset)).buffer.asUint8List();
    final font = switch (style['font']) {
      'Lato' => pdf.Font.ttf(await rootBundle.load('assets/lato-400.ttf')),
      'Courier New' => pdf.Font.courier(),
      'Times New Roman' || 'Georgia' || 'Garamond' => pdf.Font.times(),
      _ => pdf.Font.helvetica(),
    };
    final latoBold = style['font'] == 'Lato'
        ? pdf.Font.ttf(await rootBundle.load('assets/lato-700.ttf'))
        : null;
    final latoItalic = style['font'] == 'Lato'
        ? pdf.Font.ttf(await rootBundle.load('assets/lato-400-italic.ttf'))
        : null;
    for (final (index, source) in pages.indexed) {
      final templateRoot = html
          .parseFragment(source)
          .querySelector('[data-template-section]');
      if (templateRoot != null && style['freeLayout'] != true) {
        document.addPage(
          bookletPdfPage(
            templateRoot,
            logo: logo,
            decode: logoBytes,
            theme: pdf.ThemeData.withFont(
              base: font,
              bold: latoBold,
              italic: latoItalic,
            ),
            number: index + 1,
            total: pages.length,
          ),
        );
        continue;
      }

      Iterable<dom.Node> flatten(Iterable<dom.Node> nodes) sync* {
        for (final node in nodes) {
          if (node is dom.Element &&
              node.attributes.containsKey('data-image-slot')) {
            yield node;
            continue;
          }
          if (node is dom.Element &&
              (['div', 'section', 'article'].contains(node.localName) ||
                  (node.localName == 'p' &&
                      node.querySelector('img') != null &&
                      node.text.trim().isEmpty)) &&
              node.children.isNotEmpty) {
            yield* flatten(node.nodes);
          } else {
            yield node;
          }
        }
      }

      final elements = flatten(html.parseFragment(source).nodes);
      document.addPage(
        pdf.MultiPage(
          maxPages: 200,
          pageTheme: pdf.PageTheme(
            pageFormat: paper,
            margin: pdf.EdgeInsets.all(
              _number(style, 'margin', 15, 5, 45) * PdfPageFormat.mm,
            ),
            theme: pdf.ThemeData.withFont(
              base: font,
              bold: latoBold,
              italic: latoItalic,
            ),
            buildBackground: (_) => pdf.FullPage(
              ignoreMargins: true,
              child: pdf.Container(
                color: _pdfColor(style['pageColour'], Colors.white),
              ),
            ),
          ),
          header: (_) =>
              style['hideLogo'] != true &&
                  (index == 0 || style['repeatLogo'] != false)
              ? pdf.Padding(
                  padding: const pdf.EdgeInsets.only(bottom: 12),
                  child: pdf.Align(
                    alignment: style['logoAlign'] == 'right'
                        ? pdf.Alignment.centerRight
                        : style['logoAlign'] == 'center'
                        ? pdf.Alignment.center
                        : pdf.Alignment.centerLeft,
                    child: pdf.Image(
                      pdf.MemoryImage(logo),
                      width: _number(style, 'logoWidth', 150, 40, 280),
                      height: _number(style, 'logoHeight', 70, 20, 140),
                    ),
                  ),
                )
              : pdf.SizedBox(),
          footer: (context) => pdf.Row(
            mainAxisAlignment: pdf.MainAxisAlignment.spaceBetween,
            children: [
              pdf.Expanded(
                child: pdf.Text(
                  label(
                    style['footerText'] ??
                        'Dietograms · Nutrition Intelligence',
                  ),
                ),
              ),
              pdf.Text('${context.pageNumber} / ${context.pagesCount}'),
            ],
          ),
          build: (_) => [
            for (final node in elements)
              if (node is dom.Element &&
                  node.attributes.containsKey('data-image-slot'))
                pdfImageElement(
                  node,
                  paper.width -
                      2 *
                          _number(style, 'margin', 15, 5, 45) *
                          PdfPageFormat.mm,
                )
              else if (node is dom.Element &&
                  node.localName == 'table' &&
                  node.querySelector('tr') != null)
                pdfTable(node)
              else if (node is dom.Element &&
                  node.localName == 'img' &&
                  logoBytes(node.attributes['src']) != null)
                pdfImageElement(
                  node,
                  paper.width -
                      2 *
                          _number(style, 'margin', 15, 5, 45) *
                          PdfPageFormat.mm,
                )
              else if (label(node.text).trim().isNotEmpty)
                pdf.Container(
                  color:
                      node is dom.Element &&
                          RegExp(r'background-color:\s*(#[0-9a-fA-F]{6})')
                              .hasMatch(node.attributes['style'] ?? '')
                      ? PdfColor.fromHex(
                          RegExp(r'background-color:\s*(#[0-9a-fA-F]{6})')
                              .firstMatch(node.attributes['style'] ?? '')!
                              .group(1)!,
                        )
                      : null,
                  padding: pdf.EdgeInsets.only(
                    bottom: _number(style, 'paragraphGap', 12, 0, 48),
                  ),
                  child: pdf.RichText(
                    text: pdfSpan(
                      node,
                      pdf.TextStyle(
                        color:
                            node is dom.Element &&
                                ['h1', 'h2'].contains(node.localName)
                            ? _pdfColor(
                                style['colour'],
                                const Color(0xff4a2574),
                              )
                            : _pdfColor(
                                style['textColour'],
                                const Color(0xff303039),
                              ),
                        lineSpacing:
                            _number(style, 'lineHeight', 1.6, 1, 3) * 3,
                        fontSize:
                            node is dom.Element &&
                                ['h1', 'h2'].contains(node.localName)
                            ? (node.localName == 'h2'
                                  ? _number(style, 'headingSize', 24, 12, 60) *
                                        .72
                                  : _number(style, 'headingSize', 24, 12, 60))
                            : _number(style, 'size', 14, 8, 72),
                      ),
                    ),
                  ),
                ),
          ],
        ),
      );
    }
    return document.save();
  }

  Future<void> export() async {
    try {
      await Printing.sharePdf(
        bytes: await pdfBytes(),
        filename: 'dietograms-$id.pdf',
      );
    } catch (_) {
      if (mounted) message(context, 'Could not export this report.');
    }
  }

  Future<void> exportData({required bool word}) async {
    try {
      final values = {
        ...plan,
        'style': style,
        'documentPages': exportPages,
        'documentManualBreaks': breaks,
        'documentHtml': exportPages.join(),
      };
      if (!word) {
        await FilePicker.saveFile(
          fileName: 'dietograms-$id.json',
          bytes: Uint8List.fromList(
            utf8.encode(const JsonEncoder.withIndent('  ').convert(values)),
          ),
          mimeType: 'application/json',
        );
        return;
      }
      const escape = HtmlEscape();
      const allowed = {
        'p',
        'div',
        'span',
        'h1',
        'h2',
        'h3',
        'h4',
        'b',
        'strong',
        'i',
        'em',
        'u',
        's',
        'br',
        'hr',
        'ul',
        'ol',
        'li',
        'blockquote',
        'a',
        'img',
        'table',
        'caption',
        'thead',
        'tbody',
        'tfoot',
        'tr',
        'td',
        'th',
      };
      String safe(dom.Node node) {
        if (node is! dom.Element) return escape.convert(node.text ?? '');
        final tag = node.localName;
        if (tag == 'script' || tag == 'style') return '';
        final content = node.nodes.map(safe).join();
        if (!allowed.contains(tag)) return content;
        final attrs = StringBuffer();
        for (final key in ['style', 'colspan', 'rowspan', 'width', 'height']) {
          final value = node.attributes[key];
          if (value != null &&
              !RegExp(
                r'url\s*\(|expression|javascript|@import',
                caseSensitive: false,
              ).hasMatch(value)) {
            attrs.write(' $key="${escape.convert(value)}"');
          }
        }
        if (tag == 'a' &&
            Uri.tryParse(node.attributes['href'] ?? '')?.scheme == 'https') {
          attrs.write(' href="${escape.convert(node.attributes['href']!)}"');
        }
        if (tag == 'img') {
          final src = node.attributes['src'];
          return logoBytes(src) == null
              ? ''
              : '<img src="${escape.convert(src!)}"$attrs>';
        }
        if (tag == 'br' || tag == 'hr') return '<$tag>';
        return '<$tag$attrs>$content</$tag>';
      }

      final asset = await rootBundle.load(dietogramsLogoAsset);
      final fallbackLogo =
          'data:image/png;base64,${base64Encode(asset.buffer.asUint8List())}';
      final source = logoBytes(style['logo']) == null
          ? fallbackLogo
          : label(style['logo']);
      final title = escape.convert(label(plan['name']));
      final footer = escape.convert(
        label(style['footerText'] ?? 'Dietograms · Nutrition Intelligence'),
      );
      final font = label(style['font'])
          .replaceAll(RegExp(r'[^a-zA-Z0-9 ]'), '');
      final document = StringBuffer(
        '<!doctype html><html><head><meta charset="utf-8"><title>$title</title>'
        '<style>body{font-family:"$font",Arial;font-size:${_number(style, 'size', 14, 8, 72)}px;color:${label(style['textColour'] ?? '#303039')};background:${label(style['pageColour'] ?? '#ffffff')};line-height:${_number(style, 'lineHeight', 1.6, 1, 3)}}'
        '@page{size:${paper.width / PdfPageFormat.mm}mm ${paper.height / PdfPageFormat.mm}mm;margin:${_number(style, 'margin', 15, 5, 45)}mm}h1,h2,h3{color:${label(style['colour'] ?? '#155540')}}p{margin-bottom:${_number(style, 'paragraphGap', 12, 0, 48)}px}table{width:100%;border-collapse:collapse}th,td{border:1px solid #444;padding:8px}'
        'img{max-width:100%}.practice-logo{width:${_number(style, 'logoWidth', 150, 40, 280)}px;height:${_number(style, 'logoHeight', 70, 20, 140)}px;object-fit:contain}footer{margin-top:20px}</style></head><body>',
      );
      for (final (index, page) in exportPages.indexed) {
        document.write(
          '<div${index > 0 ? ' style="page-break-before:always"' : ''}>',
        );
        if (style['hideLogo'] != true &&
            (index == 0 || style['repeatLogo'] != false)) {
          document.write(
            '<div style="text-align:${style['logoAlign'] ?? 'left'}"><img class="practice-logo" alt="Practice logo" src="$source"></div>',
          );
        }
        document.write(html.parseFragment(page).nodes.map(safe).join());
        document.write(
          '<footer>$footer · ${index + 1} / ${pages.length}</footer></div>',
        );
      }
      document.write('</body></html>');
      await FilePicker.saveFile(
        fileName: 'dietograms-$id.doc',
        bytes: Uint8List.fromList(utf8.encode(document.toString())),
        mimeType: 'application/msword',
      );
    } catch (_) {
      if (mounted) message(context, 'Could not export this report.');
    }
  }

  Future<void> pickBodyImage(
    dom.DocumentFragment fragment, {
    dom.Element? slot,
  }) async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['png', 'jpg', 'jpeg'],
      );
      if (picked.isEmpty || !mounted) return;
      final length = await picked.first.length();
      if (!mounted) return;
      if (length == null || length > 500000) {
        message(context, 'Choose an image smaller than 500 KB.');
        return;
      }
      final bytes = await picked.first.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 500000) {
        message(context, 'Choose an image smaller than 500 KB.');
        return;
      }
      final png =
          bytes.length > 8 &&
          bytes[0] == 137 &&
          bytes[1] == 80 &&
          bytes[2] == 78 &&
          bytes[3] == 71;
      final jpg = bytes.length > 3 && bytes[0] == 255 && bytes[1] == 216;
      if (!png && !jpg) {
        message(context, 'Choose a valid PNG or JPEG image.');
        return;
      }
      final image = dom.Element.tag('img')
        ..attributes['src'] =
            'data:image/${png ? 'png' : 'jpeg'};base64,${base64Encode(bytes)}'
        ..attributes['alt'] = picked.first.name;
      if (slot != null && slot.localName == 'img') {
        image.attributes['style'] =
            slot.attributes['style'] ?? 'max-width:100%;height:auto';
        slot.replaceWith(image);
      } else if (slot != null) {
        slot.nodes.clear();
        slot.append(image);
      } else {
        fragment.append(image);
      }
      update(fragment);
    } catch (_) {
      if (mounted) message(context, 'Could not read this image.');
    }
  }

  Future<void> removePage() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this page?'),
        content: const Text(
          'Its contents will be removed. You can undo this before closing the editor.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove page'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    change(() {
      pages.removeAt(page);
      breaks.removeAt(page);
      if (page >= pages.length) page--;
    });
  }

  void pageBreak(dom.DocumentFragment fragment) {
    change(() {
      pages.insert(page + 1, '<p></p>');
      breaks.insert(page + 1, true);
      page++;
    });
  }

  pdf.Widget pdfImageElement(dom.Element node, double availableWidth) {
    final slot = node.attributes.containsKey('data-image-slot');
    final image = node.localName == 'img' ? node : node.querySelector('img');
    final bytes = logoBytes(image?.attributes['src']);
    final align = elementAlignment(node);
    final height = image == null ? 115.0 : imageHeight(image, 0) * .75;
    final width = availableWidth * widthFactor(node);
    final fit =
        RegExp(r'object-fit:\s*cover')
            .hasMatch(image?.attributes['style'] ?? '')
        ? pdf.BoxFit.cover
        : pdf.BoxFit.contain;
    return pdf.Align(
      alignment: align == Alignment.centerRight
          ? pdf.Alignment.centerRight
          : align == Alignment.center
          ? pdf.Alignment.center
          : pdf.Alignment.centerLeft,
      child: pdf.Container(
        width: width,
        margin: const pdf.EdgeInsets.only(bottom: 14),
        padding: pdf.EdgeInsets.all(slot ? 10 : 0),
        decoration: slot
            ? pdf.BoxDecoration(
                color: PdfColor.fromHex('#f7faef'),
                border: pdf.Border.all(color: PdfColor.fromHex('#8bad58')),
              )
            : null,
        child: pdf.ConstrainedBox(
          constraints: const pdf.BoxConstraints(maxHeight: 440),
          child: bytes == null
              ? pdf.SizedBox(
                  height: 115,
                  child: pdf.Center(child: pdf.Text('Image')),
                )
              : pdf.Image(
                  pdf.MemoryImage(bytes),
                  width: width,
                  height: height == 0 ? null : height,
                  fit: fit,
                ),
        ),
      ),
    );
  }

  Future<void> elementLayout(
    dom.DocumentFragment fragment,
    dom.Element node,
  ) async {
    final image = node.localName == 'img' ? node : node.querySelector('img');
    final values = await editFields(
      context,
      'Element size & alignment',
      const [
        Field('width', 'Width (% of page)', min: 5, max: 100),
        Field('height', 'Image height (px, 0 = automatic)', min: 0, max: 600),
        Field('align', 'Alignment', options: ['Left', 'Center', 'Right']),
        Field('fit', 'Image fit', options: ['Contain', 'Cover']),
        Field('alt', 'Image description', optional: true),
      ],
      {
        'width':
            double.tryParse(
              RegExp(r'width:\s*([0-9.]+)%')
                      .firstMatch(node.attributes['style'] ?? '')
                      ?.group(1) ??
                  '',
            ) ??
            100,
        'height':
            double.tryParse(
              RegExp(r'height:\s*([0-9.]+)px')
                      .firstMatch(image?.attributes['style'] ?? '')
                      ?.group(1) ??
                  '',
            ) ??
            0,
        'align': 'Left',
        'fit': 'Contain',
        'alt': image?.attributes['alt'] ?? '',
      },
    );
    if (values == null || !mounted) return;
    final align = label(values['align']).toLowerCase(),
        height = (values['height'] as num).toDouble();
    final attrs =
        'width:${values['width']}%;max-width:100%;margin-left:${align == 'left' ? '0' : 'auto'};margin-right:${align == 'right' ? '0' : 'auto'};text-align:$align';
    node.attributes['style'] = '${node.attributes['style'] ?? ''};$attrs';
    for (final img
        in node.localName == 'img' ? [node] : node.querySelectorAll('img')) {
      img.attributes['style'] =
          'width:100%;height:${height == 0 ? 'auto' : '${height}px'};max-height:600px;object-fit:${label(values['fit']).toLowerCase()}';
      if (node.localName == 'img') {
        img.attributes['style'] = '${img.attributes['style']};$attrs';
      }
      img.attributes['alt'] = label(values['alt']);
    }
    if (node.attributes.containsKey('data-image-slot')) {
      node.attributes['style'] =
          '${node.attributes['style']};height:${height == 0 ? 'auto' : '${height}px'}';
    }
    update(fragment);
  }

  double imageHeight(dom.Element node, double fallback) =>
      (double.tryParse(
                RegExp(r'(?:^|;)\s*height:\s*([0-9.]+)px')
                        .firstMatch(node.attributes['style'] ?? '')
                        ?.group(1) ??
                    '',
              ) ??
              fallback)
          .clamp(0, 600)
          .toDouble();
  double widthFactor(dom.Element node) =>
      ((double.tryParse(
                    RegExp(r'(?:^|;)\s*width:\s*([0-9.]+)%')
                            .allMatches(node.attributes['style'] ?? '')
                            .lastOrNull
                            ?.group(1) ??
                        '',
                  ) ??
                  100) /
              100)
          .clamp(.05, 1)
          .toDouble();
  Alignment elementAlignment(dom.Element node) =>
      RegExp(r'text-align:\s*right').hasMatch(node.attributes['style'] ?? '')
      ? Alignment.centerRight
      : RegExp(r'text-align:\s*center').hasMatch(node.attributes['style'] ?? '')
      ? Alignment.center
      : Alignment.centerLeft;

  Future<void> moveLogo(dom.DocumentFragment fragment) async {
    final logo =
        logoBytes(style['logo']) ??
        (await rootBundle.load(dietogramsLogoAsset)).buffer.asUint8List();
    if (!mounted) return;
    final img = dom.Element.tag('img')
      ..attributes['src'] = 'data:image/png;base64,${base64Encode(logo)}'
      ..attributes['alt'] = 'Practice logo'
      ..attributes['style'] = 'width:25%;max-width:100%;height:auto';
    fragment.nodes.insert(0, img);
    change(() {
      style['hideLogo'] = true;
      style['freeLayout'] = true;
      pages[page] = fragment.outerHtml;
    });
  }

  void insertElement(dom.DocumentFragment fragment, String kind) {
    final source = switch (kind) {
      'image' => imageSlot(newId('image')),
      'heading' => '<h2>New heading</h2>',
      'list' => '<ul><li>Add a list item</li></ul>',
      'checklist' => '<ul><li>☐ Add a checklist item</li></ul>',
      'callout' => '<blockquote>Add an important note.</blockquote>',
      'signoff' => '<p><strong>Practitioner sign-off</strong><br>Prepared by: ____________________<br>Review date: ____________________</p>',
      _ => '<hr>',
    };
    fragment.append(html.parseFragment(source));
    update(fragment);
  }

  Future<void> chooseTemplate() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choose a document template'),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Creates a new draft version. Your original is preserved. No credits are used.',
                ),
                const SizedBox(height: 16),
                for (final template in documentTemplates)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.description_outlined,
                        color: Color(
                          int.parse(
                            'ff${label(template['accent']).substring(1)}',
                            radix: 16,
                          ),
                        ),
                      ),
                      title: Text(label(template['name'])),
                      subtitle: Text(
                        '${template['description']} · ${template['pages']} pages',
                      ),
                      onTap: () =>
                          Navigator.pop(context, label(template['id'])),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (choice != null && mounted) await duplicate(templateId: choice);
  }

  dom.Node? nextDocumentNode(dom.Node node) {
    final siblings = node.parentNode!.nodes;
    final index = siblings.indexOf(node);
    return index + 1 < siblings.length ? siblings[index + 1] : null;
  }

  Widget managedBlock(
    dom.DocumentFragment fragment,
    dom.Node node,
    Object index,
    Color ink,
  ) {
    final content = block(fragment, node, index, ink);
    if (!editable ||
        node is! dom.Element ||
        ((['div', 'section', 'article'].contains(node.localName) ||
                (node.localName == 'p' &&
                    node.querySelector('img') != null &&
                    node.text.trim().isEmpty)) &&
            !node.attributes.containsKey('data-image-slot'))) {
      return content;
    }
    return DragTarget<dom.Element>(
      onWillAcceptWithDetails: (details) =>
          !busy && details.data != node && !details.data.contains(node),
      onAcceptWithDetails: (details) {
        final dragged = details.data;
        change(() {
          final parent = node.parentNode!;
          dragged.remove();
          parent.insertBefore(dragged, node);
          style['freeLayout'] = true;
          pages[page] = fragment.outerHtml;
        });
      },
      builder: (context, candidates, rejected) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                LongPressDraggable<dom.Element>(
                  data: node,
                  maxSimultaneousDrags: busy ? 0 : 1,
                  feedback: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Move element'),
                    ),
                  ),
                  child: const Tooltip(
                    message: 'Hold and drag to move element',
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(Icons.drag_indicator, size: 18),
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Document element actions',
                  enabled: !busy,
                  onSelected: (action) async {
                    if (action == 'replace-image') {
                      await pickBodyImage(fragment, slot: node);
                      return;
                    }
                    if (action == 'layout') {
                      await elementLayout(fragment, node);
                      return;
                    }
                    change(() {
                      if (action == 'delete') node.remove();
                      if (action == 'previous-page' && page > 0) {
                        node.remove();
                        pages[page - 1] += node.outerHtml;
                      }
                      if (action == 'next-page') {
                        node.remove();
                        if (page + 1 == pages.length) {
                          pages.add(node.outerHtml);
                          breaks.add(true);
                        } else {
                          pages[page + 1] = node.outerHtml + pages[page + 1];
                        }
                      }
                      if (action == 'duplicate') {
                        final copy = node.clone(true);
                        for (final slot in [
                          copy,
                          ...copy.querySelectorAll('[data-image-slot]'),
                        ]) {
                          if (slot.attributes.containsKey('data-image-slot')) {
                            slot.attributes['data-image-slot'] = newId('image');
                          }
                        }
                        node.parentNode!.insertBefore(
                          copy,
                          nextDocumentNode(node),
                        );
                      }
                      if (action == 'up') {
                        final previous = node.previousElementSibling;
                        if (previous != null) {
                          final parent = node.parentNode!;
                          node.remove();
                          parent.insertBefore(node, previous);
                        }
                      }
                      if (action == 'down') {
                        final next = node.nextElementSibling;
                        if (next != null) {
                          final parent = node.parentNode!;
                          final after = nextDocumentNode(next);
                          node.remove();
                          parent.insertBefore(node, after);
                        }
                      }
                      style['freeLayout'] = true;
                      pages[page] = fragment.outerHtml;
                    });
                  },
                  itemBuilder: (_) => [
                    if (node.localName == 'img' ||
                        node.attributes.containsKey('data-image-slot'))
                      const PopupMenuItem(
                        value: 'replace-image',
                        child: Text('Insert / replace image'),
                      ),
                    PopupMenuItem(
                      value: 'layout',
                      child: Text('Size & alignment'),
                    ),
                    PopupMenuItem(
                      value: 'previous-page',
                      child: Text('Move to previous page'),
                    ),
                    PopupMenuItem(
                      value: 'next-page',
                      child: Text('Move to next page'),
                    ),
                    PopupMenuItem(value: 'up', child: Text('Move up')),
                    PopupMenuItem(value: 'down', child: Text('Move down')),
                    PopupMenuItem(
                      value: 'duplicate',
                      child: Text('Duplicate element'),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete element'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Align(
            alignment: elementAlignment(node),
            child: FractionallySizedBox(
              widthFactor: widthFactor(node),
              child: content,
            ),
          ),
        ],
      ),
    );
  }

  Widget block(
    dom.DocumentFragment fragment,
    dom.Node node,
    Object index,
    Color ink,
  ) {
    if (node is dom.Element && node.attributes.containsKey('data-image-slot')) {
      final image = node.querySelector('img'),
          bytes = logoBytes(image?.attributes['src']);
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(
          minHeight: node.attributes['data-image-slot'] == 'cover-hero'
              ? 320
              : 150,
        ),
        decoration: BoxDecoration(
          color: const Color(0xfff7faef),
          border: Border.all(color: const Color(0xff8bad58)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (bytes != null)
              Image.memory(
                bytes,
                height: imageHeight(image!, 140),
                fit:
                    (image.attributes['style'] ?? '').contains(
                      'object-fit:cover',
                    )
                    ? BoxFit.cover
                    : BoxFit.contain,
              )
            else
              const Text('Image'),
            if (editable)
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => pickBodyImage(fragment, slot: node),
                    child: Text(
                      image == null ? 'Insert image' : 'Replace image',
                    ),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () {
                            node.remove();
                            update(fragment);
                          },
                    child: const Text('Delete box'),
                  ),
                ],
              ),
          ],
        ),
      );
    }
    if (node is dom.Element &&
        (['div', 'section', 'article'].contains(node.localName) ||
            (node.localName == 'p' &&
                node.querySelector('img') != null &&
                node.text.trim().isEmpty)) &&
        node.children.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in node.nodes.toList().indexed)
            managedBlock(fragment, child, '$index/$i', ink),
        ],
      );
    }
    if (node is dom.Element && node.localName == 'img') {
      final bytes = logoBytes(node.attributes['src']);
      return bytes == null
          ? const Text('Image unavailable')
          : Column(
              children: [
                Image.memory(
                  bytes,
                  fit:
                      (node.attributes['style'] ?? '').contains(
                        'object-fit:cover',
                      )
                      ? BoxFit.cover
                      : BoxFit.contain,
                  height: imageHeight(node, 180),
                ),
                if (editable)
                  TextButton(
                    onPressed: () {
                      node.remove();
                      update(fragment);
                    },
                    child: const Text('Remove image'),
                  ),
              ],
            );
    }
    if (node is dom.Element && node.localName == 'table') {
      var editedTable = node;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (node.querySelector('caption') != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                node.querySelector('caption')!.text,
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          DocumentTableEditor(
            key: ValueKey('$page/table/$index'),
            source: node.outerHtml,
            editable: editable && !busy,
            onChanged: (source) {
              final replacement = html.parseFragment(source).children.first;
              if (editedTable.parentNode == null) return;
              editedTable.replaceWith(replacement);
              editedTable = replacement;
              update(fragment);
            },
          ),
          if (editable)
            Wrap(
              children: [
                TextButton(
                  onPressed: () => editTable(fragment, node),
                  child: const Text('Table properties'),
                ),
                TextButton(
                  onPressed: () {
                    node.remove();
                    update(fragment);
                  },
                  child: const Text('Delete table'),
                ),
              ],
            ),
        ],
      );
    }
    var editedElement = node is dom.Element ? node : null;
    final textStyle = TextStyle(
      fontFamily: label(style['font']),
      color: ink,
      height: _number(style, 'lineHeight', 1.6, 1, 3),
      fontSize: _number(style, 'size', 14, 8, 72),
    );
    return Padding(
      padding: EdgeInsets.only(
        bottom: _number(style, 'paragraphGap', 12, 0, 48),
      ),
      child: editable && !busy && node is dom.Element
          ? RichDocumentBlock(
              key: ValueKey('$page/$index'),
              source: node.outerHtml,
              style: textStyle,
              onPageBreak: (before, after) {
                final parent = node.parentNode!;
                final index = parent.nodes.indexOf(node);
                final beforeNode = node.clone(false)..innerHtml = before;
                final marker = dom.Element.tag('hr')
                  ..attributes['data-dia-page-break'] = 'true';
                final afterNode = dom.Element.tag('p')..innerHtml = after;
                parent.nodes.insertAll(index, [beforeNode, marker, afterNode]);
                node.remove();
                final parts = splitDocumentAtMarker(fragment);
                change(() {
                  pages[page] = parts.first;
                  pages.insert(page + 1, parts.last);
                  breaks.insert(page + 1, true);
                  page++;
                });
              },
              onChanged: (source) {
                final replacement = html.parseFragment(source).nodes.toList();
                final current = editedElement, next = replacement.first;
                if (current == null ||
                    current.parentNode == null ||
                    next is! dom.Element) {
                  return;
                }
                final priorStyle = current.attributes['style'] ?? '';
                for (final attr in current.attributes.entries) {
                  next.attributes.putIfAbsent(attr.key, () => attr.value);
                }
                final declarations = <String, String>{};
                for (final entry
                    in '$priorStyle;${next.attributes['style'] ?? ''}'.split(
                      ';',
                    )) {
                  final separator = entry.indexOf(':');
                  if (separator > 0) {
                    declarations[entry.substring(0, separator).trim()] = entry
                        .substring(separator + 1)
                        .trim();
                  }
                }
                next.attributes['style'] = declarations.entries
                    .map((entry) => '${entry.key}:${entry.value}')
                    .join(';');
                current.replaceWith(next);
                editedElement = next;
                update(fragment);
              },
            )
          : Text.rich(reportSpan(node, textStyle)),
    );
  }

  Widget tablePreview(dom.DocumentFragment fragment, dom.Element table) =>
      DocumentTableEditor(
        key: ValueKey('$page/table/${fragment.nodes.indexOf(table)}'),
        source: table.outerHtml,
        editable: editable && !busy,
        onChanged: (source) {
          table.replaceWith(html.parseFragment(source).children.first);
          update(fragment);
        },
      );

  Widget documentSheet(
    dom.DocumentFragment fragment,
    Uint8List? logo,
    Alignment alignment,
    Color ink,
    BoxConstraints box,
  ) {
    final flow = box.maxWidth < 600 || style['layout'] == 'Pageless';
    final paperHeight = box.maxWidth * paper.height / paper.width;
    final content = [
      for (final (index, node) in fragment.nodes.toList().indexed)
        managedBlock(fragment, node, index, ink),
    ];
    return Container(
      key: const ValueKey('document-sheet'),
      height: flow ? null : paperHeight,
      constraints: BoxConstraints(minHeight: paperHeight),
      color: _color(style['pageColour'], Colors.white),
      padding: EdgeInsets.all(
        _number(style, 'margin', 15, 5, 45) *
            box.maxWidth /
            (paper.width / PdfPageFormat.mm),
      ),
      child: Column(
        mainAxisSize: flow ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (style['hideLogo'] != true &&
              (page == 0 || style['repeatLogo'] != false))
            Container(
              color: logo == null ? logoBackground : null,
              padding: const EdgeInsets.all(8),
              child: Align(
                alignment: alignment,
                child: logo == null
                    ? const DietogramsLogo(width: 150)
                    : Image.memory(
                        logo,
                        width: _number(style, 'logoWidth', 150, 40, 280),
                        height: _number(style, 'logoHeight', 70, 20, 140),
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) =>
                            const Text('Logo could not be displayed'),
                      ),
              ),
            ),
          if (flow)
            Column(
              key: const ValueKey('flowing-document-content'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: content,
            )
          else
            Expanded(child: ListView(primary: false, children: content)),
          const Divider(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  label(
                    style['footerText'] ??
                        'Dietograms · Nutrition Intelligence',
                  ),
                  style: TextStyle(color: ink, fontSize: 11),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${page + 1} / ${pages.length}',
                style: TextStyle(color: ink, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fragment = html.parseFragment(pages[page]);
    final logo = logoBytes(style['logo']);
    final align = switch (style['logoAlign']) {
      'right' => Alignment.centerRight,
      'center' => Alignment.center,
      _ => Alignment.centerLeft,
    };
    final ink = _color(style['textColour'], const Color(0xff303039));
    final phone = MediaQuery.sizeOf(context).width < 600;
    final tools = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (!widget.testSession)
          TextButton(
            onPressed: () => openClient(
              context,
              widget.workspace,
              label(plan['clientId']),
              tab: 4,
            ),
            child: const Text('Plan history'),
          ),
        if (!widget.testSession)
          TextButton(
            onPressed: () => showAssessment(context, plan),
            child: const Text('Questionnaire'),
          ),
        if (!widget.testSession)
          TextButton(
            onPressed: () => openIntake(
              context,
              widget.workspace,
              label(plan['clientId']),
              revisionPlan: plan,
            ),
            child: const Text('Revise plan'),
          ),
        if (!phone)
          OutlinedButton.icon(
            onPressed: busy ? null : chooseTemplate,
            icon: const Icon(Icons.dashboard_customize_outlined),
            label: const Text('Templates'),
          ),
        if (editable) ...[
          IconButton(
            tooltip: 'Undo document change',
            onPressed: busy || undoHistory.isEmpty ? null : () => history(true),
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: 'Redo document change',
            onPressed: busy || redoHistory.isEmpty
                ? null
                : () => history(false),
            icon: const Icon(Icons.redo),
          ),
          OutlinedButton(
            onPressed: busy ? null : () => moveLogo(fragment),
            child: const Text('Move logo into document'),
          ),
          PopupMenuButton<String>(
            tooltip: 'Insert document element',
            child: const Chip(
              avatar: Icon(Icons.add, size: 18),
              label: Text('Insert element'),
            ),
            onSelected: (kind) => insertElement(fragment, kind),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'image', child: Text('Image box')),
              PopupMenuItem(value: 'heading', child: Text('Heading')),
              PopupMenuItem(value: 'list', child: Text('List')),
              PopupMenuItem(value: 'checklist', child: Text('Checklist')),
              PopupMenuItem(value: 'callout', child: Text('Callout')),
              PopupMenuItem(
                value: 'signoff',
                child: Text('Practitioner sign-off'),
              ),
              PopupMenuItem(value: 'divider', child: Text('Divider')),
            ],
          ),
          OutlinedButton(
            onPressed: busy ? null : () => pickBodyImage(fragment),
            child: const Text('Insert image'),
          ),
          OutlinedButton(
            onPressed: busy ? null : () => pageBreak(fragment),
            child: const Text('Page break'),
          ),
          OutlinedButton(
            onPressed: busy ? null : layout,
            child: const Text('Appearance'),
          ),
          OutlinedButton(
            onPressed: busy ? null : pickLogo,
            child: Text(logo == null ? 'Insert logo' : 'Replace logo'),
          ),
          if (logo != null)
            TextButton(
              onPressed: busy
                  ? null
                  : () => change(() {
                      style.remove('logo');
                      style['hideLogo'] = true;
                    }),
              child: const Text('Remove logo'),
            ),
          OutlinedButton(
            onPressed: busy ? null : () => editText(fragment),
            child: const Text('Add text'),
          ),
          OutlinedButton(
            onPressed: busy ? null : () => editTable(fragment),
            child: const Text('Insert table'),
          ),
          OutlinedButton(
            onPressed: busy
                ? null
                : () => change(() {
                    pages.add('');
                    breaks.add(true);
                    page = pages.length - 1;
                  }),
            child: const Text('Add page'),
          ),
          if (pages.length > 1)
            TextButton(
              onPressed: busy ? null : removePage,
              child: const Text('Remove page'),
            ),
          if (!phone)
            FilledButton(
              onPressed: busy ? null : save,
              child: Text(
                busy
                    ? 'Saving…'
                    : widget.testSession
                    ? 'Keep session edits'
                    : 'Save draft',
              ),
            ),
          if (!widget.testSession)
            OutlinedButton(
              onPressed: busy ? null : () => save(publish: true),
              child: const Text('Publish'),
            ),
        ] else if (plan['status'] != 'Draft')
          OutlinedButton(
            onPressed: duplicate,
            child: const Text('Create draft version'),
          ),
        if (!phone)
          OutlinedButton(
            onPressed: busy ? null : export,
            child: const Text('Export PDF'),
          ),
        PopupMenuButton<bool>(
          enabled: !busy,
          tooltip: 'More export formats',
          onSelected: (word) => exportData(word: word),
          itemBuilder: (_) => const [
            PopupMenuItem(value: true, child: Text('Word-compatible document')),
            PopupMenuItem(value: false, child: Text('Structured JSON')),
          ],
        ),
      ],
    );
    return PopScope(
      canPop: !dirty && !busy,
      onPopInvokedWithResult: (popped, _) async {
        if (popped || busy) return;
        final discard = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Discard unsaved report edits?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep editing'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Discard'),
              ),
            ],
          ),
        );
        if (discard == true && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            label(plan['name']),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            if (plan['status'] == 'Draft')
              IconButton(
                tooltip: reading ? 'Edit document' : 'Preview document',
                onPressed: () => setState(() {
                  FocusScope.of(context).unfocus();
                  reading = !reading;
                }),
                icon: Icon(
                  reading ? Icons.edit_outlined : Icons.visibility_outlined,
                ),
              ),
            if (MediaQuery.viewInsetsOf(context).bottom > 0)
              IconButton(
                tooltip: 'Dismiss keyboard',
                onPressed: () => FocusScope.of(context).unfocus(),
                icon: const Icon(Icons.keyboard_hide_outlined),
              ),
          ],
        ),
        body: ListView(
          key: const ValueKey('report-scroll'),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.testSession) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: const Text(
                  'Test output · Simulated generation. Not saved to your practice. No credits used.',
                ),
              ),
            ],
            if (phone) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: busy ? null : chooseTemplate,
                    icon: const Icon(Icons.dashboard_customize_outlined),
                    label: const Text('Templates'),
                  ),
                  if (editable)
                    FilledButton(
                      onPressed: busy ? null : save,
                      child: Text(
                        busy
                            ? 'Saving…'
                            : widget.testSession
                            ? 'Keep edits'
                            : 'Save draft',
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : export,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Export PDF'),
                  ),
                ],
              ),
              ExpansionTile(
                key: const ValueKey('document-tools'),
                tilePadding: EdgeInsets.zero,
                leading: const Icon(Icons.tune),
                title: const Text('Document tools'),
                subtitle: const Text(
                  'Text, tables, images, layout and publishing',
                ),
                children: [tools],
              ),
            ] else
              tools,
            const SizedBox(height: 12),
            Text(
              '${style['pageSize'] ?? 'A4'} · ${style['orientation'] ?? 'Portrait'} · ${editable
                  ? 'Tap text to edit. Select text for formatting.'
                  : reading
                  ? 'Document preview · Tap edit to make changes.'
                  : 'Published report'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: page > 0 ? () => setState(() => page--) : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Flexible(
                  child: PopupMenuButton<int>(
                    tooltip: 'Jump to page',
                    onSelected: (value) => setState(() => page = value),
                    itemBuilder: (_) => [
                      for (var i = 0; i < pages.length; i++)
                        PopupMenuItem(value: i, child: Text('Page ${i + 1}')),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Page ${page + 1} of ${pages.length}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: page + 1 < pages.length
                      ? () => setState(() => page++)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: LayoutBuilder(
                  builder: (context, box) =>
                      documentSheet(fragment, logo, align, ink, box),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
