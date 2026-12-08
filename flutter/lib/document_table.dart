import 'document_content.dart' show documentCellText;

import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

class DocumentCell {
  DocumentCell(this.row, this.column, this.element, this.rows, this.columns);
  int row, column, rows, columns;
  final dom.Element element;
}

class DocumentTableGrid {
  DocumentTableGrid(this.table) {
    final source = table.querySelectorAll('tr');
    rowCount = source.length;
    columnCount = 0;
    for (var r = 0; r < source.length; r++) {
      var c = 0;
      for (final element in source[r].children.where(
        (e) => ['td', 'th'].contains(e.localName),
      )) {
        while (at(r, c) != null) {
          c++;
        }
        final rs = (int.tryParse(element.attributes['rowspan'] ?? '1') ?? 1)
                .clamp(1, 1000),
            cs = (int.tryParse(element.attributes['colspan'] ?? '1') ?? 1)
                .clamp(1, 100);
        cells.add(DocumentCell(r, c, element.clone(true), rs, cs));
        c += cs;
        if (c > columnCount) columnCount = c;
        if (r + rs > rowCount) rowCount = r + rs;
      }
    }
    if (rowCount < 1) rowCount = 1;
    if (columnCount < 1) columnCount = 1;
  }
  final dom.Element table;
  final cells = <DocumentCell>[];
  late int rowCount, columnCount;
  DocumentCell? at(int row, int col) => cells
      .where(
        (c) =>
            row >= c.row &&
            row < c.row + c.rows &&
            col >= c.column &&
            col < c.column + c.columns,
      )
      .firstOrNull;
  void insertRow(int index) {
    if (rowCount >= 1000) return;
    for (final c in cells) {
      if (c.row >= index) {
        c.row++;
      } else if (c.row + c.rows > index) {
        c.rows++;
      }
    }
    rowCount++;
  }

  void insertColumn(int index) {
    if (columnCount >= 100) return;
    for (final c in cells) {
      if (c.column >= index) {
        c.column++;
      } else if (c.column + c.columns > index) {
        c.columns++;
      }
    }
    columnCount++;
  }

  void deleteRow(int index) {
    if (rowCount <= 1) return;
    cells.removeWhere((c) => c.row == index && c.rows == 1);
    for (final c in cells) {
      if (c.row > index) {
        c.row--;
      } else if (c.row <= index && c.row + c.rows > index) {
        c.rows--;
      }
    }
    rowCount--;
  }

  void deleteColumn(int index) {
    if (columnCount <= 1) return;
    cells.removeWhere((c) => c.column == index && c.columns == 1);
    for (final c in cells) {
      if (c.column > index) {
        c.column--;
      } else if (c.column <= index && c.column + c.columns > index) {
        c.columns--;
      }
    }
    columnCount--;
  }

  bool mergeRight(int row, int column) {
    final c = at(row, column);
    if (c == null) return false;
    final next = at(c.row, c.column + c.columns);
    if (next == null || next.row != c.row || next.rows != c.rows) return false;
    c.columns += next.columns;
    c.element.innerHtml = '${c.element.innerHtml}<br>${next.element.innerHtml}';
    cells.remove(next);
    return true;
  }

  void split(int row, int column) {
    final c = at(row, column);
    if (c == null) return;
    final rows = c.rows, cols = c.columns;
    c.rows = c.columns = 1;
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        if (x + y > 0) {
          cells.add(
            DocumentCell(
              c.row + y,
              c.column + x,
              dom.Element.tag(c.element.localName!),
              1,
              1,
            ),
          );
        }
      }
    }
  }

  dom.Element toElement() {
    final result = table.clone(false);
    final caption = table.querySelector('caption');
    if (caption != null) result.append(caption.clone(true));
    for (var r = 0; r < rowCount; r++) {
      final row = dom.Element.tag('tr');
      for (var col = 0; col < columnCount; col++) {
        var c = at(r, col);
        if (c == null) {
          c = DocumentCell(r, col, dom.Element.tag('td'), 1, 1);
          cells.add(c);
        }
        if (c.row != r || c.column != col) continue;
        final element = c.element.clone(true);
        element.attributes.remove('rowspan');
        element.attributes.remove('colspan');
        if (c.rows > 1) element.attributes['rowspan'] = '${c.rows}';
        if (c.columns > 1) element.attributes['colspan'] = '${c.columns}';
        row.append(element);
      }
      result.append(row);
    }
    return result;
  }
}

