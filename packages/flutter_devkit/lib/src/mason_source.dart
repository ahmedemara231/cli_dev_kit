import 'dart:convert';

import 'package:mason/mason.dart' show RenderTemplate;

/// Constrained Mason sections for Dart source. No brick loading, hooks,
/// partials, lambdas or access to files. Mason only sees boolean selectors
/// and indices, so it cannot HTML-escape, normalize or reinterpret Dart text.
final class MasonSource {
  MasonSource._(this._layout, this._chunks, this._selectors);

  final String _layout;
  final List<({String? input, String text})> _chunks;
  final Set<String> _selectors;

  static final _tag = RegExp(r'\{\{\s*(?:([#^/])\s*)?([a-z][a-z0-9_]*)\s*\}\}');
  static const _invalid = FormatException(
    'Invalid Mason template section or input.',
  );

  /// Validate all references, even in branches omitted from the output.
  factory MasonSource.parse(
    String source, {
    required Set<String> allowed,
    required Map<String, String?> inputs,
  }) {
    final layout = StringBuffer();
    final chunks = <({String? input, String text})>[];
    final selectors = <String>{};
    final stack = <String>[];
    void chunk(String text, {String? input}) {
      if (input == null && text.isEmpty) return;
      layout.write('${chunks.length},');
      chunks.add((input: input, text: text));
    }

    var cursor = 0;
    var tags = 0;
    while (cursor < source.length) {
      final start = source.indexOf('{{', cursor);
      if (start < 0) break;
      final match = _tag.matchAsPrefix(source, start);
      if (match == null || ++tags > 8192) throw _invalid;
      chunk(source.substring(cursor, start));
      cursor = match.end;
      final kind = match[1] ?? '';
      final key = match[2]!;
      if (kind.isEmpty) {
        if (!allowed.contains(key)) throw _invalid;
        chunk('', input: key);
        continue;
      }
      if (kind == '/') {
        if (stack.isEmpty || stack.removeLast() != key) throw _invalid;
      } else {
        if (!inputs.containsKey(key) || stack.length >= 32) throw _invalid;
        if (inputs[key] case final fallback?) _boolean(fallback);
        stack.add(key);
        selectors.add(key);
      }
      layout.write('{{$kind$key}}');
    }
    if (stack.isNotEmpty) throw _invalid;
    chunk(source.substring(cursor));
    return MasonSource._(layout.toString(), chunks, selectors);
  }

  static bool _boolean(String? value) => switch (value) {
    'true' => true,
    'false' => false,
    _ => throw const FormatException(
      'Mason section inputs require true or false.',
    ),
  };

  String render(Map<String, String> values) {
    final selected = _layout.render({
      for (final key in _selectors) key: _boolean(values[key]),
    });
    final result = StringBuffer();
    var remaining = 16 * 1024 * 1024;
    for (final index in selected.split(',')) {
      if (index.isEmpty) continue;
      final chunk = _chunks[int.parse(index)];
      final value = chunk.input == null ? chunk.text : values[chunk.input];
      if (value == null) throw _invalid;
      remaining -= value.length > remaining
          ? value.length
          : utf8.encode(value).length;
      if (remaining < 0) {
        throw const FormatException('Mason output exceeds 16 MiB.');
      }
      result.write(value);
    }
    return result.toString();
  }
}
