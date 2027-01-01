import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'project.dart';
import 'snapshot_reader.dart';

/// Fingerprints project inputs and the local analysis options include graph.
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

  static const _options = 'analysis_options.yaml';
  static const _includeKind = 'analysis_options_include';
  static const _maxIncludes = 32;
  static const _maxPathLength = 1024;

  Map<String, Object?> observe() {
    final rows = <String, Map<String, Object?>>{};
    for (final entry in knownPaths.entries) {
      rows[entry.key] = {
        'path': entry.key,
        'kind': entry.value,
        ..._observePath(entry.key, options: entry.key == _options),
      };
    }
    final root = rows[_options]!;
    var remaining = maxProjectDocumentBytes - (root['bytes'] as int? ?? 0);
    final pending = <String>[_options];
    try {
      while (pending.isNotEmpty) {
        final parent = rows[pending.removeLast()]!;
        for (final path in _children(parent)) {
          if (rows.containsKey(path)) continue;
          if (rows.length >= knownPaths.length + _maxIncludes) throw _invalid;
          final child = _observePath(path, options: true, maxBytes: remaining);
          remaining -= child['bytes'] as int? ?? 0;
          rows[path] = {
            'path': path,
            'kind': _includeKind,
            ...child,
            if (child['status'] == 'absent') 'status': 'unavailable',
          };
          pending.add(path);
        }
      }
      _checkGraph(rows);
    } on FormatException {
      rows[_options] = {
        'path': _options,
        'kind': 'analysis_options',
        'status': 'unavailable',
      };
    }
    return {
      'status': rows.values.any((row) => row['status'] == 'unavailable')
          ? 'partial'
          : 'available',
      'paths': _ordered(rows),
    };
  }

  static List<Map<String, Object?>> _ordered(
    Map<String, Map<String, Object?>> rows,
  ) {
    final included =
        rows.keys.where((key) => !knownPaths.containsKey(key)).toList()..sort();
    return [
      for (final key in [...knownPaths.keys, ...included]) rows[key]!,
    ];
  }

  static Iterable<String> _children(Map<String, Object?> row) =>
      (row['includes'] as List?)?.cast<String>() ?? const [];

  // Reject cycles, orphan rows and links to unrecorded inputs. Historical
  // evidence is validated independently of the current filesystem.
  static void _checkGraph(Map<String, Map<String, Object?>> rows) {
    final visiting = <String>{};
    final visited = <String>{};
    var remaining = maxProjectDocumentBytes;
    void visit(String path) {
      if (visited.contains(path)) return;
      final row = rows[path];
      if (row == null || !visiting.add(path)) throw _invalid;
      remaining -= row['bytes'] as int? ?? 0;
      if (remaining < 0) throw _invalid;
      for (final child in _children(row)) {
        visit(child);
      }
      visiting.remove(path);
      visited.add(path);
    }

    visit(_options);
    if (visited.length != rows.length - knownPaths.length + 1) throw _invalid;
  }

  static void _validateIncludePath(String path) {
    if (path.length > _maxPathLength || knownPaths.containsKey(path)) {
      throw _invalid;
    }
    try {
      validateRelativePath(path);
    } on FormatException {
      throw _invalid;
    }
  }

  static List<String> _localIncludes(String parent, List<int> bytes) {
    final document = loadYaml(utf8.decode(bytes));
    if (document is! YamlMap || !document.containsKey('include')) {
      return const [];
    }
    final include = document['include'];
    final entries = include is YamlList ? include : [include];
    final result = <String>{};
    for (final raw in entries) {
      if (raw is! String ||
          raw.isEmpty ||
          raw.length > _maxPathLength ||
          raw.contains(r'\')) {
        throw _invalid;
      }
      final uri = Uri.parse(raw);
      // Package URIs need package resolution outside the local file graph.
      if (uri.scheme == 'package') continue;
      if (uri.hasScheme ||
          uri.hasAuthority ||
          uri.hasAbsolutePath ||
          uri.hasQuery ||
          uri.hasFragment ||
          uri.path.isEmpty ||
          uri.pathSegments.any((part) => part.contains('/'))) {
        throw _invalid;
      }
      final path = p.posix.normalize(
        p.posix.join(p.posix.dirname(parent), uri.pathSegments.join('/')),
      );
      _validateIncludePath(path);
      result.add(path);
      if (result.length > _maxIncludes) throw _invalid;
    }
    return result.toList();
  }

  /// Compares canonical captured evidence against the exact live project paths.
  Map<String, Object?> compareCaptured(Map<String, Object?>? captured) {
    if (captured == null) {
      return {'status': 'unavailable', 'reason': 'captured_inputs_unavailable'};
    }
    return _compare(captured, observe());
  }

  /// Reports a publication guard failure for complete canonical evidence.
  static String? blockingReason(
    Map<String, Object?> expected,
    Map<String, Object?> observed,
  ) => switch (_compare(expected, observed)['status']) {
    'unavailable' => 'analyzer_inputs_unavailable',
    'changed' => 'analyzer_inputs_changed',
    _ => null,
  };

  static Map<String, Object?> _compare(
    Map<String, Object?> expected,
    Map<String, Object?> observed,
  ) {
    Map<String, Map<String, Object?>> byPath(Map<String, Object?> input) => {
      for (final row in (input['paths'] as List).cast<Map<String, Object?>>())
        row['path'] as String: row,
    };
    final capturedPaths = byPath(expected);
    final livePaths = byPath(observed);
    final added = <String>[];
    final removed = <String>[];
    final changed = <String>[];
    final unavailable = <String>[];
    final paths = {...capturedPaths.keys, ...livePaths.keys}.toList()..sort();
    for (final path in paths) {
      final captured = capturedPaths[path];
      final live = livePaths[path];
      if (live == null && observed['status'] != 'available') continue;
      switch ((captured?['status'] ?? 'absent', live?['status'] ?? 'absent')) {
        case (_, 'unavailable'):
          unavailable.add(path);
        case ('absent', 'present'):
          added.add(path);
        case ('present', 'absent'):
          removed.add(path);
        case ('present', 'present')
            when captured!['sha256'] != live!['sha256'] ||
                captured['bytes'] != live['bytes'] ||
                !sameProjectValue(captured['includes'], live['includes']):
          changed.add(path);
      }
    }
    return {
      'status': observed['status'] != 'available'
          ? 'unavailable'
          : added.isNotEmpty || removed.isNotEmpty || changed.isNotEmpty
          ? 'changed'
          : 'matching',
      'added_paths': added,
      'removed_paths': removed,
      'changed_paths': changed,
      'unavailable_paths': unavailable,
    };
  }

  Map<String, Object?> _observePath(
    String relative, {
    required bool options,
    int maxBytes = maxProjectDocumentBytes,
  }) {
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
        (bytes) {
          final includes = options
              ? _localIncludes(relative, bytes)
              : const <String>[];
          return {
            'bytes': bytes.length,
            if (includes.isNotEmpty) 'includes': includes,
          };
        },
        _invalid,
        maxBytes: maxBytes,
      );
      return {
        'status': 'present',
        'sha256': evidence.sha256,
        ...evidence.record,
      };
    } on YamlException {
      return unavailable;
    } on StackOverflowError {
      return unavailable;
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
    if (paths is! List ||
        paths.length < knownPaths.length ||
        paths.length > knownPaths.length + _maxIncludes) {
      throw _invalid;
    }

    final normalized = <String, Map<String, Object?>>{};
    for (final row in paths) {
      if (row is! Map<String, Object?>) throw _invalid;
      final path = row['path'];
      if (path is! String || normalized.containsKey(path)) throw _invalid;
      final kind = knownPaths[path] ?? _includeKind;
      if (kind != row['kind']) throw _invalid;
      if (kind == _includeKind) _validateIncludePath(path);
      final status = row['status'];
      if (status == 'absent' && kind != _includeKind && row.length == 3) {
        normalized[path] = {'path': path, 'kind': kind, 'status': status};
        continue;
      }
      final digest = row['sha256'];
      final bytes = row['bytes'];
      final includes = <String>{};
      if (row.containsKey('includes')) {
        final links = row['includes'];
        if ((path != _options && kind != _includeKind) ||
            links is! List ||
            links.isEmpty ||
            links.length > _maxIncludes) {
          throw _invalid;
        }
        for (final link in links) {
          if (link is! String || !includes.add(link)) throw _invalid;
          _validateIncludePath(link);
        }
      }
      if (status != 'present' ||
          row.length != (includes.isEmpty ? 5 : 6) ||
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
        if (includes.isNotEmpty) 'includes': includes.toList(),
      };
    }
    if (!knownPaths.keys.every(normalized.containsKey)) throw _invalid;
    _checkGraph(normalized);
    return {'status': 'available', 'paths': _ordered(normalized)};
  }
}
