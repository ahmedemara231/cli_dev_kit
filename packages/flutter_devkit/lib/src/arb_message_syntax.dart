/// Argument roles relevant to checking Flutter ARB messages.
enum ArbArgumentRole { value, plural, select, dateTime }

/// A structural diagnostic without any source message text.
final class ArbSyntaxIssue implements Exception {
  const ArbSyntaxIssue(this.reason, this.offset, {this.pending = false});

  final String reason;
  final int offset;
  final bool pending;
}

/// Reads a bounded subset of Flutter's strict ARB message grammar.
Map<String, Set<ArbArgumentRole>> readArbArguments(
  String message, {
  required bool useEscaping,
}) {
  final parser = _Parser(message, useEscaping);
  parser.message(depth: 0);
  return parser.arguments;
}

final class _Parser {
  _Parser(this.text, this.useEscaping);

  static const _maxDepth = 32;
  static const _pluralKeys = {'zero', 'one', 'two', 'few', 'many', 'other'};
  static const _exactPlurals = {'0': 'zero', '1': 'one', '2': 'two'};
  static final _word = RegExp(r'[A-Za-z_][A-Za-z_0-9]*');
  static final _digits = RegExp(r'[0-9]+');
  static final _whitespace = RegExp(r'\s+');

  final String text;
  final bool useEscaping;
  final arguments = <String, Set<ArbArgumentRole>>{};
  int _offset = 0;

  void message({required int depth}) {
    if (depth > _maxDepth) _fail('nesting_limit', pending: true);
    while (_offset < text.length) {
      switch (text[_offset]) {
        case '{':
          _offset++;
          _argument(depth);
        case '}':
          if (depth == 0) _fail('unexpected_closing_brace');
          return;
        case "'" when useEscaping:
          final close = text.indexOf("'", _offset + 1);
          if (close == -1) _fail('unmatched_quote');
          _offset = close + 1;
        default:
          _offset++;
      }
    }
    if (depth != 0) _fail('missing_closing_brace');
  }

  void _argument(int depth) {
    final name = _take(_word) ?? _fail('expected_argument_name');
    if (_consume('}')) {
      _record(name, ArbArgumentRole.value);
      return;
    }
    _require(',', 'expected_argument_separator');
    final type = _take(_word) ?? _fail('expected_argument_type');
    switch (type) {
      case 'plural' || 'select':
        final plural = type == 'plural';
        _record(name, plural ? ArbArgumentRole.plural : ArbArgumentRole.select);
        _require(',', 'expected_choice_separator');
        _choices(depth, plural: plural);
      case 'date' || 'time':
        _record(name, ArbArgumentRole.dateTime);
        _require(',', 'expected_format_separator');
        _require(':', 'expected_format_skeleton');
        _require(':', 'expected_format_skeleton');
        _take(_word) ?? _fail('expected_format_skeleton');
        _require('}', 'missing_closing_brace');
      case 'selectordinal':
        _fail('selectordinal_unavailable', pending: true);
      default:
        _fail('unsupported_argument_type', pending: true);
    }
  }

  void _choices(int depth, {required bool plural}) {
    final keys = <String>{};
    while (!_consume('}')) {
      if (_offset == text.length) _fail('missing_closing_brace');
      final key = _choiceName(plural: plural);
      if (!keys.add(key)) _fail('duplicate_choice');
      _require('{', 'expected_choice_message');
      message(depth: depth + 1);
      _require('}', 'missing_closing_brace');
    }
    if (!keys.contains('other')) _fail('missing_other_choice');
  }

  String _choiceName({required bool plural}) {
    if (plural && _consume('=')) {
      final number = _take(_digits);
      return _exactPlurals[number] ?? _fail('unsupported_exact_plural_choice');
    }
    final name = _take(_word) ?? (plural ? null : _take(_digits));
    if (name == null) _fail('expected_choice_name');
    if (plural && !_pluralKeys.contains(name)) _fail('invalid_plural_choice');
    return name;
  }

  void _record(String name, ArbArgumentRole role) {
    (arguments[name] ??= {}).add(role);
  }

  String? _take(RegExp pattern) {
    _skipSpaces();
    final match = pattern.matchAsPrefix(text, _offset);
    if (match == null) return null;
    _offset = match.end;
    return match[0];
  }

  void _skipSpaces() {
    _offset = _whitespace.matchAsPrefix(text, _offset)?.end ?? _offset;
  }

  bool _consume(String token) {
    _skipSpaces();
    if (!text.startsWith(token, _offset)) return false;
    _offset += token.length;
    return true;
  }

  void _require(String token, String reason) {
    if (!_consume(token)) _fail(reason);
  }

  Never _fail(String reason, {bool pending = false}) =>
      throw ArbSyntaxIssue(reason, _offset, pending: pending);
}
