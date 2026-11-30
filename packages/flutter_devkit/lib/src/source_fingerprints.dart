import 'dart:io';

import 'package:crypto/crypto.dart';

import 'maintenance.dart';
import 'project.dart';

/// Bounded, read-only content evidence for changed Dart source candidates.
final class SourceFingerprints {
  SourceFingerprints(this.project);

  final Project project;

  static const _maxFiles = 128;
  static const _maxBytes = 1024 * 1024;

  Map<String, Object?> changed(GitChangeSet changes, List<String> roots) {
    final scopedRoots = roots.toSet().toList()..sort();
    final paths =
        changes.paths
            .where(
              (path) =>
                  path.endsWith('.dart') &&
                  scopedRoots.any((root) => path.startsWith('$root/')),
            )
            .toList()
          ..sort();
    final entries = <Map<String, Object?>>[];
    var attempts = 0;
    for (final path in paths) {
      final current = changes.currentPaths.contains(path);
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
    final status = switch (changes.status) {
      'unavailable' => 'unavailable',
      'partial' => 'partial',
      _
          when scopedRoots.isEmpty ||
              entries.any(
                (entry) => !const {
                  'fingerprinted',
                  'removed',
                }.contains(entry['status']),
              ) =>
        'partial',
      _ when entries.isEmpty => 'clean',
      _ => 'available',
    };
    return {
      'status': status,
      'roots': scopedRoots,
      'paths': entries,
      'change_set': changes.summary,
      'limits': {'max_files': _maxFiles, 'max_bytes_per_file': _maxBytes},
      'limitations': [
        'Candidates are scoped Dart paths from staged, unstaged and untracked Git evidence.',
        'Fingerprints describe observed worktree bytes. This command does not resolve Dart or update an index.',
      ],
    };
  }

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