class DocumentTableEditor extends StatefulWidget {
  const DocumentTableEditor({
    super.key,
    required this.source,
    required this.onChanged,
    required this.editable,
  });
  final String source;
  final ValueChanged<String> onChanged;
  final bool editable;
  @override
  State<DocumentTableEditor> createState() => _DocumentTableEditorState();
}

class _DocumentTableEditorState extends State<DocumentTableEditor> {
  int selectedRow = 0, selectedColumn = 0;
  final horizontalScroll = ScrollController();
  @override
  void dispose() {
    horizontalScroll.dispose();
    super.dispose();
  }

  void command(DocumentTableGrid grid, String command) {
    switch (command) {
      case 'row-before':
        grid.insertRow(selectedRow);
      case 'row-after':
        grid.insertRow(selectedRow + 1);
      case 'column-before':
        grid.insertColumn(selectedColumn);
      case 'column-after':
        grid.insertColumn(selectedColumn + 1);
      case 'delete-row':
        grid.deleteRow(selectedRow);
      case 'delete-column':
        grid.deleteColumn(selectedColumn);
      case 'merge':
        grid.mergeRight(selectedRow, selectedColumn);
      case 'split':
        grid.split(selectedRow, selectedColumn);
    }
    selectedRow = selectedRow.clamp(0, grid.rowCount - 1);
    selectedColumn = selectedColumn.clamp(0, grid.columnCount - 1);
    widget.onChanged(grid.toElement().outerHtml);
  }

