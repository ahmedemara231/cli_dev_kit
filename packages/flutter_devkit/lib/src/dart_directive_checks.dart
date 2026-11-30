import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

const _maxSourceBytes = 1024 * 1024;

enum DartDirectiveKind {
  imports('import'),
  exports('export');

  const DartDirectiveKind(this.label);
  final String label;

  bool matches(NamespaceDirective directive) => switch (this) {
    imports => directive is ImportDirective,
    exports => directive is ExportDirective,
  };
}

/// Inspects one scoped Dart file for forbidden namespace directive URI literals.
/// An empty result means the file was fully parsed and had no matching directives.
List<({String status, String message, int? line})> checkForbiddenUris(
  File source,
  DartDirectiveKind kind,
  Set<String> uris,
  List<String> uriPrefixes,
) {
  final unavailable = (
    status: 'pending',
    message: 'Dart source is unavailable for ${kind.label} inspection.',
    line: null,
  );
  try {
    if (!_isRegularFile(source)) return [unavailable];
    final input = source.openSync();
    final List<int> bytes;
    try {
      if (!_isRegularFile(source)) return [unavailable];
      bytes = input.readSync(_maxSourceBytes + 1);
      if (bytes.length <= _maxSourceBytes &&
          (input.lengthSync() != bytes.length || !_isRegularFile(source))) {
        return [unavailable];
      }
    } finally {
      input.closeSync();
    }
    if (bytes.length > _maxSourceBytes) {
      return [
        (
          status: 'pending',
          message: 'Dart source exceeds the ${kind.label} check size limit.',
          line: null,
        ),
      ];
    }

    final parsed = parseString(
      content: utf8.decode(bytes),
      throwIfDiagnostics: false,
    );
    return [
      for (final directive
          in parsed.unit.directives.whereType<NamespaceDirective>())
        if (kind.matches(directive))
          for (final literal in [
            directive.uri,
            for (final configuration in directive.configurations)
              configuration.uri,
          ])
            if (literal.stringValue case final uri?
                when uris.contains(uri) || uriPrefixes.any(uri.startsWith))
              (
                status: 'failed',
                message: 'Forbidden Dart ${kind.label}.',
                line: parsed.lineInfo.getLocation(literal.offset).lineNumber,
              ),
      if (parsed.errors.isNotEmpty)
        (
          status: 'pending',
          message:
              'Dart syntax diagnostics leave ${kind.label} coverage incomplete.',
          line: null,
        ),
    ];
  } on FileSystemException {
    return [unavailable];
  } on FormatException {
    return [
      (
        status: 'pending',
        message: 'Dart source is not valid UTF-8.',
        line: null,
      ),
    ];
  } on StackOverflowError {
    return [
      (
        status: 'pending',
        message:
            'Dart source could not be parsed within the ${kind.label} check.',
        line: null,
      ),
    ];
  }
}

bool _isRegularFile(File source) =>
    FileSystemEntity.typeSync(source.path, followLinks: false) ==
    FileSystemEntityType.file;
