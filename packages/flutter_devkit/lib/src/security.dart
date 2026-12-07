import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'project.dart';

/// A bounded static check. Results contain rule names and locations only.
final class ProjectChecks {
  ProjectChecks(this.project);

  final Project project;

  static const _defaultRoots = [
    'lib',
    'test',
    'integration_test',
    'devkit.yaml',
    'pubspec.yaml',
    '.env',
    '.devkit/features',
    '.devkit/contracts',
  ];
  static const _excluded = {
    '.git',
    '.dart_tool',
    '.gradle',
    'node_modules',
    'build',
    'coverage',
  };
  static const _textExtensions = {
    '.dart',
    '.json',
    '.yaml',
    '.yml',
    '.toml',
    '.ini',
    '.env',
    '.properties',
    '.md',
    '.txt',
    '.pem',
    '.key',
    '.xml',
    '.sh',
    '.ps1',
  };
  static const _maxFileBytes = 1024 * 1024;
  static const _maxFiles = 10000;

  Map<String, Object?> secrets({List<String> roots = const []}) {
    for (final relative in roots) {
      final path = project.resolve(relative);
      final type = FileSystemEntity.typeSync(path, followLinks: false);
      if (type != FileSystemEntityType.directory &&
          (type != FileSystemEntityType.file || !_isText(File(path)))) {
        throw FormatException(
          'Expected a supported project file or directory: $relative',
        );
      }
    }
    final inventory = _inventory(roots.isEmpty ? _defaultRoots : roots);
    final findings = <Map<String, Object?>>[];
    var checked = 0;
    for (final file in inventory.files.where(_isText)) {
      final text = _read(file, inventory);
      if (text == null) continue;
      checked++;
      findings.addAll(secretFindings(text, _relative(file.path)));
    }
    return {
      'files_checked': checked,
      'findings': findings,
      'skipped': inventory.skipped,
    };
  }

  Map<String, Object?> dartSyntax() => _scanDart((parsed, path) sync* {
    for (final diagnostic in parsed.errors) {
      final location = parsed.lineInfo.getLocation(diagnostic.offset);
      yield {
        'id': diagnostic.diagnosticCode.lowerCaseName,
        'path': path,
        'line': location.lineNumber,
        'column': location.columnNumber,
      };
    }
  });

  /// Finds exact Dart import and export URI literals, including alternatives.
  Map<String, Object?> dartPackageImports(Set<String> uris) =>
      _scanDart((parsed, path) sync* {
        for (final directive
            in parsed.unit.directives.whereType<NamespaceDirective>()) {
          for (final (literal, conditional) in [
            (directive.uri, false),
            for (final configuration in directive.configurations)
              (configuration.uri, true),
          ]) {
            final uri = literal.stringValue;
            if (!uris.contains(uri)) continue;
            final location = parsed.lineInfo.getLocation(literal.offset);
            yield {
              'path': path,
              'line': location.lineNumber,
              'column': location.columnNumber,
              'uri': uri,
              'directive': directive is ImportDirective ? 'import' : 'export',
              'conditional': conditional,
            };
          }
        }
      }, requireParsed: true);

  Map<String, Object?> _scanDart(
    Iterable<Map<String, Object?>> Function(ParseStringResult, String)
    inspect, {
    bool requireParsed = false,
  }) {
    final inventory = _inventory(['lib', 'test', 'integration_test']);
    final findings = <Map<String, Object?>>[];
    var checked = 0;
    for (final file in inventory.files.where(
      (file) => file.path.endsWith('.dart'),
    )) {
      final source = _read(file, inventory);
      if (source == null) continue;
      final path = _relative(file.path);
      final parsed = parseString(
        content: source,
        path: file.path,
        throwIfDiagnostics: false,
      );
      if (requireParsed && parsed.errors.isNotEmpty) {
        inventory.skipped.add({
          'path': path,
          'reason': 'dart_parse_diagnostics',
        });
        continue;
      }
      checked++;
      findings.addAll(inspect(parsed, path));
    }
    return {
      'files_checked': checked,
      'findings': findings,
      'skipped': inventory.skipped,
    };
  }

  _Inventory _inventory(List<String> roots) {
    final inventory = _Inventory();
    final paths = <String>{};
    final directories = <String>{};

    void visit(String path) {
      if (inventory.files.length >= _maxFiles) {
        inventory.skipped.add({
          'path': _relative(path),
          'reason': 'file_limit',
        });
        return;
      }
      switch (FileSystemEntity.typeSync(path, followLinks: false)) {
        case FileSystemEntityType.link:
          inventory.skipped.add({'path': _relative(path), 'reason': 'symlink'});
        case FileSystemEntityType.file:
          if (paths.add(path)) inventory.files.add(File(path));
        case FileSystemEntityType.directory:
          if (!directories.add(path)) return;
          final entries = Directory(path).listSync(followLinks: false)
            ..sort((a, b) => a.path.compareTo(b.path));
          for (final entry in entries) {
            if (_excluded.contains(p.basename(entry.path))) continue;
            visit(entry.path);
            if (inventory.files.length >= _maxFiles) {
              inventory.skipped.add({
                'path': _relative(path),
                'reason': 'file_limit',
              });
              break;
            }
          }
        case FileSystemEntityType.notFound:
          break;
        default:
          inventory.skipped.add({
            'path': _relative(path),
            'reason': 'not_regular',
          });
      }
    }

    for (final root in roots) {
      visit(project.resolve(root));
    }
    return inventory;
  }

  String _relative(String path) =>
      p.split(p.relative(path, from: project.path)).join('/');

