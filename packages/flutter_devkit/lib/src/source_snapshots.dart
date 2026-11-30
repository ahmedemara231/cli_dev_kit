import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'project.dart';
import 'source_fingerprints.dart';

/// Prepares and inspects immutable source fingerprint baselines.
final class SourceSnapshots {
  SourceSnapshots(this.project);

  final Project project;

  static final _identifier = RegExp(
    r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*(?![\s\S])',
  );
  static final _digest = RegExp(r'^[a-f0-9]{64}(?![\s\S])');
  static const _fields = {
    'status',
    'source_scope',
    'roots',
    'paths',
    'scope_findings',
    'limits',
  };
  static const _invalid = FormatException(
    'Invalid or unavailable source fingerprint snapshot.',
  );

  Map<String, String> create(String id, Map<String, Object?> inventory) {
    final path = _path(id);
    final record = {
      'schema_version': 1,
      for (final field in _fields) field: inventory[field],
    };
    final contents = '${const JsonEncoder.withIndent('  ').convert(record)}\n';
    _decode(utf8.encode(contents));
    return {path: contents};
  }

  Map<String, Object?> inspect(String id) {
    final relative = _path(id);
    try {
      final path = project.resolve(relative);
      if (FileSystemEntity.typeSync(path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw _invalid;
      }
      final before = FileStat.statSync(path);
      if (before.type != FileSystemEntityType.file ||
          before.size > maxProjectDocumentBytes) {
        throw _invalid;
      }
      final input = File(path).openSync();
      final List<int> bytes;
      try {
        bytes = input.readSync(maxProjectDocumentBytes + 1);
        if (before.size != bytes.length || input.lengthSync() != bytes.length) {
          throw _invalid;
        }
      } finally {
        input.closeSync();
      }
      final after = FileStat.statSync(project.resolve(relative));
      if (after.type != FileSystemEntityType.file ||
          after.size != before.size ||
          after.mode != before.mode ||
          after.modified != before.modified ||
          after.changed != before.changed) {
        throw _invalid;
      }
      final record = _decode(bytes);
      return {
        'snapshot': {
          'id': id,
          'schema_version': record['schema_version'],
          'sha256': sha256.convert(bytes).toString(),
        },
        for (final field in _fields) field: record[field],
      };
    } on FormatException {
      throw _invalid;
    } on FileSystemException {
      throw _invalid;
    }
  }

  static String _path(String id) {
    if (!_identifier.hasMatch(id)) {
      throw const FormatException(
        'Source snapshot IDs must be lower snake case.',
      );
    }
    return '.devkit/registry/index/$id.json';
  }

  static Map<String, Object?> _decode(List<int> bytes) {
    if (bytes.length > maxProjectDocumentBytes) throw _invalid;
    try {
      final record = jsonDecode(utf8.decode(bytes));
      if (record is! Map<String, Object?> ||
          record.length != _fields.length + 1 ||
          record['schema_version'] != 1 ||
          !_fields.every(record.containsKey)) {
        throw _invalid;
      }
      final limits = SourceFingerprints.inventoryLimits;
      final recordedLimits = record['limits'];
      if (recordedLimits is! Map ||
          recordedLimits.length != limits.length ||
          !limits.entries.every(
            (entry) => recordedLimits[entry.key] == entry.value,
          )) {
        throw _invalid;
      }
      final roots = _paths(record['roots']);
      final scope = roots.isEmpty ? 'unconfigured' : 'available';
      if (record['source_scope'] != scope) throw _invalid;
      final files = _rows(record['paths']);
      final findings = _rows(record['scope_findings']);
      final sourcePaths = _paths([for (final row in files) row['path']]);
      if (files.length > limits['max_traversal_entries']! ||
          sourcePaths.any(
            (path) =>
                !path.endsWith('.dart') ||
                !roots.any((root) => path.startsWith('$root/')),
          ) ||
          findings.any((row) => !_validFinding(row, roots))) {
        throw _invalid;
      }
      var fingerprints = 0;
      for (final file in files) {
        final status = file['status'];
        if (status == 'fingerprinted') {
          final digest = file['sha256'];
          final size = file['bytes'];
          if (file.length != 4 ||
              digest is! String ||
              !_digest.hasMatch(digest) ||
              size is! int ||
              size < 0 ||
              size > limits['max_bytes_per_file']!) {
            throw _invalid;
          }
          fingerprints++;
        } else if (file.length != 2 ||
            !const {
              'unsafe',
              'unavailable',
              'oversized',
              'budget_exceeded',
            }.contains(status)) {
          throw _invalid;
        }
      }
      final status =
          roots.isEmpty || findings.isNotEmpty || fingerprints != files.length
          ? 'partial'
          : files.isEmpty
          ? 'clean'
          : 'available';
      if (fingerprints > limits['max_files']! || record['status'] != status) {
        throw _invalid;
      }
      return record;
    } on FormatException {
      throw _invalid;
    }
  }

  static List<String> _paths(Object? values) {
    if (values is! List || values.any((value) => value is! String)) {
      throw _invalid;
    }
    final paths = values.cast<String>();
    for (var i = 0; i < paths.length; i++) {
      validateRelativePath(paths[i]);
      if (i > 0 && paths[i - 1].compareTo(paths[i]) >= 0) throw _invalid;
    }
    return paths;
  }

  static List<Map<String, Object?>> _rows(Object? values) {
    if (values is! List ||
        values.any((value) => value is! Map<String, Object?>)) {
      throw _invalid;
    }
    return values.cast<Map<String, Object?>>();
  }

  static bool _validFinding(Map<String, Object?> row, List<String> roots) {
    final path = row['path'];
    if (path is! String ||
        row.length != 2 ||
        !const {
          'missing',
          'unsafe',
          'unavailable',
          'budget_exceeded',
          'unsupported_path',
        }.contains(row['status'])) {
      return false;
    }
    validateRelativePath(path);
    return roots.any((root) => path == root || path.startsWith('$root/'));
  }
}
