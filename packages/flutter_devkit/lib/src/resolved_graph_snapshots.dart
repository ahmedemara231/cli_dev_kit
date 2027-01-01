import 'dart:convert';

import 'analyzer_inputs.dart';
import 'dependency_graph.dart';
import 'git_provenance.dart';
import 'project.dart';
import 'snapshot_reader.dart';
import 'source_baseline_reference.dart';
import 'source_fingerprints.dart';
import 'source_snapshots.dart';

typedef _Row = Map<String, Object?>;

/// Prepares and inspects immutable incrementally resolved graph records.
final class ResolvedGraphSnapshots {
  ResolvedGraphSnapshots(this.project);

  final Project project;

  static final _identifier = RegExp(
    r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*(?![\s\S])',
  );
  static final _digest = RegExp(r'^[a-f0-9]{64}(?![\s\S])');
  static const _invalid = FormatException(
    'Invalid or unavailable resolved graph snapshot.',
  );
  static const _provenanceFields = {
    'refresh',
    'base_snapshot',
    'graph_snapshot',
    'head',
    'roots',
    'selected_paths',
    'removed_paths',
  };

  Map<String, String> create(String id, Map<String, Object?> preview) {
    final path = _path(id);
    if (preview['status'] != 'available' ||
        preview['mode'] != 'resolved_graph_preview') {
      throw _invalid;
    }
    final plan = _row(preview['plan']);
    final proposal = _row(preview['proposal']);
    final graph = _row(proposal['graph']);
    final record = _normalize({
      'schema_version': 1,
      for (final field in _provenanceFields)
        field: field == 'selected_paths' ? preview[field] : plan[field],
      if (preview.containsKey('analyzer_inputs'))
        'analyzer_inputs': preview['analyzer_inputs'],
      'library_units': proposal['library_units'],
      'conditional_directives': graph['conditional_directives'],
    });
    final contents = '${const JsonEncoder.withIndent('  ').convert(record)}\n';
    if (utf8.encode(contents).length > maxProjectDocumentBytes) throw _invalid;
    return {path: contents};
  }

  Map<String, Object?> inspect(String id, {bool includeLibraryUnits = false}) {
    final result = readSnapshotRecord(project, _path(id), _decode, _invalid);
    final record = result.record;
    final units = _rows(record['library_units']);
    final graph = DependencyGraph.fromInfrastructure({
      'roots': record['roots'],
      'findings': const <_Row>[],
      'library_units': units,
      'conditional_directives': record['conditional_directives'],
    });
    return {
      'status': 'available',
      'snapshot': {
        'id': id,
        'schema_version': record['schema_version'],
        'sha256': result.sha256,
      },
      for (final field in _provenanceFields) field: record[field],
      if (record.containsKey('analyzer_inputs'))
        'analyzer_inputs': record['analyzer_inputs'],
      'graph': graph,
      if (includeLibraryUnits) 'library_units': units,
      'unit_evidence': [
        for (final row in units)
          {
            'source': row['source'],
            'library_uri': row['library_uri'],
            'evidence': row['evidence'],
          },
      ],
    };
  }

