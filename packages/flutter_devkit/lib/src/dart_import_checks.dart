import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

const _maxSourceBytes = 1024 * 1024;

/// Inspects one scoped Dart file for forbidden import URI literals.
/// An empty result means the file was fully parsed and had no matching imports.
List<({String status, String message, int? line})> checkForbiddenImports(
  File source,
  Set<String> uris,
  List<String> uriPrefixes,
) {
  try {
    if (!_isRegularFile(source)) return [_unavailable];
    final input = source.openSync();
    final List<int> bytes;
    try {
      if (!_isRegularFile(source)) return [_unavailable];
      bytes = input.readSync(_maxSourceBytes + 1);
      if (bytes.length <= _maxSourceBytes &&
          (input.lengthSync() != bytes.length || !_isRegularFile(source))) {
        return [_unavailable];
      }
    } finally {
      input.closeSync();
    }
    if (bytes.length > _maxSourceBytes) {
      return [
        (
          status: 'pending',
          message: 'Dart source exceeds the import check size limit.',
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
          in parsed.unit.directives.whereType<ImportDirective>())
        for (final literal in [
          directive.uri,
          for (final configuration in directive.configurations)
            configuration.uri,
        ])
          if (literal.stringValue case final uri?
              when uris.contains(uri) || uriPrefixes.any(uri.startsWith))
            (
              status: 'failed',
              message: 'Forbidden Dart import.',
              line: parsed.lineInfo.getLocation(literal.offset).lineNumber,
            ),
      if (parsed.errors.isNotEmpty)
        (
          status: 'pending',
          message: 'Dart syntax diagnostics leave import coverage incomplete.',
          line: null,
        ),
    ];
  } on FileSystemException {
    return [_unavailable];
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
        message: 'Dart source could not be parsed within the import check.',
        line: null,
      ),
    ];
  }
}

bool _isRegularFile(File source) =>
    FileSystemEntity.typeSync(source.path, followLinks: false) ==
    FileSystemEntityType.file;

const _unavailable = (
  status: 'pending',
  message: 'Dart source is unavailable for import inspection.',
  line: null,
);
