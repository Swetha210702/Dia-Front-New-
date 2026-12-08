import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

/// Adds missing table structure while preserving user-entered values and blanks.
List<String> normalizeDocumentPages(List<String> pages) {
  var number = 0;
  return pages.map((source) {
    final fragment = html.parseFragment(source);
    for (final table in fragment.querySelectorAll('table')) {
      number++;
      final rows = table.querySelectorAll('tr');
      if (rows.isEmpty) continue;
      final first = rows.first.children
          .where((e) => e.localName == 'th' || e.localName == 'td')
          .toList();
      if (first.isEmpty) continue;
      if (table.querySelector('caption') == null) {
        final labels = first.map((c) => c.text.trim()).join(' ').toLowerCase();
        var title = 'Plan details';
        for (
          var previous = table.previousElementSibling;
          previous != null;
          previous = previous.previousElementSibling
        ) {
          if (RegExp(r'^h[1-6]$').hasMatch(previous.localName ?? '')) {
            title = previous.text.trim();
            break;
          }
        }
        if (labels.contains('duration') || labels.contains('prepared on')) {
          title = 'Plan overview';
        } else if (labels.contains('time') && labels.contains('meal')) {
          title = 'Daily meal schedule';
        } else if (labels.startsWith('client') || labels.startsWith('age')) {
          title = 'Client details';
        } else if (labels.contains('shopping')) {
          title = 'Shopping list';
        } else if (labels.startsWith('focus')) {
          title = 'Practical meal notes';
        }
        table.nodes.insert(
          0,
          dom.Element.tag('caption')
            ..classes.add('report-table-title')
            ..text = 'Table $number: $title',
        );
      }
      if (table.querySelector('thead') == null) {
        final head = dom.Element.tag('thead');
        if (first.every((c) => c.localName == 'th')) {
          rows.first.remove();
          head.append(rows.first);
        } else {
          final row = dom.Element.tag('tr');
          for (var i = 0; i < first.length; i++) {
            row.append(
              dom.Element.tag('th')
                ..text = first.length == 2 && first.first.localName == 'th'
                    ? ['Field', 'Value'][i]
                    : 'Column ${i + 1}',
            );
          }
          head.append(row);
        }
        table.insertBefore(head, table.querySelector('tbody'));
      }
      for (final th in table.querySelectorAll('thead th')) {
        final css = <String, String>{};
        for (final entry in (th.attributes['style'] ?? '').split(';')) {
          final i = entry.indexOf(':');
          if (i > 0) {
            css[entry.substring(0, i).trim()] = entry.substring(i + 1).trim();
          }
        }
        css.addAll({
          'color': '#000000',
          'font-weight': '700',
          'background-color': '#edf3ef',
        });
        th.attributes['style'] = css.entries
            .map((e) => '${e.key}:${e.value}')
            .join(';');
      }
    }
    return fragment.outerHtml;
  }).toList();
}

sealed class DocumentContentBlock {
  const DocumentContentBlock();
}

class DocumentHeading extends DocumentContentBlock {
  const DocumentHeading(this.text, this.level);
  final String text;
  final int level;
}

class DocumentParagraph extends DocumentContentBlock {
  const DocumentParagraph(this.text);
  final String text;
}

class DocumentTable extends DocumentContentBlock {
  const DocumentTable(this.title, this.headers, this.rows);
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

/// Shared by the PDF exporter; excludes images and editor-only decorations.
List<DocumentContentBlock> extractDocumentContent(List<String> pages) {
  final result = <DocumentContentBlock>[];
  void visit(dom.Node node) {
    if (node is! dom.Element) {
      final value = node.text?.trim() ?? '';
      if (value.isNotEmpty) result.add(DocumentParagraph(value));
      return;
    }
    if (node.attributes.containsKey('data-image-slot') ||
        node.attributes.containsKey('data-template-controls') ||
        ['img', 'svg', 'script', 'style'].contains(node.localName) ||
        node.classes.any(
          (c) => [
            'report-logo',
            'report-footer',
            'sheet-header',
            'sheet-footer',
          ].contains(c),
        )) {
      return;
    }
    final value = node.text.trim();
    if (RegExp(r'^h[1-6]$').hasMatch(node.localName ?? '')) {
      if (value.isNotEmpty) {
        result.add(
          DocumentHeading(value, int.parse(node.localName!.substring(1))),
        );
      }
      return;
    }
    if (node.localName == 'table') {
      final rows = _tableRows(node);
      if (rows.isEmpty) return;
      result.add(
        DocumentTable(
          node.querySelector('caption')?.text.trim() ?? 'Table',
          rows.first,
          rows.skip(1).toList(),
        ),
      );
      return;
    }
    if (['p', 'li', 'blockquote'].contains(node.localName)) {
      final copy = node.clone(true);
      for (final br in copy.querySelectorAll('br')) {
        br.replaceWith(dom.Text('\n'));
      }
      if (copy.text.trim().isNotEmpty) {
        result.add(DocumentParagraph(copy.text.trim()));
      }
      return;
    }
    for (final child in node.nodes) {
      visit(child);
    }
  }

  for (final source in normalizeDocumentPages(pages)) {
    for (final node in html.parseFragment(source).nodes) {
      visit(node);
    }
  }
  return result;
}

// Expand merged cells into a rectangular export without losing following values.
List<List<String>> _tableRows(dom.Element table) {
  final rows = <List<String>>[];
  final occupied = <(int, int)>{};
  var width = 0;
  final source = table.querySelectorAll('tr');
  for (var r = 0; r < source.length; r++) {
    while (rows.length <= r) {
      rows.add([]);
    }
    var column = 0;
    for (final cell in source[r].children.where(
      (e) => ['th', 'td'].contains(e.localName),
    )) {
      while (occupied.contains((r, column))) {
        column++;
      }
      final columns = (int.tryParse(cell.attributes['colspan'] ?? '1') ?? 1)
          .clamp(1, 100);
      final rowSpan = (int.tryParse(cell.attributes['rowspan'] ?? '1') ?? 1)
          .clamp(1, 100);
      for (var y = r; y < r + rowSpan; y++) {
        while (rows.length <= y) {
          rows.add([]);
        }
        while (rows[y].length < column + columns) {
          rows[y].add('');
        }
        for (var x = column; x < column + columns; x++) {
          occupied.add((y, x));
        }
      }
      rows[r][column] = documentCellText(cell);
      column += columns;
      if (column > width) width = column;
    }
  }
  for (final row in rows) {
    while (row.length < width) {
      row.add('');
    }
  }
  return rows;
}

/// Preserve paragraph and line breaks when a rich table cell becomes plain text.
String documentCellText(dom.Element cell) {
  String visit(dom.Node node) {
    if (node is dom.Text) return node.text;
    if (node is! dom.Element) return '';
    if (node.localName == 'br') return '\n';
    final content = node.nodes.map(visit).join();
    return const ['p', 'div', 'li'].contains(node.localName)
        ? '\n$content\n'
        : content;
  }

  return visit(cell)
      .replaceAll(RegExp(r'[ \t]+\n'), '\n')
      .replaceAll(RegExp(r'\n[ \t]+'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}