  /// Checks a saved graph against a candidate baseline for another refresh.
  Map<String, Object?> compareBaseline(
    String id,
    String baselineId, {
    bool includeLibraryUnits = false,
  }) {
    final recorded = inspect(id, includeLibraryUnits: includeLibraryUnits);
    final reference = _row(recorded['refresh']);
    final snapshots = SourceSnapshots(project);
    final refresh = _readEvidence(
      () => snapshots.inspectRefresh(reference['id'] as String),
    );
    final baseline = _readEvidence(() => snapshots.inspect(baselineId));
    final candidate = baseline?['snapshot'] as _Row?;
    final candidateGit = candidate?['git'] as _Row?;
    final compared = <String, Object?>{
      'status': refresh == null || baseline == null
          ? 'unavailable'
          : 'incompatible',
      if (candidate != null) 'candidate': candidate,
      'limitations': [
        'The comparison uses saved source fingerprints, graph membership and Git provenance.',
        'Live source, current configuration and analyzer inputs have separate verification requirements.',
      ],
    };
    final reasons = [
      if (refresh == null) 'source_refresh_unavailable',
      if (baseline == null) 'candidate_baseline_unavailable',
    ];
    Map<String, Object?> result() => {
      ...recorded,
      'status': compared['status'] == 'compatible' ? 'available' : 'partial',
      'baseline_comparison': {...compared, 'blocked_reasons': reasons},
    };
    if (refresh == null || baseline == null) return result();

    final observedReference = _row(refresh['refresh']);
    if (observedReference['sha256'] != reference['sha256']) {
      compared['status'] = 'unavailable';
      reasons.add('source_refresh_digest_mismatch');
    }
    final recordedBase = _row(recorded['base_snapshot']);
    final refreshBase = _row(refresh['base_snapshot']);
    if (refresh['head'] != recorded['head'] ||
        !_sameRoots(refresh['roots'], recorded['roots']) ||
        recordedBase.entries.any(
          (entry) => refreshBase[entry.key] != entry.value,
        )) {
      reasons.add('source_refresh_reference_mismatch');
    }
    if (candidateGit?['status'] != 'clean' ||
        candidateGit?['head'] != recorded['head']) {
      reasons.add('baseline_revision_mismatch');
    }
    if (!_sameRoots(baseline['roots'], recorded['roots'])) {
      reasons.add('baseline_scope_mismatch');
    }
    if (!const {'clean', 'available'}.contains(baseline['status'])) {
      reasons.add('baseline_fingerprints_incomplete');
    }
    if (reasons.isNotEmpty) return result();

    final expected = _fingerprints(refresh);
    final actual = _fingerprints(baseline);
    final graphSources = {
      for (final unit in _rows(recorded['unit_evidence']))
        unit['source'] as String,
    };
    if (graphSources.length != expected.length ||
        !graphSources.containsAll(expected.keys)) {
      reasons.add('saved_graph_membership_mismatch');
      return result();
    }
    final missing = [
      for (final path in expected.keys)
        if (!actual.containsKey(path)) path,
    ];
    final unexpected = [
      for (final path in actual.keys)
        if (!expected.containsKey(path)) path,
    ];
    final changed = [
      for (final path in actual.keys)
        if (expected.containsKey(path) && actual[path] != expected[path]) path,
    ];
    if (missing.isNotEmpty || unexpected.isNotEmpty) {
      reasons.add('baseline_membership_mismatch');
    }
    if (changed.isNotEmpty) reasons.add('baseline_fingerprint_mismatch');
    compared.addAll({
      if (reasons.isEmpty) 'status': 'compatible',
      'missing_paths': missing,
      'unexpected_paths': unexpected,
      'changed_paths': changed,
    });
    return result();
  }

  static _Row? _readEvidence(_Row Function() load) {
    try {
      return load();
    } on FormatException {
      return null;
    } on StackOverflowError {
      return null;
    }
  }

  static bool _sameRoots(Object? left, Object? right) {
    final roots = _strings(left);
    final other = _strings(right);
    return roots.length == other.length &&
        roots.indexed.every((entry) => entry.$2 == other[entry.$1]);
  }

  static Map<String, (String, int)> _fingerprints(_Row report) => {
    for (final path in _rows(report['paths']))
      path['path'] as String: (path['sha256'] as String, path['bytes'] as int),
  };

  static String _path(String id) {
    if (!_identifier.hasMatch(id)) {
      throw const FormatException(
        'Resolved graph snapshot IDs must be lower snake case.',
      );
    }
    return _relativePath('.devkit/registry/index-resolved/$id.json');
  }

  static _Row _decode(List<int> bytes) {
    try {
      return _normalize(jsonDecode(utf8.decode(bytes)));
    } on StackOverflowError {
      throw _invalid;
    }
  }

