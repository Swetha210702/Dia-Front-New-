import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

const documentFonts = [
  'Manrope',
  'DM Mono',
  'Arial',
  'Aptos',
  'Calibri',
  'Cambria',
  'Candara',
  'Century Gothic',
  'Comic Sans MS',
  'Consolas',
  'Constantia',
  'Corbel',
  'Courier New',
  'Franklin Gothic Medium',
  'Garamond',
  'Georgia',
  'Gill Sans',
  'Helvetica',
  'Helvetica Neue',
  'Impact',
  'Lucida Console',
  'Lucida Sans Unicode',
  'Optima',
  'Palatino',
  'Palatino Linotype',
  'Segoe UI',
  'Tahoma',
  'Times New Roman',
  'Trebuchet MS',
  'Verdana',
  'Baskerville',
  'Didot',
  'Futura',
  'Menlo',
  'Monaco',
  'Book Antiqua',
  'Arial Narrow',
  'system-ui',
  'Inter',
  'Roboto',
  'Lato',
  'Open Sans',
  'Montserrat',
  'System',
];

/// Character attributes survive ordinary text edits and selected-text formatting.
class DocumentTextController extends TextEditingController {
  DocumentTextController(String source) {
    final fragment = html.parseFragment(source);
    final buffer = StringBuffer();
    void visit(dom.Node node, Map<String, String> inherited) {
      final attrs = {...inherited};
      if (node is dom.Element) {
        switch (node.localName) {
          case 'b':
          case 'strong':
            attrs['font-weight'] = 'bold';
          case 'i':
          case 'em':
            attrs['font-style'] = 'italic';
          case 'u':
            attrs['text-decoration'] = 'underline';
          case 's':
          case 'strike':
            attrs['text-decoration'] = 'line-through';
          case 'a':
            if (Uri.tryParse(node.attributes['href'] ?? '')?.scheme ==
                'https') {
              attrs['href'] = node.attributes['href']!;
            }
        }
        for (final entry in (node.attributes['style'] ?? '').split(';')) {
          final colon = entry.indexOf(':');
          if (colon > 0) {
            attrs[entry.substring(0, colon).trim()] = entry
                .substring(colon + 1)
                .trim();
          }
        }
        if (node.localName == 'br') {
          buffer.write('\n');
          attributes.add({...attrs});
          return;
        }
        for (final child in node.nodes) {
          visit(child, attrs);
        }
        if (node.localName == 'li') {
          buffer.write('\n');
          attributes.add({...attrs});
        }
      } else if (node is dom.Text) {
        buffer.write(node.data);
        for (var i = 0; i < node.data.length; i++) {
          attributes.add({...attrs});
        }
      }
    }

    for (final n in fragment.nodes) {
      visit(n, {});
    }
    super.value = TextEditingValue(text: buffer.toString());
  }
  final List<Map<String, String>> attributes = [];
  Map<String, String> typing = {};
  @override
  set value(TextEditingValue next) {
    final old = super.value;
    if (old.text != next.text) {
      var prefix = 0;
      while (prefix < old.text.length &&
          prefix < next.text.length &&
          old.text.codeUnitAt(prefix) == next.text.codeUnitAt(prefix)) {
        prefix++;
      }
      var suffix = 0;
      while (suffix < old.text.length - prefix &&
          suffix < next.text.length - prefix &&
          old.text.codeUnitAt(old.text.length - 1 - suffix) ==
              next.text.codeUnitAt(next.text.length - 1 - suffix)) {
        suffix++;
      }
      final inserted = next.text.length - prefix - suffix;
      final inherited = typing.isNotEmpty
          ? typing
          : prefix > 0 && prefix <= attributes.length
          ? attributes[prefix - 1]
          : <String, String>{};
      attributes.replaceRange(
        prefix,
        old.text.length - suffix,
        List.generate(inserted, (_) => {...inherited}),
      );
    }
    super.value = next;
  }

  void format(String key, String? value) {
    final start = selection.isValid ? selection.start : 0,
        end = selection.isValid ? selection.end : 0;
    if (start == end) {
      if (value == null) {
        typing.remove(key);
      } else {
        typing[key] = value;
      }
      return;
    }
    for (var i = start; i < end && i < attributes.length; i++) {
      if (value == null) {
        attributes[i].remove(key);
      } else {
        attributes[i][key] = value;
      }
    }
    notifyListeners();
  }