  @override
  Widget build(BuildContext context) {
    final table = html.parseFragment(widget.source).querySelector('table')!;
    final grid = DocumentTableGrid(table);
    final padding =
        double.tryParse(table.attributes['data-padding'] ?? '8') ?? 8;
    final border = double.tryParse(table.attributes['data-border'] ?? '1') ?? 1;
    Color colour(String? value, Color fallback) =>
        value != null && RegExp(r'^#[a-fA-F0-9]{6}$').hasMatch(value)
        ? Color(0xff000000 | int.parse(value.substring(1), radix: 16))
        : fallback;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.editable)
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              Text(
                'Cell ${selectedRow + 1}, ${selectedColumn + 1}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              PopupMenuButton<String>(
                tooltip: 'Table rows and columns',
                onSelected: (v) => command(grid, v),
                itemBuilder: (_) => [
                  for (final (key, title) in [
                    ('row-before', 'Insert row above'),
                    ('row-after', 'Insert row below'),
                    ('column-before', 'Insert column left'),
                    ('column-after', 'Insert column right'),
                    ('delete-row', 'Delete selected row'),
                    ('delete-column', 'Delete selected column'),
                    ('merge', 'Merge with cell on right'),
                    ('split', 'Split merged cell'),
                  ])
                    PopupMenuItem(value: key, child: Text(title)),
                ],
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Text('Rows, columns & cells'),
                ),
              ),
            ],
          ),
        LayoutBuilder(
          builder: (context, box) {
            final minimumWidth = grid.columnCount * 112.0;
            final width = box.maxWidth < minimumWidth
                ? minimumWidth
                : box.maxWidth;
            TextStyle cellStyle(DocumentCell c) =>
                Theme.of(context).textTheme.bodyMedium!.copyWith(
                  fontSize: 14,
                  height: 1.4,
                  color: Colors.black,
                  fontWeight: c.element.localName == 'th'
                      ? FontWeight.w700
                      : FontWeight.w400,
                );

            final cellWidth = width / grid.columnCount;
            final heights = List<double>.filled(grid.rowCount, 64);
            for (final c in grid.cells) {
              final painter =
                  TextPainter(
                    text: TextSpan(
                      text: documentCellText(c.element),
                      style: cellStyle(c),
                    ),
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                  )..layout(
                    maxWidth: (cellWidth * c.columns - padding * 2 - border * 2)
                        .clamp(10, double.infinity),
                  );
              final needed =
                  (painter.height + padding * 2 + border * 2 + 16) / c.rows;
              for (
                var r = c.row;
                r < (c.row + c.rows).clamp(0, grid.rowCount);
                r++
              ) {
                if (needed > heights[r]) heights[r] = needed;
              }
              painter.dispose();
            }
            double y(int row) =>
                heights.take(row).fold<double>(0, (a, b) => a + b);
            final tableView = SizedBox(
              width: width,
              height: y(grid.rowCount),
              child: Stack(
                children: [
                  for (final c in grid.cells)
                    Positioned(
                      left: c.column * cellWidth,
                      top: y(c.row),
                      width: c.columns * cellWidth,
                      height:
                          y((c.row + c.rows).clamp(0, grid.rowCount)) -
                          y(c.row),
                      child: GestureDetector(
                        onTap: () => setState(() {
                          selectedRow = c.row;
                          selectedColumn = c.column;
                        }),
                        child: Container(
                          padding: EdgeInsets.all(padding),
                          decoration: BoxDecoration(
                            color: c.element.localName == 'th'
                                ? const Color(0xffedf3ef)
                                : colour(
                                    table.attributes['data-background'],
                                    Colors.white,
                                  ),
                            border: Border.all(
                              color: colour(
                                table.attributes['data-colour'],
                                Colors.black54,
                              ),
                              width: border,
                            ),
                          ),
                          child: widget.editable
                              ? _TableTextInput(
                                  key: ValueKey('${c.row}/${c.column}'),
                                  initialValue: documentCellText(c.element),
                                  style: cellStyle(c),
                                  decoration: const InputDecoration(
                                    filled: false,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                  ),
                                  onTap: () => setState(() {
                                    selectedRow = c.row;
                                    selectedColumn = c.column;
                                  }),
                                  onChanged: (v) {
                                    c.element.text = v;
                                    widget.onChanged(
                                      grid.toElement().outerHtml,
                                    );
                                  },
                                )
                              : Text(
                                  documentCellText(c.element),
                                  style: cellStyle(c),
                                ),
                        ),
                      ),
                    ),
                ],
              ),
            );
            if (width <= box.maxWidth) return tableView;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Swipe to see all columns',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Scrollbar(
                  controller: horizontalScroll,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    key: const ValueKey('document-table-scroll'),
                    controller: horizontalScroll,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(bottom: 12),
                    child: tableView,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TableTextInput extends StatefulWidget {
  const _TableTextInput({
    super.key,
    required this.initialValue,
    required this.style,
    required this.decoration,
    required this.onChanged,
    required this.onTap,
  });
  final String initialValue;
  final TextStyle style;
  final InputDecoration decoration;
  final ValueChanged<String> onChanged;
  final VoidCallback onTap;
  @override
  State<_TableTextInput> createState() => _TableTextInputState();
}

class _TableTextInputState extends State<_TableTextInput> {
  late final controller = TextEditingController(text: widget.initialValue);
  @override
  void didUpdateWidget(covariant _TableTextInput old) {
    super.didUpdateWidget(old);
    if (controller.text != widget.initialValue) {
      controller.value = TextEditingValue(
        text: widget.initialValue,
        selection: TextSelection.collapsed(offset: widget.initialValue.length),
      );
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    maxLines: null,
    style: widget.style,
    decoration: widget.decoration,
    onChanged: widget.onChanged,
    onTap: widget.onTap,
  );
}