  static _Row _normalize(Object? value) {
    final record = _row(value);
    final hasAnalyzerInputs = record.containsKey('analyzer_inputs');
    _row(record, {
      'schema_version',
      ..._provenanceFields,
      if (hasAnalyzerInputs) 'analyzer_inputs',
      'library_units',
      'conditional_directives',
    });
    if (record['schema_version'] is! int || record['schema_version'] != 1) {
      throw _invalid;
    }
    final refresh = _row(record['refresh'], {'id', 'schema_version', 'sha256'});
    final refreshId = _referenceId(refresh);
    if (refresh['schema_version'] is! int || refresh['schema_version'] != 1) {
      throw _invalid;
    }
    final rawBase = _row(record['base_snapshot'], {'id', 'sha256', 'head'});
    final baseHead = _head(rawBase['head']);
    final base = {
      'id': _referenceId(rawBase),
      'sha256': rawBase['sha256'],
      'head': baseHead,
    };
    final graph = _graphReference(record['graph_snapshot'], base);
    if (hasAnalyzerInputs &&
        !graph.containsKey('source_baseline') &&
        graph['kind'] != 'resolved_refresh') {
      throw _invalid;
    }
    final head = _head(record['head']);
    if (baseHead.length != head.length) throw _invalid;

    final roots = _paths(record['roots']);
    final selected = _paths(record['selected_paths'], roots: roots);
    final removed = _paths(record['removed_paths'], roots: roots);
    final units = _units(record['library_units'], roots, selected.toSet());
    final activeSources = {for (final unit in units) unit['source']};
    final maxFiles = SourceFingerprints.inventoryLimits['max_files']!;
    if (roots.isEmpty ||
        !activeSources.containsAll(selected) ||
        removed.any(activeSources.contains) ||
        (head == baseHead && (selected.isNotEmpty || removed.isNotEmpty)) ||
        activeSources.length > maxFiles ||
        removed.length > maxFiles) {
      throw _invalid;
    }
    final directives = _directives(
      record['conditional_directives'],
      roots,
      activeSources,
    );
    return {
      'schema_version': 1,
      'refresh': {
        'id': refreshId,
        'schema_version': 1,
        'sha256': refresh['sha256'],
      },
      'base_snapshot': base,
      'graph_snapshot': graph,
      if (hasAnalyzerInputs)
        'analyzer_inputs': _analyzerInputs(record['analyzer_inputs']),
      'head': head,
      'roots': roots,
      'selected_paths': selected,
      'removed_paths': removed,
      'library_units': units,
      'conditional_directives': directives,
    };
  }

  static _Row _analyzerInputs(Object? value) {
    try {
      return AnalyzerInputs.validate(value);
    } on FormatException {
      throw _invalid;
    }
  }

  static _Row _graphReference(Object? value, _Row base) {
    final graph = _row(value);
    final version = graph['schema_version'];
    if (version is! int) throw _invalid;
    if (version == 1) {
      _row(graph, {'id', 'sha256', 'schema_version', 'kind', 'head'});
      final id = _referenceId(graph);
      _path(id);
      final head = _head(graph['head']);
      if (graph['kind'] != 'resolved_refresh' || head != base['head']) {
        throw _invalid;
      }
      return {
        'id': id,
        'schema_version': 1,
        'sha256': graph['sha256'],
        'kind': 'resolved_refresh',
        'head': head,
      };
    }
    if (version != 2) throw _invalid;
    final hasBinding = graph.containsKey('source_baseline');
    _row(graph, {
      'id',
      'schema_version',
      'sha256',
      'git',
      if (hasBinding) 'source_baseline',
    });
    final id = _referenceId(graph, allowDigestId: true);
    final git = validateGitProvenance(graph['git'], _invalid);
    if (git['status'] != 'clean' || git['head'] != base['head']) throw _invalid;
    final binding = hasBinding
        ? validateSourceBaselineReference(
            graph['source_baseline'],
            git: git,
            invalid: _invalid,
          )
        : null;
    if (binding != null &&
        binding.entries.any((entry) => entry.value != base[entry.key])) {
      throw _invalid;
    }
    return {
      'id': id,
      'schema_version': 2,
      'sha256': graph['sha256'],
      'git': git,
      if (binding != null) 'source_baseline': binding,
    };
  }