  void clearFormatting() {
    if (!selection.isValid) return;
    for (var i = selection.start; i < selection.end; i++) {
      attributes[i] = {};
    }
    typing = {};
    notifyListeners();
  }

  String toHtml({int from = 0, int? to}) {
    const escape = HtmlEscape();
    final buffer = StringBuffer();
    var start = from;
    final limit = to ?? text.length;
    while (start < limit) {
      var end = start + 1;
      while (end < limit && _equal(attributes[start], attributes[end])) {
        end++;
      }
      final a = attributes[start], href = a['href'];
      final style = a.entries
          .where((e) => e.key != 'href' && _allowed.contains(e.key))
          .map((e) => '${e.key}:${e.value}')
          .join(';');
      var content = escape
          .convert(text.substring(start, end))
          .replaceAll('\n', '<br>');
      if (style.isNotEmpty) {
        content = '<span style="${escape.convert(style)}">$content</span>';
      }
      if (href != null && Uri.tryParse(href)?.scheme == 'https') {
        content = '<a href="${escape.convert(href)}">$content</a>';
      }
      buffer.write(content);
      start = end;
    }
    return buffer.toString();
  }

  static const _allowed = {
    'font-weight',
    'font-style',
    'text-decoration',
    'font-family',
    'font-size',
    'color',
    'background-color',
  };
  bool _equal(Map<String, String> a, Map<String, String> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);
  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final spans = <TextSpan>[];
    var start = 0;
    while (start < text.length) {
      var end = start + 1;
      while (end < text.length && _equal(attributes[start], attributes[end])) {
        end++;
      }
      final a = attributes[start];
      Color? colour(String? v) =>
          v != null && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(v)
          ? Color(0xff000000 | int.parse(v.substring(1), radix: 16))
          : null;
      spans.add(
        TextSpan(
          text: text.substring(start, end),
          style: TextStyle(
            fontWeight: a['font-weight'] == 'bold' ? FontWeight.bold : null,
            fontStyle: a['font-style'] == 'italic' ? FontStyle.italic : null,
            decoration: TextDecoration.combine([
              if ((a['text-decoration'] ?? '').contains('underline') ||
                  a.containsKey('href'))
                TextDecoration.underline,
              if ((a['text-decoration'] ?? '').contains('line-through'))
                TextDecoration.lineThrough,
            ]),
            fontFamily: a['font-family'],
            fontSize: double.tryParse(
              (a['font-size'] ?? '').replaceAll('px', ''),
            ),
            color: colour(a['color']),
            backgroundColor: colour(a['background-color']),
          ),
        ),
      );
      start = end;
    }
    return TextSpan(style: style, children: spans);
  }
}

class RichDocumentBlock extends StatefulWidget {
  const RichDocumentBlock({
    super.key,
    required this.source,
    required this.onChanged,
    required this.style,
    this.onPageBreak,
  });
  final String source;
  final ValueChanged<String> onChanged;
  final TextStyle style;
  final void Function(String, String)? onPageBreak;
  @override
  State<RichDocumentBlock> createState() => _RichDocumentBlockState();
}

class _RichDocumentBlockState extends State<RichDocumentBlock> {
  late DocumentTextController controller;
  final focus = FocusNode();
  String last = '';
  final undo = <String>[], redo = <String>[];
  bool applying = false;
  String block = 'p';
  TextAlign alignment = TextAlign.left;
  int indent = 0;
  bool active = false;
  @override
  void initState() {
    super.initState();
    load(widget.source);
    focus.addListener(() => setState(() {}));
  }

  void load(String source) {
    final element = html.parseFragment(source).children.firstOrNull;
    block = element?.localName ?? 'p';
    controller = DocumentTextController(source);
    last = source;
    final css = element?.attributes['style'] ?? '';
    alignment =
        TextAlign.values
            .where((v) => css.contains('text-align:${v.name}'))
            .firstOrNull ??
        TextAlign.left;
    indent =
        ((double.tryParse(
                      RegExp(r'margin-left:(\d+)px')
                              .firstMatch(css)
                              ?.group(1) ??
                          '0',
                    ) ??
                    0) /
                20)
            .round();
    controller.addListener(edited);
  }

