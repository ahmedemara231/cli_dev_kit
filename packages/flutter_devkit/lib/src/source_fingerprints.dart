import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'maintenance.dart';
import 'project.dart';

/// Bounded, read-only content evidence for changed Dart source candidates.
final class SourceFingerprints {
  SourceFingerprints(this.project);

  final Project project;

  static const _maxFiles = 128;
  static const _maxBytes = 1024 * 1024;
  static const _maxTraversalEntries = 4096;
  static const inventoryLimits = {
    'max_files': _maxFiles,
    'max_bytes_per_file': _maxBytes,
    'max_traversal_entries': _maxTraversalEntries,
  };
  static const _invalidationInputs = {
    '.dart_tool/package_config.json': 'package_configuration',
    'analysis_options.yaml': 'analysis_options',
    'devkit.yaml': 'devkit_configuration',
    'pubspec.lock': 'dependency_lock',
    'pubspec.yaml': 'package_manifest',
  };

  Map<String, Object?> changed(GitChangeSet changes, List<String>? roots) {
    final scopedRoots = (roots ?? const <String>[]).toSet().toList()..sort();
    final sourceScope = _scopeStatus(roots);
    final inputs = [
      for (final entry in _invalidationInputs.entries)
        if (changes.paths.contains(entry.key))
          {
            'path': entry.key,
            'kind': entry.value,
            'status': changes.currentPaths.contains(entry.key)
                ? 'changed'
                : 'removed',
          },
    ];
    final paths =
        changes.paths
            .where(
              (path) =>
                  path.endsWith('.dart') &&
                  scopedRoots.any((root) => path.startsWith('$root/')),
            )
            .toList()
          ..sort();
    final entries = _pathEntries(paths, currentPaths: changes.currentPaths);
    final status = switch (changes.status) {
      'unavailable' => 'unavailable',
      'partial' => 'partial',
      _
          when sourceScope != 'available' ||
              changes.worktreeDirty == true ||
              _hasGaps(entries) =>
        'partial',
      _ when entries.isEmpty && inputs.isEmpty => 'clean',
      _ => 'available',
    };
    return {
      'status': status,
      'source_scope': sourceScope,
      'roots': scopedRoots,
      'paths': entries,
      'invalidation_inputs': inputs,
      'change_set': changes.summary,
      'limits': {'max_files': _maxFiles, 'max_bytes_per_file': _maxBytes},
      'limitations': [
        if (changes.source == 'git_commit_range')
          'Candidates are scoped Dart paths from the committed Git range.'
        else
          'Candidates are scoped Dart paths from staged, unstaged and untracked Git evidence.',
        if (changes.worktreeDirty == true)
          'The current worktree contains uncommitted changes.',
        'Fingerprints describe observed worktree bytes. This command does not resolve Dart or update an index.',
        'Invalidation inputs use exact Git-visible project paths. Ignored tooling changes and indirect configuration inputs require separate evidence.',
        if (roots == null)
          'The active DevKit configuration could not be loaded.',
      ],
    };
  }

