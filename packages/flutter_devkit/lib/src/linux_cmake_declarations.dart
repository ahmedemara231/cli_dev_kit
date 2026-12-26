import 'dart:convert';

import 'project.dart';
import 'snapshot_reader.dart';

const linuxCmakeDocument = 'linux/CMakeLists.txt';
const _maxCmakeBytes = 256 * 1024;
const _unavailable = FormatException('Unavailable Linux CMake document.');

/// Observes a bounded set of literal CMake declarations without evaluating them.
Map<String, Object?> observeLinuxCmakeDeclarations(
  Project project, {
  required String pathStatus,
  required String gtkModule,
}) {
  if (pathStatus != 'present') {
    return {'path': linuxCmakeDocument, 'status': pathStatus};
  }
  try {
    final snapshot = readSnapshotRecord(
      project,
      linuxCmakeDocument,
      (bytes) {
        try {
          return _parseDeclarations(utf8.decode(bytes), gtkModule);
        } on FormatException {
          return {'status': 'unavailable'};
        }
      },
      _unavailable,
      maxBytes: _maxCmakeBytes,
    );
    return {
      'path': linuxCmakeDocument,
      'sha256': snapshot.sha256,
      ...snapshot.record,
    };
  } on FormatException {
    return {'path': linuxCmakeDocument, 'status': 'unavailable'};
  }
}

const _selectedCommands = {
  'cmake_minimum_required',
  'target_compile_features',
  'set',
  'pkg_check_modules',
};
const _version = r'[0-9]{1,9}(?:\.[0-9]{1,9}){0,3}';
final _cmakeRange = RegExp('^($_version)(?:\\.\\.\\.($_version))?(?![\\s\\S])');
final _cxxNumber = RegExp(r'^[0-9]{2}(?![\s\S])');
final _pkgModule = RegExp(
  r'^([A-Za-z0-9_+.-]{1,128})(?:(?:<=|>=|=|<|>)[A-Za-z0-9_+.-]{1,64})?(?![\s\S])',
);
const _cxxScopes = {'INTERFACE', 'PUBLIC', 'PRIVATE'};
const _pkgOptions = {
  'REQUIRED',
  'QUIET',
  'NO_CMAKE_PATH',
  'NO_CMAKE_ENVIRONMENT_PATH',
  'IMPORTED_TARGET',
  'GLOBAL',
};

Map<String, Object?> _parseDeclarations(String text, String gtkModule) {
  final declarations = <String, Map<String, Object?>>{};
  for (final (:name, :line, :arguments) in _CmakeReader(text).commands()) {
    final nameOfCheck = switch (name) {
      'cmake_minimum_required' => 'cmake',
      'target_compile_features' || 'set' => 'cxx',
      _ => 'gtk',
    };
    final observed = switch (name) {
      'cmake_minimum_required' => _minimum(arguments),
      'target_compile_features' => _compileFeatures(arguments),
      'set' => _cxxStandard(arguments),
      _ => _gtkRequirement(arguments, gtkModule),
    };
    if (observed != null) {
      declarations[nameOfCheck] = declarations.containsKey(nameOfCheck)
          ? {'status': 'ambiguous'}
          : {...observed, 'line': line};
    }
  }
  return {
    'status': 'observed',
    for (final kind in ['cmake', 'cxx', 'gtk'])
      kind: declarations[kind] ?? {'status': 'not_declared'},
  };
}

const _unresolved = <String, Object?>{'status': 'unresolved'};

Map<String, Object?> _minimum(List<String?> arguments) {
  final value = switch (arguments) {
    ['VERSION', final String value] ||
    ['VERSION', final String value, 'FATAL_ERROR'] => value,
    _ => null,
  };
  final version = value == null ? null : _cmakeRange.firstMatch(value);
  if (version == null) return _unresolved;
  final minimum = version[1]!;
  final maximum = version[2];
  if (maximum != null && compareCmakeVersions(minimum, maximum) > 0) {
    return _unresolved;
  }
  return {'status': 'declared', 'minimum': minimum};
}

/// Compares validated numeric CMake versions with up to four components.
int compareCmakeVersions(String left, String right) {
  final leftParts = left.split('.').map(int.parse).toList();
  final rightParts = right.split('.').map(int.parse).toList();
  for (var i = 0; i < 4; i++) {
    final a = i < leftParts.length ? leftParts[i] : 0;
    final b = i < rightParts.length ? rightParts[i] : 0;
    if (a != b) return a.compareTo(b);
  }
  return 0;
}

Map<String, Object?>? _compileFeatures(List<String?> arguments) {
  const prefix = 'cxx_std_';
  final features = arguments.skip(1);
  final standards = features.whereType<String>().where(
    (feature) => feature.startsWith(prefix),
  );
  final dynamic = features.any(
    (feature) => feature == null || feature.contains(r'$'),
  );
  if (dynamic) return _unresolved;
  if (standards.isEmpty) return null;
  if (!features.any(_cxxScopes.contains)) return _unresolved;
  if (standards.length != 1) return {'status': 'ambiguous'};
  return _literalStandard(standards.single.substring(prefix.length));
}

