import 'dart:convert';
import 'dart:io';

import 'project.dart';
import 'snapshot_reader.dart';

/// Evidence for the exact project-root inputs known to influence analysis.
final class AnalyzerInputs {
  AnalyzerInputs(this.project);

  final Project project;

  static const knownPaths = {
    '.dart_tool/package_config.json': 'package_configuration',
    'analysis_options.yaml': 'analysis_options',
    'devkit.yaml': 'devkit_configuration',
    'pubspec.lock': 'dependency_lock',
    'pubspec.yaml': 'package_manifest',
  };

  static const _invalid = FormatException('Invalid analyzer input evidence.');
  static final _digest = RegExp(r'^[0-9a-f]{64}(?![\s\S])');

  Map<String, Object?> observe() {
    final paths = [
      for (final entry in knownPaths.entries)
        {'path': entry.key, 'kind': entry.value, ..._observePath(entry.key)},
    ];
    return {
      'status': paths.any((path) => path['status'] == 'unavailable')
          ? 'partial'
          : 'available',
      'paths': paths,
    };
  }

  /// Reports a publication guard failure for complete canonical evidence.
  static String? blockingReason(
    Map<String, Object?> expected,
    Map<String, Object?> observed,
  ) {
    if (observed['status'] != 'available') return 'analyzer_inputs_unavailable';
    if (jsonEncode(expected) != jsonEncode(observed)) {
      return 'analyzer_inputs_changed';
    }
    return null;
  }

  Map<String, Object?> _observePath(String relative) {
    const unavailable = {'status': 'unavailable'};
    try {
      final path = project.resolve(relative);
      final type = FileSystemEntity.typeSync(path, followLinks: false);
      if (type == FileSystemEntityType.notFound && _confirmedAbsent(path)) {
        return const {'status': 'absent'};
      }
      if (type != FileSystemEntityType.file) return unavailable;
      // Only regular files are eligible for a synchronous content read.
      if (!Platform.isWindows &&
          (FileStat.statSync(path).mode & 0xf000) != 0x8000) {
        return unavailable;
      }
      final evidence = readSnapshotRecord(
        project,
        relative,
        (bytes) => {'bytes': bytes.length},
        _invalid,
      );
      return {
        'status': 'present',
        'sha256': evidence.sha256,
        'bytes': evidence.record['bytes'],
      };
    } on FormatException {
      return unavailable;
    } on FileSystemException {
      return unavailable;
    }
  }

  // typeSync also reports notFound for lookup errors. Check the native error
  // through a leaf lookup that does not follow a symbolic link.
  static bool _confirmedAbsent(String path) {
    try {
      Link(path).targetSync();
      return false;
    } on FileSystemException catch (error) {
      final code = error.osError?.errorCode;
      return code == 2 || (Platform.isWindows && code == 3);
    }
  }

  /// Validates and normalizes complete evidence without consulting live inputs.
  static Map<String, Object?> validate(Object? value) {
    if (value is! Map<String, Object?> ||
        value.length != 2 ||
        value['status'] != 'available') {
      throw _invalid;
    }
    final paths = value['paths'];
    if (paths is! List || paths.length != knownPaths.length) throw _invalid;

    final normalized = <String, Map<String, Object?>>{};
    for (final row in paths) {
      if (row is! Map<String, Object?>) throw _invalid;
      final path = row['path'];
      final kind = knownPaths[path];
      if (path is! String ||
          kind == null ||
          kind != row['kind'] ||
          normalized.containsKey(path)) {
        throw _invalid;
      }
      final status = row['status'];
      if (status == 'absent' && row.length == 3) {
        normalized[path] = {'path': path, 'kind': kind, 'status': status};
        continue;
      }
      final digest = row['sha256'];
      final bytes = row['bytes'];
      if (status != 'present' ||
          row.length != 5 ||
          digest is! String ||
          !_digest.hasMatch(digest) ||
          bytes is! int ||
          bytes < 0 ||
          bytes > maxProjectDocumentBytes) {
        throw _invalid;
      }
      normalized[path] = {
        'path': path,
        'kind': kind,
        'status': status,
        'sha256': digest,
        'bytes': bytes,
      };
    }

    return {
      'status': 'available',
      'paths': [for (final path in knownPaths.keys) normalized[path]!],
    };
  }
}