  Future<Map<String, Object?>> initial(List<String>? roots) async {
    final scopedRoots = (roots ?? const <String>[]).toSet().toList()..sort();
    final sourceScope = _scopeStatus(roots);
    final pending = [...scopedRoots];
    final visited = <String>{};
    final sources = <String>{};
    final findings = <(String, String)>{};
    var remaining = _maxTraversalEntries;
    for (var index = 0; index < pending.length; index++) {
      final directory = pending[index];
      if (!visited.add(directory)) continue;
      if (visited.length > _maxTraversalEntries) {
        findings.add((directory, 'budget_exceeded'));
        break;
      }
      try {
        final location = project.resolve(directory);
        final type = FileSystemEntity.typeSync(location, followLinks: false);
        if (type != FileSystemEntityType.directory) {
          findings.add((
            directory,
            type == FileSystemEntityType.notFound ? 'missing' : 'unsafe',
          ));
          continue;
        }
        final before = FileStat.statSync(location);
        if (before.type != FileSystemEntityType.directory) {
          findings.add((directory, 'unavailable'));
          continue;
        }
        final children = await Directory(location)
            .list(followLinks: false)
            .take(remaining + 1)
            .toList();
        if (children.length > remaining) {
          findings.add((directory, 'budget_exceeded'));
          break;
        }
        remaining -= children.length;
        final after = FileStat.statSync(project.resolve(directory));
        if (after.type != FileSystemEntityType.directory ||
            after.mode != before.mode ||
            after.modified != before.modified ||
            after.changed != before.changed) {
          findings.add((directory, 'unavailable'));
          continue;
        }
        children.sort((a, b) => a.path.compareTo(b.path));
        for (final child in children) {
          final path = '$directory/${p.basename(child.path)}';
          try {
            validateRelativePath(path);
          } on FormatException {
            findings.add((directory, 'unsupported_path'));
            continue;
          }
          if (child is Directory) {
            pending.add(path);
          } else if (path.endsWith('.dart')) {
            sources.add(path);
          } else if (child is Link) {
            findings.add((path, 'unsafe'));
          }
        }
      } on FormatException {
        findings.add((directory, 'unsafe'));
      } on FileSystemException {
        findings.add((directory, 'unavailable'));
      }
    }
    final entries = _pathEntries(sources.toList()..sort());
    final orderedFindings = findings.toList()
      ..sort((a, b) {
        final order = a.$1.compareTo(b.$1);
        return order == 0 ? a.$2.compareTo(b.$2) : order;
      });
    return {
      'status':
          sourceScope != 'available' || findings.isNotEmpty || _hasGaps(entries)
          ? 'partial'
          : entries.isEmpty
          ? 'clean'
          : 'available',
      'source_scope': sourceScope,
      'roots': scopedRoots,
      'paths': entries,
      'scope_findings': [
        for (final (path, status) in orderedFindings)
          {'path': path, 'status': status},
      ],
      'limits': inventoryLimits,
      'limitations': [
        'Candidates come from configured roots without Git state or ignore rules.',
        'Fingerprints describe observed worktree bytes. This command does not resolve Dart or update an index.',
        if (roots == null)
          'The active DevKit configuration could not be loaded.',
      ],
    };
  }

  /// Observes explicitly selected paths using the same guarded read budget.
  List<Map<String, Object?>> exactPaths(Set<String> paths) =>
      _pathEntries(paths.toList()..sort());

  List<Map<String, Object?>> _pathEntries(
    List<String> paths, {
    Set<String>? currentPaths,
  }) {
    final entries = <Map<String, Object?>>[];
    var attempts = 0;
    for (final path in paths) {
      final current = currentPaths?.contains(path) ?? true;
      if (current) attempts++;
      entries.add({
        'path': path,
        if (!current)
          'status': 'removed'
        else if (attempts > _maxFiles)
          'status': 'budget_exceeded'
        else
          ..._fingerprint(path),
      });
    }
    return entries;
  }

  static String _scopeStatus(List<String>? roots) => roots == null
      ? 'unavailable'
      : roots.isEmpty
      ? 'unconfigured'
      : 'available';

  static bool _hasGaps(List<Map<String, Object?>> entries) => entries.any(
    (entry) => !const {'fingerprinted', 'removed'}.contains(entry['status']),
  );

  Map<String, Object?> _fingerprint(String path) {
    const unsafe = {'status': 'unsafe'};
    const unavailable = {'status': 'unavailable'};
    try {
      final file = File(project.resolve(path));
      final before = file.statSync();
      if (before.type == FileSystemEntityType.notFound) return unavailable;
      if (before.type != FileSystemEntityType.file) return unsafe;
      if (before.size > _maxBytes) return const {'status': 'oversized'};
      final input = file.openSync();
      try {
        if (input.lengthSync() != before.size) return unavailable;
        final bytes = input.readSync(before.size);
        if (bytes.length != before.size ||
            input.readByteSync() != -1 ||
            input.lengthSync() != before.size) {
          return unavailable;
        }
        final after = File(project.resolve(path)).statSync();
        if (after.type != FileSystemEntityType.file ||
            after.size != before.size ||
            after.mode != before.mode ||
            after.modified != before.modified ||
            after.changed != before.changed) {
          return unavailable;
        }
        return {
          'status': 'fingerprinted',
          'sha256': sha256.convert(bytes).toString(),
          'bytes': bytes.length,
        };
      } finally {
        input.closeSync();
      }
    } on FormatException {
      return unsafe;
    } on FileSystemException {
      return unavailable;
    }
  }
}
