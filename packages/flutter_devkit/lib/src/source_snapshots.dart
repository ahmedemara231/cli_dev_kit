import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'git_provenance.dart';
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

  static const _invalidRefresh = FormatException(
    'Invalid or unavailable source refresh record.',
  );

  Map<String, String> create(
    String id,
    Map<String, Object?> inventory, {
    Map<String, Object?>? git,
  }) {
    final path = _path(id);
    final record = {
      'schema_version': git == null ? 1 : 2,
      for (final field in _fields) field: inventory[field],
      if (git != null) 'git': validateGitProvenance(git, _invalid),
    };
    final contents = '${const JsonEncoder.withIndent('  ').convert(record)}\n';
    _decode(utf8.encode(contents));
    return {path: contents};
  }

  Map<String, Object?> inspect(String id) {
    final result = _loadRecord(_path(id), _decode, _invalid);
    final record = result.record;
    return {
      'snapshot': {
        'id': id,
        'schema_version': record['schema_version'],
        'sha256': result.sha256,
        if (record.containsKey('git')) 'git': record['git'],
      },
      for (final field in _fields) field: record[field],
    };
  }

  Map<String, String> createRefresh(String id, Map<String, Object?> preview) {
    final path = _path(id, refresh: true);
    if (preview['status'] != 'available') throw _invalidRefresh;
    final comparison = preview['comparison'] as Map<String, Object?>;
    final base = comparison['snapshot'] as Map<String, Object?>;
    final changeSet = comparison['change_set'] as Map<String, Object?>;
    final record = {
      'schema_version': 1,
      'base_snapshot': {
        'id': base['id'],
        'sha256': base['sha256'],
        'head': changeSet['base'],
      },
      'head': changeSet['head'],
      'roots': comparison['current_roots'],
      'paths': preview['proposed_paths'],
    };
    final contents = '${const JsonEncoder.withIndent('  ').convert(record)}\n';
    _decodeRefresh(utf8.encode(contents));
    return {path: contents};
  }

  Map<String, Object?> inspectRefresh(String id) {
    final result = _loadRecord(
      _path(id, refresh: true),
      _decodeRefresh,
      _invalidRefresh,
    );
    final record = result.record;
    return {
      'status': 'available',
      'refresh': {
        'id': id,
        'schema_version': record['schema_version'],
        'sha256': result.sha256,
      },
      for (final key in ['base_snapshot', 'head', 'roots', 'paths'])
        key: record[key],
    };
  }

  ({Map<String, Object?> record, String sha256}) _loadRecord(
    String relative,
    Map<String, Object?> Function(List<int>) decode,
    FormatException invalid,
  ) {
    try {
      final path = project.resolve(relative);
      if (FileSystemEntity.typeSync(path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw invalid;
      }
      final before = FileStat.statSync(path);
      if (before.type != FileSystemEntityType.file ||
          before.size > maxProjectDocumentBytes) {
        throw invalid;
      }
      final input = File(path).openSync();
      final List<int> bytes;
      try {
        bytes = input.readSync(maxProjectDocumentBytes + 1);
        if (before.size != bytes.length || input.lengthSync() != bytes.length) {
          throw invalid;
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
        throw invalid;
      }
      return (record: decode(bytes), sha256: sha256.convert(bytes).toString());
    } on FormatException {
      throw invalid;
    } on FileSystemException {
      throw invalid;
    }
  }

  /// Compares a validated baseline with the current initial source inventory.
  static Map<String, Object?> compare(
    Map<String, Object?> baseline,
    Map<String, Object?> current, {
    bool gitCandidates = false,
  }) {
    final changeSet = current['change_set'] as Map?;
    final committed = changeSet?['source'] == 'git_commit_range';
    final baselineRoots = (baseline['roots'] as List).cast<String>();
    final currentRoots = (current['roots'] as List).cast<String>();
    final scopeMatch =
        baseline['source_scope'] == current['source_scope'] &&
        baselineRoots.length == currentRoots.length &&
        baselineRoots.toSet().containsAll(currentRoots);
    const completeStatuses = {'available', 'clean'};
    final complete =
        scopeMatch &&
        completeStatuses.contains(baseline['status']) &&
        completeStatuses.contains(current['status']);
    final after = {
      for (final row in _rows(current['paths'])) row['path'] as String: row,
    };
    final before = {
      for (final row in _rows(baseline['paths']))
        if (!gitCandidates || after.containsKey(row['path']))
          row['path'] as String: row,
    };
    final added = <String>[];
    final removed = <String>[];
    final absentFromBoth = <String>[];
    final changed = <Map<String, Object?>>[];
    final unchanged = <String>[];
    final unresolved = <Map<String, Object?>>[];
    for (final path in {...before.keys, ...after.keys}.toList()..sort()) {
      final earlier = before[path];
      final later = after[path];
      final absentNow = later == null || later['status'] == 'removed';
      if (earlier?['status'] == 'fingerprinted' &&
          later?['status'] == 'fingerprinted') {
        final oldDigest = earlier!['sha256'];
        final newDigest = later!['sha256'];
        if (oldDigest == newDigest) {
          unchanged.add(path);
        } else {
          changed.add({
            'path': path,
            'before_sha256': oldDigest,
            'after_sha256': newDigest,
          });
        }
      } else if (complete && earlier == null && absentNow) {
        absentFromBoth.add(path);
      } else if (complete && earlier == null) {
        added.add(path);
      } else if (complete && absentNow) {
        removed.add(path);
      } else {
        unresolved.add({
          'path': path,
          'baseline_status': earlier?['status'] ?? 'not_observed',
          'current_status': later?['status'] ?? 'not_observed',
        });
      }
    }
    return {
      'status': complete ? 'available' : 'partial',
      if (gitCandidates)
        'comparison_mode': committed ? 'git_committed' : 'git_changed_only',
      'snapshot': baseline['snapshot'],
      'baseline_roots': baselineRoots,
      'current_roots': currentRoots,
      'baseline_scope_findings': baseline['scope_findings'],
      'current_scope_findings': current['scope_findings'] ?? const [],
      'coverage': {
        'baseline_status': baseline['status'],
        'current_status': current['status'],
        'scope_match': scopeMatch,
        'membership': !complete
            ? 'partial'
            : committed
            ? 'committed_candidates'
            : gitCandidates
            ? 'changed_candidates'
            : 'complete',
      },
      if (gitCandidates) ...{
        'change_set': current['change_set'],
        'invalidation_inputs': current['invalidation_inputs'],
        'absent_from_both': absentFromBoth,
      },
      if (current.containsKey('current_git'))
        'current_git': current['current_git'],
      'added': added,
      'removed': removed,
      'changed': changed,
      'unchanged': unchanged,
      'unresolved': unresolved,
      'limitations': [
        'Fingerprints compare observed file bytes. Source moves and semantic changes require separate evidence.',
        if (committed)
          'Only committed path candidates were compared. Hashes reflect observed current worktree bytes.'
        else if (gitCandidates)
          'Only Git-visible changed Dart candidates were compared. Paths outside the candidate set and ignored tooling inputs were not checked.'
        else
          'Membership changes require matching roots and complete inventories on both sides.',
      ],
    };
  }

  /// Previews a bounded refresh using committed candidates and carried hashes.
  static Map<String, Object?> previewRefresh(
    Map<String, Object?> baseline,
    Map<String, Object?> current,
  ) {
    final comparison = compare(baseline, current, gitCandidates: true);
    final complete =
        comparison['status'] == 'available' &&
        comparison['comparison_mode'] == 'git_committed';
    final saved = _rows(baseline['paths']);
    final removed = (comparison['removed'] as List<String>).toSet();
    final plannedCount =
        saved.length + (comparison['added'] as List).length - removed.length;
    final blocked = [
      if (!complete) 'incomplete_comparison',
      if ((comparison['invalidation_inputs'] as List?)?.isNotEmpty == true)
        'invalidation_inputs_changed',
      if (complete &&
          plannedCount > SourceFingerprints.inventoryLimits['max_files']!)
        'fingerprint_budget_exceeded',
    ];
    final proposed = <Map<String, Object?>>[];
    if (blocked.isEmpty) {
      final candidates = {
        for (final file in _rows(current['paths']))
          if (file['status'] == 'fingerprinted') file['path'] as String: file,
      };
      final files = {
        for (final file in saved)
          if (!removed.contains(file['path'])) file['path'] as String: file,
        ...candidates,
      };
      for (final path in files.keys.toList()..sort()) {
        final file = files[path]!;
        proposed.add({
          'path': path,
          'sha256': file['sha256'],
          'bytes': file['bytes'],
          'evidence': candidates.containsKey(path) ? 'observed' : 'carried',
        });
      }
    }
    return {
      'status': blocked.isEmpty ? 'available' : 'partial',
      'comparison': comparison,
      'blocked_reasons': blocked,
      'proposed_paths': proposed,
      'limitations': [
        'Carried digests were read from the saved baseline and were not checked in the current worktree.',
        'The preview covers Git-visible committed paths. Ignored inputs and semantic changes require separate evidence.',
        'The preview leaves source files and saved baselines unchanged.',
      ],
    };
  }

  static String _path(String id, {bool refresh = false}) {
    if (!_identifier.hasMatch(id)) {
      throw const FormatException(
        'Source snapshot IDs must be lower snake case.',
      );
    }
    final directory = refresh ? 'index-refresh' : 'index';
    return '.devkit/registry/$directory/$id.json';
  }

  static Map<String, Object?> _decode(List<int> bytes) {
    if (bytes.length > maxProjectDocumentBytes) throw _invalid;
    try {
      final record = jsonDecode(utf8.decode(bytes));
      if (record is! Map<String, Object?> ||
          !_fields.every(record.containsKey)) {
        throw _invalid;
      }
      final version = record['schema_version'];
      if (version is! int ||
          !const {1, 2}.contains(version) ||
          record.length != _fields.length + version) {
        throw _invalid;
      }
      if (version == 2) {
        record['git'] = validateGitProvenance(record['git'], _invalid);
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

  static Map<String, Object?> _decodeRefresh(List<int> bytes) {
    if (bytes.length > maxProjectDocumentBytes) throw _invalidRefresh;
    try {
      final record = jsonDecode(utf8.decode(bytes));
      if (record is! Map<String, Object?> ||
          record.length != 5 ||
          record['schema_version'] is! int ||
          record['schema_version'] != 1) {
        throw _invalidRefresh;
      }
      final base = record['base_snapshot'];
      if (base is! Map<String, Object?> ||
          base.length != 3 ||
          base['id'] is! String ||
          !_identifier.hasMatch(base['id'] as String) ||
          base['sha256'] is! String ||
          !_digest.hasMatch(base['sha256'] as String)) {
        throw _invalidRefresh;
      }
      for (final head in [base['head'], record['head']]) {
        validateGitProvenance({
          'status': 'clean',
          'head': head,
        }, _invalidRefresh);
      }
      final roots = _paths(record['roots']);
      final files = _rows(record['paths']);
      final paths = _paths([for (final file in files) file['path']]);
      final limits = SourceFingerprints.inventoryLimits;
      if (roots.isEmpty ||
          files.length > limits['max_files']! ||
          paths.any(
            (path) =>
                !path.endsWith('.dart') ||
                !roots.any((root) => path.startsWith('$root/')),
          )) {
        throw _invalidRefresh;
      }
      for (final file in files) {
        final hash = file['sha256'];
        final size = file['bytes'];
        if (file.length != 4 ||
            hash is! String ||
            !_digest.hasMatch(hash) ||
            size is! int ||
            size < 0 ||
            size > limits['max_bytes_per_file']! ||
            !const {'observed', 'carried'}.contains(file['evidence'])) {
          throw _invalidRefresh;
        }
      }
      return record;
    } on FormatException {
      throw _invalidRefresh;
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