  String? _read(File file, _Inventory inventory) {
    final path = project.resolve(_relative(file.path));
    try {
      final input = File(path).openSync();
      try {
        final bytes = input.readSync(_maxFileBytes + 1);
        if (bytes.length > _maxFileBytes) {
          inventory.skipped.add({
            'path': _relative(path),
            'reason': 'size_limit',
          });
          return null;
        }
        return utf8.decode(bytes);
      } finally {
        input.closeSync();
      }
    } on FormatException {
      inventory.skipped.add({
        'path': _relative(path),
        'reason': 'invalid_utf8',
      });
      return null;
    } on FileSystemException {
      inventory.skipped.add({'path': _relative(path), 'reason': 'unreadable'});
      return null;
    }
  }

  static bool _isText(File file) {
    final name = p.basename(file.path).toLowerCase();
    return name == '.env' ||
        name.startsWith('.env.') ||
        _textExtensions.contains(p.extension(name));
  }
}

final class _Inventory {
  final files = <File>[];
  final skipped = <Map<String, Object?>>[];
}

final _patterns = {
  'private_key_header': RegExp(r'-----BEGIN (?:[A-Z0-9]+ )*PRIVATE KEY-----'),
  'github_token_shape': RegExp(
    r'\b(?:gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{50,})\b',
  ),
  'aws_access_key_id_shape': RegExp(r'\b(?:AKIA|ASIA)[A-Z0-9]{16}\b'),
  'jwt_shape': RegExp(
    r'\beyJ[A-Za-z0-9_-]{7,}\.eyJ[A-Za-z0-9_-]{7,}\.[A-Za-z0-9_-]{20,}\b',
  ),
};

final credentialBearingLink = RegExp(
  r'''(?:[a-z][a-z0-9+.-]*:)?//[^\s/?#<>()\[\]{}"'@]+@[^\s<>()\[\]{}"']+''',
  caseSensitive: false,
);

const _redacted = '<redacted>';
const _credentialFields = {
  'accesskey',
  'accesstoken',
  'apikey',
  'apitoken',
  'authorization',
  'authtoken',
  'awsaccesskeyid',
  'awssecretaccesskey',
  'awssessiontoken',
  'bearertoken',
  'clientsecret',
  'clienttoken',
  'credential',
  'idtoken',
  'passphrase',
  'password',
  'personalaccesstoken',
  'privatekey',
  'refreshtoken',
  'secret',
  'secretaccesskey',
  'secretkey',
  'token',
};
final _credentialSeparators = RegExp('[-_]');
final _configurationLink = RegExp(r'//[^\s<>{}"]+');

/// Returns a bounded display copy without recognized credential material.
Map<String, Object?> redactConfigurationForDisplay(
  Map<String, dynamic> config,
) => _redactMap(normalizeProjectDocument(config, boundExpandedText: true));

Map<String, Object?> _redactMap(Map<String, dynamic> map) => {
  for (final entry in map.entries)
    if (!containsRecognizedCredential(entry.key))
      entry.key: _isCredentialField(entry.key)
          ? _redacted
          : _redactValue(entry.value),
};

Object? _redactValue(Object? value) => switch (value) {
  Map<String, dynamic>() => _redactMap(value),
  List() => [for (final item in value) _redactValue(item)],
  String() when containsRecognizedCredential(value) => _redacted,
  _ => value,
};

bool _isCredentialField(String key) => _credentialFields.contains(
  key.toLowerCase().replaceAll(_credentialSeparators, ''),
);

final _unsafeApiProperty = RegExp(
  r'[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]',
);

/// Checks a property label before exposing it in an API inventory.
bool isSafeApiPropertyName(String name) =>
    name.length <= 128 &&
    name.isNotEmpty &&
    !_unsafeApiProperty.hasMatch(name) &&
    !name.contains('@') &&
    !name.contains('://') &&
    !containsRecognizedCredential(name);

/// Checks the credential shapes recognized by configuration redaction.
bool containsRecognizedCredential(String text) {
  if (_patterns.values.any((pattern) => pattern.hasMatch(text))) return true;
  // The optional scheme in the shared pattern need not be scanned before //.
  for (
    var start = text.indexOf('//');
    start >= 0;
    start = text.indexOf('//', start + 1)
  ) {
    if (credentialBearingLink.matchAsPrefix(text, start) != null) return true;
  }
  if (!text.contains('?') && !text.contains('@')) return false;
  for (final link in _configurationLink.allMatches(text)) {
    final uri = Uri.tryParse(text, link.start, link.end);
    if (uri == null || uri.host.isEmpty) continue;
    if (uri.userInfo.isNotEmpty) return true;
    if (!uri.hasQuery) continue;
    for (final field in uri.query.split('&')) {
      final separator = field.indexOf('=');
      if (separator <= 0 || separator == field.length - 1) continue;
      try {
        if (_isCredentialField(
          Uri.decodeQueryComponent(field.substring(0, separator)),
        )) {
          return true;
        }
      } on FormatException {
        // Continue checking independently decodable parameter names.
      } on ArgumentError {
        // Continue checking independently decodable parameter names.
      }
    }
  }
  return false;
}

List<Map<String, Object?>> secretFindings(String text, String path) {
  final findings = <Map<String, Object?>>[];
  var lineNumber = 0;
  for (final line in const LineSplitter().convert(text)) {
    lineNumber++;
    for (final entry in _patterns.entries) {
      if (entry.value.hasMatch(line)) {
        findings.add({'id': entry.key, 'path': path, 'line': lineNumber});
      }
    }
  }
  return findings;
}