  static List<_Row> _units(
    Object? value,
    List<String> roots,
    Set<String> selected,
  ) {
    final raw = _rows(value);
    if (raw.length >
        SourceFingerprints.inventoryLimits['max_traversal_entries']!) {
      throw _invalid;
    }
    final seen = <(String, String)>{};
    final units = <_Row>[];
    for (final value in raw) {
      final row = _row(value, {
        'source',
        'library_uri',
        'library_dependencies',
        'library_exports',
        'evidence',
      });
      final source = _source(row['source'], roots);
      final library = scopedLibraryIdentity(row['library_uri']);
      final evidence = selected.contains(source) ? 'resolved' : 'carried';
      if (row['evidence'] != evidence || !seen.add((source, library))) {
        throw _invalid;
      }
      units.add({
        'source': source,
        'library_uri': library,
        for (final field in ['library_dependencies', 'library_exports'])
          field: _strings(
            row[field],
          ).map(scopedLibraryIdentity).toSet().toList()..sort(),
        'evidence': evidence,
      });
    }
    return units..sort((a, b) {
      final source = (a['source'] as String).compareTo(b['source'] as String);
      return source == 0
          ? (a['library_uri'] as String).compareTo(b['library_uri'] as String)
          : source;
    });
  }

  static List<_Row> _directives(
    Object? value,
    List<String> roots,
    Set<Object?> activeSources,
  ) {
    final rows = _rows(value);
    for (final value in rows) {
      final row = _row(value, {
        'source',
        'line',
        'kind',
        'default_target',
        'alternatives',
        'evidence',
      });
      if (row['evidence'] != 'declared' ||
          !activeSources.contains(row['source'])) {
        throw _invalid;
      }
      for (final alternative in _rows(row['alternatives'])) {
        _row(alternative, {'condition', 'target', 'has_comparison'});
      }
    }
    return DependencyGraph.conditionalDeclarations({
      'conditional_directives': rows,
    }, roots);
  }

  static String _referenceId(_Row row, {bool allowDigestId = false}) {
    final id = row['id'];
    final digest = row['sha256'];
    if (id is! String ||
        (!_identifier.hasMatch(id) &&
            !(allowDigestId && _digest.hasMatch(id))) ||
        digest is! String ||
        !_digest.hasMatch(digest)) {
      throw _invalid;
    }
    return id;
  }

  static String _head(Object? value) {
    final git = validateGitProvenance({
      'status': 'clean',
      'head': value,
    }, _invalid);
    return git['head'] as String;
  }

  static List<String> _paths(Object? value, {List<String>? roots}) {
    final paths = _strings(value);
    if (paths.length >
            SourceFingerprints.inventoryLimits['max_traversal_entries']! ||
        paths.toSet().length != paths.length) {
      throw _invalid;
    }
    for (final path in paths) {
      if (roots == null) {
        _relativePath(path);
      } else {
        _source(path, roots);
      }
    }
    return paths.toList()..sort();
  }

  static String _source(Object? value, List<String> roots) {
    final path = _relativePath(value);
    if (!path.endsWith('.dart') ||
        !roots.any((root) => path.startsWith('$root/'))) {
      throw _invalid;
    }
    return path;
  }

  static String _relativePath(Object? value) {
    if (value is! String) throw _invalid;
    try {
      validateRelativePath(value);
      return value;
    } on FormatException {
      throw _invalid;
    }
  }

  static _Row _row(Object? value, [Set<String>? fields]) {
    if (value is! _Row ||
        (fields != null &&
            (value.length != fields.length ||
                !fields.every(value.containsKey)))) {
      throw _invalid;
    }
    return value;
  }

  static List<_Row> _rows(Object? value) {
    if (value is! List || value.any((row) => row is! _Row)) throw _invalid;
    return value.cast<_Row>();
  }

  static List<String> _strings(Object? value) {
    if (value is! List || value.any((item) => item is! String)) throw _invalid;
    return value.cast<String>();
  }
}