  @override
  void didUpdateWidget(covariant RichDocumentBlock old) {
    super.didUpdateWidget(old);
    if (widget.source != last) {
      controller.removeListener(edited);
      controller.dispose();
      load(widget.source);
    }
  }

  void edited() {
    if (applying) return;
    final next = serialize();
    if (next == last) return;
    undo.add(last);
    if (undo.length > 100) undo.removeAt(0);
    redo.clear();
    last = next;
    widget.onChanged(next);
  }

  String serialize() {
    var content = controller.toHtml();
    if ((block == 'ul' || block == 'ol') && content.endsWith('<br>')) {
      content = content.substring(0, content.length - 4);
    }
    final styles = 'text-align:${alignment.name};margin-left:${indent * 20}px';
    return block == 'ul' || block == 'ol'
        ? '<$block style="$styles"><li>${content.replaceAll('<br>', '</li><li>')}</li></$block>'
        : '<$block style="$styles">$content</$block>';
  }

  void history(bool back) {
    final from = back ? undo : redo, to = back ? redo : undo;
    if (from.isEmpty) return;
    to.add(last);
    final source = from.removeLast();
    applying = true;
    controller.removeListener(edited);
    controller.dispose();
    load(source);
    applying = false;
    widget.onChanged(source);
    setState(() {});
  }

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> input(String key, String label, {String initial = ''}) async {
    final text = TextEditingController(text: initial);
    final selection = controller.selection;
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        content: TextField(controller: text, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, text.text),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    // Keep the controller alive until the closing dialog finishes its animation.
    if (!mounted || value == null) return;
    if (key == 'href' && !(Uri.tryParse(value)?.scheme == 'https')) return;
    if ((key == 'color' || key == 'background-color') &&
        !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
      return;
    }
    controller.selection = selection;
    controller.format(key, value);
    focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Focus(
    onFocusChange: (v) {
      if (mounted) setState(() => active = v);
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (active)
          DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border.all(color: Theme.of(context).colorScheme.outline),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Wrap(
                spacing: 2,
                runSpacing: 2,
                children: [
                  IconButton(
                    tooltip: 'Undo',
                    onPressed: () => history(true),
                    icon: const Icon(Icons.undo, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Redo',
                    onPressed: () => history(false),
                    icon: const Icon(Icons.redo, size: 18),
                  ),
                  for (final (title, key, value, icon) in [
                    ('Bold', 'font-weight', 'bold', Icons.format_bold),
                    ('Italic', 'font-style', 'italic', Icons.format_italic),
                    (
                      'Underline',
                      'text-decoration',
                      'underline',
                      Icons.format_underline,
                    ),
                    (
                      'Strikethrough',
                      'text-decoration',
                      'line-through',
                      Icons.strikethrough_s,
                    ),
                  ])
                    IconButton(
                      tooltip: title,
                      onPressed: () {
                        final i = controller.selection.isValid
                            ? controller.selection.start
                            : 0;
                        final active =
                            i < controller.attributes.length &&
                            (key == 'text-decoration'
                                ? (controller.attributes[i][key] ?? '')
                                      .split(' ')
                                      .contains(value)
                                : controller.attributes[i][key] == value);
                        if (key == 'text-decoration') {
                          final current = i < controller.attributes.length
                              ? (controller.attributes[i][key] ?? '')
                                    .split(' ')
                                    .where((v) => v.isNotEmpty)
                                    .toSet()
                              : <String>{};
                          if (active) {
                            current.remove(value);
                          } else {
                            current.add(value);
                          }
                          controller.format(
                            key,
                            current.isEmpty ? null : current.join(' '),
                          );
                        } else {
                          controller.format(key, active ? null : value);
                        }
                        focus.requestFocus();
                      },
                      icon: Icon(icon, size: 18),
                    ),
                  PopupMenuButton<String>(
                    tooltip: 'Font family',
                    icon: const Icon(Icons.font_download_outlined, size: 18),
                    onSelected: (v) => controller.format('font-family', v),
                    itemBuilder: (_) => documentFonts
                        .map((v) => PopupMenuItem(value: v, child: Text(v)))
                        .toList(),
                  ),
                  PopupMenuButton<int>(
                    tooltip: 'Font size',
                    icon: const Icon(Icons.format_size, size: 18),
                    onSelected: (v) => controller.format('font-size', '${v}px'),
                    itemBuilder: (_) => [
                      for (final i in [
                        8,
                        9,
                        10,
                        11,
                        12,
                        14,
                        16,
                        18,
                        20,
                        24,
                        28,
                        32,
                        36,
                        48,
                        60,
                        72,
                      ])
                        PopupMenuItem(value: i, child: Text('$i')),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Text colour',
                    onPressed: () => input(
                      'color',
                      'Text colour (#RRGGBB)',
                      initial: '#263d33',
                    ),
                    icon: const Icon(Icons.format_color_text, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Highlight',
                    onPressed: () => input(
                      'background-color',
                      'Highlight (#RRGGBB)',
                      initial: '#fff2a6',
                    ),
                    icon: const Icon(Icons.highlight, size: 18),
                  ),
                  for (final (align, icon) in [
                    (TextAlign.left, Icons.format_align_left),
                    (TextAlign.center, Icons.format_align_center),
                    (TextAlign.right, Icons.format_align_right),
                    (TextAlign.justify, Icons.format_align_justify),
                  ])
                    IconButton(
                      tooltip: 'Align ${align.name}',
                      onPressed: () {
                        setState(() => alignment = align);
                        edited();
                        focus.requestFocus();
                      },
                      icon: Icon(icon, size: 18),
                    ),
                  PopupMenuButton<String>(
                    tooltip: 'Paragraph style',
                    icon: const Icon(Icons.text_fields, size: 18),
                    onSelected: (v) {
                      setState(() => block = v);
                      edited();
                      focus.requestFocus();
                    },
                    itemBuilder: (_) => [
                      for (final (key, label) in [
                        ('p', 'Normal text'),
                        ('h1', 'Title'),
                        ('h2', 'Heading 1'),
                        ('h3', 'Heading 2'),
                        ('blockquote', 'Quote'),
                        ('ul', 'Bulleted list'),
                        ('ol', 'Numbered list'),
                      ])
                        PopupMenuItem(value: key, child: Text(label)),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Decrease indent',
                    onPressed: () {
                      if (indent > 0) setState(() => indent--);
                      edited();
                    },
                    icon: const Icon(Icons.format_indent_decrease, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Increase indent',
                    onPressed: () {
                      setState(() => indent = (indent + 1).clamp(0, 8));
                      edited();
                    },
                    icon: const Icon(Icons.format_indent_increase, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Insert link',
                    onPressed: () =>
                        input('href', 'HTTPS link', initial: 'https://'),
                    icon: const Icon(Icons.link, size: 18),
                  ),
                  if (widget.onPageBreak != null)
                    IconButton(
                      tooltip: 'Page break at cursor',
                      onPressed: () {
                        final at = controller.selection.isValid
                            ? controller.selection.end
                            : controller.text.length;
                        widget.onPageBreak!(
                          controller.toHtml(to: at),
                          controller.toHtml(from: at),
                        );
                      },
                      icon: const Icon(
                        Icons.insert_page_break_outlined,
                        size: 18,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Clear formatting',
                    onPressed: controller.clearFormatting,
                    icon: const Icon(Icons.format_clear, size: 18),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.only(left: indent * 20.0),
          child: TextField(
            controller: controller,
            focusNode: focus,
            maxLines: null,
            textAlign: alignment,
            style: widget.style.copyWith(
              fontWeight: block.startsWith('h') ? FontWeight.bold : null,
              fontSize: block == 'h1'
                  ? 28
                  : block == 'h2'
                  ? 22
                  : block == 'h3'
                  ? 18
                  : widget.style.fontSize,
            ),
            decoration: const InputDecoration(
              isDense: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: 6),
              hintText: 'Write here…',
            ),
          ),
        ),
      ],
    ),
  );
}