Map<String, Object?>? _cxxStandard(List<String?> arguments) {
  if (arguments.firstOrNull != 'CMAKE_CXX_STANDARD') return null;
  final value = arguments.length >= 2 ? arguments[1] : null;
  // Cache values and parent scope assignments need additional interpretation.
  return arguments.length == 2 ? _literalStandard(value) : _unresolved;
}

Map<String, Object?> _literalStandard(String? value) =>
    value != null && _cxxNumber.hasMatch(value)
    ? {'status': 'declared', 'standard': int.parse(value)}
    : _unresolved;

Map<String, Object?>? _gtkRequirement(
  List<String?> arguments,
  String gtkModule,
) {
  if (arguments.firstOrNull != 'GTK') return null;
  final modules = arguments.skip(1).where((arg) => !_pkgOptions.contains(arg));
  if (modules.isEmpty) return _unresolved;
  var reviewed = false;
  for (final module in modules) {
    final match = module == null ? null : _pkgModule.firstMatch(module);
    if (match == null) return _unresolved;
    reviewed |= match[1] == gtkModule;
  }
  return {'status': 'declared', 'uses_reviewed_module': reviewed};
}

/// Scans command and argument boundaries without interpreting scopes, variable
/// references, generator expressions, or commands stored in arguments.
final class _CmakeReader {
  _CmakeReader(this.text);

  final String text;
  var _offset = 0;
  var _line = 1;

  Iterable<({String name, int line, List<String?> arguments})>
  commands() sync* {
    while (_offset < text.length) {
      _skipTrivia();
      if (_offset == text.length) break;
      if (_at('"')) {
        _quoted();
        continue;
      }
      if (_bracket()) continue;
      final line = _line;
      final start = _offset;
      while (_offset < text.length && _isName(text.codeUnitAt(_offset))) {
        _advance();
      }
      if (_offset == start) {
        _advance();
        continue;
      }
      final name = text.substring(start, _offset).toLowerCase();
      _skipTrivia();
      if (!_at('(')) continue;
      final selected = _selectedCommands.contains(name);
      final arguments = _readArguments(selected);
      if (selected) yield (name: name, line: line, arguments: arguments);
    }
  }

  List<String?> _readArguments(bool selected) {
    _advance();
    var depth = 1;
    final arguments = <String?>[];
    while (_offset < text.length) {
      _skipTrivia();
      if (_offset == text.length) break;
      if (_at(')')) {
        _advance();
        if (--depth == 0) return arguments;
      } else if (_at('(')) {
        _advance();
        if (selected && depth == 1) arguments.add(null);
        depth++;
      } else {
        final argument = _at('"')
            ? _quoted()
            : _bracket()
            ? null
            : _bareArgument();
        if (selected && depth == 1) arguments.add(argument);
      }
    }
    throw _unavailable;
  }

  String? _bareArgument() {
    final start = _offset;
    var literal = true;
    while (_offset < text.length &&
        !_isSpace(text.codeUnitAt(_offset)) &&
        !_at('(') &&
        !_at(')') &&
        !_at('#')) {
      if (_at('"')) {
        _quoted();
        literal = false;
      } else {
        if (_at('\\')) {
          literal = false;
          _advance();
          if (_offset == text.length) throw _unavailable;
        }
        _advance();
      }
    }
    return literal ? text.substring(start, _offset) : null;
  }

  String? _quoted() {
    _advance();
    final start = _offset;
    var literal = true;
    while (_offset < text.length) {
      if (_at('"')) {
        final value = literal ? text.substring(start, _offset) : null;
        _advance();
        return value;
      }
      if (_at('\\')) {
        literal = false;
        _advance();
        if (_offset == text.length) break;
      }
      _advance();
    }
    throw _unavailable;
  }

  bool _bracket() {
    if (!_at('[')) return false;
    var marker = _offset + 1;
    while (text.startsWith('=', marker)) {
      marker++;
    }
    if (!text.startsWith('[', marker)) return false;
    final closing = ']${text.substring(_offset + 1, marker)}]';
    final end = text.indexOf(closing, marker + 1);
    if (end == -1) throw _unavailable;
    _advanceTo(end + closing.length);
    return true;
  }

  void _skipTrivia() {
    while (_offset < text.length) {
      if (_isSpace(text.codeUnitAt(_offset))) {
        _advance();
      } else if (_at('#')) {
        _advance();
        if (!_bracket()) {
          while (_offset < text.length && !_at('\n') && !_at('\r')) {
            _advance();
          }
        }
      } else {
        break;
      }
    }
  }

  bool _at(String character) => text.startsWith(character, _offset);

  void _advanceTo(int end) {
    while (_offset < end) {
      _advance();
    }
  }

  void _advance() {
    if (_at('\n') || (_at('\r') && !text.startsWith('\n', _offset + 1))) {
      _line++;
    }
    _offset++;
  }
}

bool _isName(int char) =>
    (char >= 65 && char <= 90) ||
    (char >= 97 && char <= 122) ||
    (char >= 48 && char <= 57) ||
    char == 95;

bool _isSpace(int char) => char == 9 || char == 10 || char == 13 || char == 32;
