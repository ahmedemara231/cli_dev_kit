import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

const _maxSourceBytes = 1024 * 1024;

typedef DartSourceFinding = ({String status, String message, int? line});
typedef DartSourceMatch = ({String message, int offset});

/// Parses a bounded project source and maps syntax matches to file locations.
/// An empty result means the source was fully parsed without a rule violation.
List<DartSourceFinding> checkDartSource(
  File source,
  String check,
  Iterable<DartSourceMatch> Function(CompilationUnit) findMatches,
) {
  final unavailable = (
    status: 'pending',
    message: 'Dart source is unavailable for $check inspection.',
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
          message: 'Dart source exceeds the $check check size limit.',
          line: null,
        ),
      ];
    }

    final parsed = parseString(
      content: utf8.decode(bytes),
      throwIfDiagnostics: false,
    );
    return [
      for (final match in findMatches(parsed.unit))
        (
          status: 'failed',
          message: match.message,
          line: parsed.lineInfo.getLocation(match.offset).lineNumber,
        ),
      if (parsed.errors.isNotEmpty)
        (
          status: 'pending',
          message: 'Dart syntax diagnostics leave $check coverage incomplete.',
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
        message: 'Dart source could not be parsed within the $check check.',
        line: null,
      ),
    ];
  }
}

bool _isRegularFile(File source) =>
    FileSystemEntity.typeSync(source.path, followLinks: false) ==
    FileSystemEntityType.file;
