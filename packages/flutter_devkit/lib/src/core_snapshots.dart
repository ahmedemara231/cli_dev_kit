import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'analyzer_inputs.dart';
import 'api_widget_roles.dart';
import 'core_bindings.dart';
import 'dependency_graph.dart';
import 'git_provenance.dart';
import 'project.dart';
import 'project_inspection.dart';
import 'role_methods.dart';
import 'source_baseline_reference.dart';

/// Prepares and compares immutable snapshots of core contracts and graphs.
final class CoreSnapshots {
  CoreSnapshots(this.project);

  final Project project;

  static const _directory = '.devkit/registry/core';
  static final _identifier = RegExp(
    r'^(?:[a-z][a-z0-9]*(?:_[a-z0-9]+)*|[0-9a-f]{64})$',
  );

  Map<String, String> create(
    String id,
    Map<String, Object?> report, {
    bool includeGraph = false,
    Map<String, Object?>? git,
    Map<String, Object?>? sourceBaseline,
    Map<String, Object?>? analyzerInputs,
  }) {
    final path = _path(id);
    final graphGit = includeGraph && git != null ? _graphGit(git) : null;
    final contractReport = {...report}
      ..remove('library_units')
      ..remove('conditional_directives')
      ..remove('source_baseline')
      ..remove('analyzer_inputs');
    if (includeGraph && report.containsKey('conditional_directives')) {
      contractReport['conditional_directives'] =
          DependencyGraph.conditionalDeclarations(
            report,
            _strings(report['roots'], 'roots'),
          );
    }
    if (sourceBaseline != null) {
      contractReport['source_baseline'] = validateSourceBaselineReference(
        sourceBaseline,
        git: graphGit,
        invalid: _invalidSourceBaseline,
      );
    }
    if (analyzerInputs != null) {
      contractReport['analyzer_inputs'] = AnalyzerInputs.validate(
        analyzerInputs,
      );
    }
    final snapshot = {
      'schema_version': includeGraph ? 2 : 1,
      'report': contractReport,
      if (includeGraph)
        'graph': {
          'library_units': _graphUnits(report['library_units']),
          if (graphGit != null) 'git': graphGit,
        },
    };
    late final String contents;
    try {
      contents = '${const JsonEncoder.withIndent('  ').convert(snapshot)}\n';
    } on JsonUnsupportedObjectError {
      throw const FormatException(
        'Core snapshot data must be JSON compatible.',
      );
    }
    _decode(utf8.encode(contents), id);
    return {path: contents};
  }

  /// Reads a captured graph and optionally compares an observed Git revision.
  Map<String, Object?> graph(
    String id, {
    ({String status, String? head})? currentGit,
    bool includeLibraryUnits = false,
  }) {
    final snapshot = _read(id);
    final graph = snapshot.graph;
    final available =
        graph != null && snapshot.findings.isEmpty && snapshot.roots.isNotEmpty;
    return {
      'snapshot': snapshot.provenance(id),
      'status': graph == null
          ? 'unavailable'
          : available
          ? 'available'
          : 'partial',
      if (graph != null) ...graph,
      if (snapshot.analyzerInputs != null)
        'analyzer_inputs': snapshot.analyzerInputs,
      if (includeLibraryUnits && snapshot.libraryUnits != null)
        'library_units': snapshot.libraryUnits,
      if (graph == null) 'conditional_evidence': 'unavailable',
      if (currentGit != null)
        'git_comparison': _compareGraphGit(snapshot.git, currentGit),
    };
  }

  /// Looks up compact declarations backed by the captured resolved graph.
  Map<String, Object?> lookup(String id, String query, {String? kind}) {
    final snapshot = _readForInspection(id);
    return ProjectInspection.lookup(
      snapshot.capturedDeclarations(),
      query,
      kind: kind,
      snapshot: snapshot.provenance(id),
    );
  }

  /// Looks up a single resolved file using recorded source membership.
  Map<String, Object?> file(String id, String path) {
    final snapshot = _readForInspection(id);
    return ProjectInspection.file(
      snapshot.capturedDeclarations(source: path),
      path,
      snapshot: snapshot.provenance(id),
    );
  }

  _Snapshot _readForInspection(String id) {
    try {
      return _read(id);
    } on FormatException {
      throw const FormatException(
        'Expected an existing, valid core snapshot with an exact ID.',
      );
    } on StackOverflowError {
      throw const FormatException('Core snapshot is nested too deeply.');
    } on FileSystemException {
      throw const FileSystemException('Could not read the core snapshot.');
    }
  }

  List<String> list() {
    final directory = Directory(project.resolve(_directory));
    if (!directory.existsSync()) return [];
    return [
      for (final file in directory.listSync(followLinks: false))
        if (file is File && p.extension(file.path) == '.json')
          if (p.basenameWithoutExtension(file.path) case final id
              when _identifier.hasMatch(id))
            id,
    ]..sort();
  }

  Map<String, Object?> diff(
    String before,
    String after, {
    bool includeGraph = false,
  }) {
    final earlier = _read(before);
    final later = _read(after);
    final symbols = _compare(
      earlier.symbols,
      later.symbols,
      ignoredFields: const {'line'},
    );
    final roles = _compare(earlier.roles, later.roles);
    final modifiedSymbols = {
      ...symbols.added,
      ...symbols.removed,
      ...symbols.changed.keys,
    };
    final hasFindings =
        earlier.findings.isNotEmpty || later.findings.isNotEmpty;
    final changedRoles = {
      ...roles.added,
      ...roles.removed,
      ...roles.changed.keys,
      for (final snapshot in [earlier, later])
        for (final entry in snapshot.roles.entries)
          if ((entry.value['candidates'] as List).any(modifiedSymbols.contains))
            entry.key,
    };
    return {
      'before': {'id': before, 'sha256': earlier.sha256},
      'after': {'id': after, 'sha256': later.sha256},
      'symbols': symbols.toJson(),
      'roles': roles.toJson(),
      'affected_roles': changedRoles.toList()..sort(),
      'generator_impact': _consumerImpact(
        earlier.bindings,
        later.bindings,
        hasFindings: hasFindings,
        affected: (bindings) => bindings.values.any(
          (binding) => changedRoles.contains(binding['role']),
        ),
        key: 'affected_generators',
        scope: 'declared_generator_role_bindings',
      ),
      'api_widget_impact': _consumerImpact(
        earlier.widgetSlots,
        later.widgetSlots,
        hasFindings: hasFindings,
        affected: changedRoles.contains,
        key: 'affected_slots',
        scope: 'declared_api_widget_roles',
      ),
      'roots_changed': !_same('roots', earlier.roots, later.roots),
      'finding_counts': {
        'before': earlier.findings.length,
        'after': later.findings.length,
      },
      if (includeGraph) 'graph': _compareGraphs(earlier, later),
      'limitations': [
        'Comparison covers captured declarations and role mappings.',
        'Removed IDs can reflect analysis gaps, root changes, or a declaration move.',
        'Usage impact and source compatibility require separate evidence.',
        'API widget impact covers declared defaults only. Per-command overrides and actual generated files are not captured.',
        ...{...earlier.limitations, ...later.limitations},
      ],
    };
  }

  _Snapshot _read(String id) {
    final path = project.resolve(_path(id));
    final file = File(path);
    if (!file.existsSync()) {
      throw FormatException('Core snapshot does not exist: $id.');
    }
    final input = file.openSync();
    try {
      final bytes = input.readSync(maxProjectDocumentBytes + 1);
      if (bytes.length <= maxProjectDocumentBytes &&
          input.lengthSync() != bytes.length) {
        throw const FormatException('Core snapshot changed during inspection.');
      }
      return _decode(bytes, id);
    } finally {
      input.closeSync();
    }
  }

  String _path(String id) {
    if (!_identifier.hasMatch(id)) {
      throw const FormatException(
        'Core snapshot IDs must be lower snake case or 64 lowercase hex digits.',
      );
    }
    final path = '$_directory/$id.json';
    validateRelativePath(path);
    return path;
  }
}

Map<String, Object?> _compareGraphs(_Snapshot before, _Snapshot after) {
  final earlier = before.graph;
  final later = after.graph;
  final earlierRoots = earlier?['roots'] as List<String>?;
  final laterRoots = later?['roots'] as List<String>?;
  final hasGraphs = earlier != null && later != null;
  final comparable =
      hasGraphs &&
      earlierRoots?.isNotEmpty == true &&
      _same('roots', earlierRoots, laterRoots) &&
      before.findings.isEmpty &&
      after.findings.isEmpty;
  return {
    'status': !hasGraphs
        ? 'unavailable'
        : comparable
        ? 'available'
        : 'partial',
    'before_roots': earlierRoots,
    'after_roots': laterRoots,
    'conditional_directives': _compareConditionalDirectives(
      earlier,
      later,
      comparable: comparable,
    ),
    if (earlier != null && later != null) ...{
      'nodes': _compareNodes(earlier, later),
      for (final field in [
        'edges',
        'export_edges',
        'outside_scope',
        'outside_scope_exports',
      ])
        field: _compareEdges(
          _rows(earlier[field], field),
          _rows(later[field], field),
        ),
    },
    'limitations': [
      'Deltas compare captured graph evidence. Coverage can differ with configured roots or analysis findings.',
      'Edges that move between indexed and outside-scope evidence appear in both categories.',
      'A removed node or edge does not establish a source deletion or a runtime change.',
    ],
  };
}

Map<String, Object?> _compareConditionalDirectives(
  _Row? before,
  _Row? after, {
  required bool comparable,
}) {
  final beforeEvidence = before?['conditional_evidence'] ?? 'unavailable';
  final afterEvidence = after?['conditional_evidence'] ?? 'unavailable';
  final captured = beforeEvidence == 'captured' && afterEvidence == 'captured';
  final report = <String, Object?>{
    'status': !captured
        ? 'unavailable'
        : comparable
        ? 'available'
        : 'partial',
    'before_evidence': beforeEvidence,
    'after_evidence': afterEvidence,
    'limitations': [
      'Shape comparison ignores line movement and retains the order of alternatives.',
      'Comparison literals stay private. A literal-only edit leaves the recorded shape unchanged.',
    ],
  };
  if (captured) {
    final earlier = _rows(
      before!['conditional_directives'],
      'conditional_directives',
    );
    final later = _rows(
      after!['conditional_directives'],
      'conditional_directives',
    );
    report['added'] = _unmatchedDirectives(later, earlier);
    report['removed'] = _unmatchedDirectives(earlier, later);
  }
  return report;
}

List<_Row> _unmatchedDirectives(List<_Row> observed, List<_Row> reference) {
  String shape(_Row row) => jsonEncode([
    row['source'],
    row['kind'],
    row['default_target'],
    row['alternatives'],
  ]);

  final counts = <String, int>{};
  for (final row in reference) {
    counts.update(shape(row), (count) => count + 1, ifAbsent: () => 1);
  }
  final unmatched = <_Row>[];
  for (final row in observed) {
    final key = shape(row);
    final count = counts[key] ?? 0;
    if (count == 0) {
      unmatched.add(row);
    } else {
      counts[key] = count - 1;
    }
  }
  return unmatched;
}

Map<String, Object?> _compareNodes(
  Map<String, Object?> before,
  Map<String, Object?> after,
) {
  final earlier = _indexRows(before['nodes'], 'id', 'nodes');
  final later = _indexRows(after['nodes'], 'id', 'nodes');
  final changed = <Map<String, Object?>>[];
  for (final id in earlier.keys.where(later.containsKey)) {
    final oldSources = (earlier[id]!['sources'] as List<String>).toSet();
    final newSources = (later[id]!['sources'] as List<String>).toSet();
    final added = newSources.difference(oldSources);
    final removed = oldSources.difference(newSources);
    if (added.isNotEmpty || removed.isNotEmpty) {
      changed.add({
        'id': id,
        'added_sources': added.toList()..sort(),
        'removed_sources': removed.toList()..sort(),
      });
    }
  }
  return {
    'added': [
      for (final entry in later.entries)
        if (!earlier.containsKey(entry.key)) entry.value,
    ],
    'removed': [
      for (final entry in earlier.entries)
        if (!later.containsKey(entry.key)) entry.value,
    ],
    'changed': changed,
  };
}

Map<String, Object?> _compareEdges(List<_Row> before, List<_Row> after) {
  (String, String) identity(_Row row) =>
      (row['from'] as String, row['to'] as String);
  final earlier = before.map(identity).toSet();
  final later = after.map(identity).toSet();
  return {
    'added': [
      for (final row in after)
        if (!earlier.contains(identity(row))) row,
    ],
    'removed': [
      for (final row in before)
        if (!later.contains(identity(row))) row,
    ],
  };
}

/// Compare captured consumer declarations, never the current profile. A
/// missing historical map cannot establish that a consumer was added.
Map<String, Object?> _consumerImpact<T>(
  Map<String, T>? first,
  Map<String, T>? last, {
  required bool hasFindings,
  required bool Function(T) affected,
  required String key,
  required String scope,
}) {
  final both = first != null && last != null;
  final consumers = {
    for (final map in [?first, ?last])
      for (final entry in map.entries)
        if (affected(entry.value)) entry.key,
    if (both)
      for (final name in {...first.keys, ...last.keys})
        if (!_same('bindings', first[name], last[name])) name,
  };
  return {
    'status': first == null && last == null
        ? 'unavailable'
        : both && !hasFindings
        ? 'available'
        : 'partial',
    'before_captured': first != null,
    'after_captured': last != null,
    key: consumers.toList()..sort(),
    'scope': scope,
  };
}

typedef _Row = Map<String, Object?>;

final class _Snapshot {
  _Snapshot({
    required this.sha256,
    required this.schemaVersion,
    required this.graph,
    required this.libraryUnits,
    required this.git,
    required this.sourceBaseline,
    required this.analyzerInputs,
    required this.roots,
    required this.symbols,
    required this.roles,
    required this.bindings,
    required this.widgetSlots,
    required this.findings,
    required this.limitations,
  });

  final String sha256;
  final int schemaVersion;
  final Map<String, Object?>? graph;
  final List<_Row>? libraryUnits;
  final Map<String, Object?>? git;
  final Map<String, Object?>? sourceBaseline;
  final Map<String, Object?>? analyzerInputs;
  final List<String> roots;
  final Map<String, _Row> symbols;
  final Map<String, _Row> roles;
  final Map<String, Map<String, Map<String, String>>>? bindings;
  final Map<String, String>? widgetSlots;
  final List<_Row> findings;
  final List<String> limitations;

  _Row provenance(String id) => {
    'id': id,
    'sha256': sha256,
    'schema_version': schemaVersion,
    if (git != null) 'git': git,
    if (sourceBaseline != null) 'source_baseline': sourceBaseline,
  };

  _Row? capturedDeclarations({String? source}) {
    final capturedGraph = graph;
    if (capturedGraph == null) return null;
    final sourcesByLibrary = {
      for (final node in _rows(capturedGraph['nodes'], 'nodes'))
        node['id']: (node['sources'] as List<String>).toSet(),
    };
    for (final symbol in symbols.values) {
      final name = symbol['name'] as String;
      final kind = symbol['kind'];
      final library = symbol['library_uri'];
      final line = symbol['line'];
      final baseName = kind == 'setter' && name.endsWith('=')
          ? name.substring(0, name.length - 1)
          : name;
      final lookupName = kind == 'setter' ? '$baseName=' : baseName;
      if (_publicIdentifier.matchAsPrefix(baseName)?.end != baseName.length ||
          !_declarationKinds.contains(kind) ||
          line is! int ||
          line < 1 ||
          symbol['id'] != '$library#$lookupName' ||
          !(sourcesByLibrary[library]?.contains(symbol['source']) ?? false)) {
        throw const FormatException('Invalid captured declaration metadata.');
      }
    }
    return {
      'roots': capturedGraph['roots'],
      'symbols': symbols.values.toList(),
      if (source != null)
        'library_units': [
          for (final entry in sourcesByLibrary.entries)
            if (entry.value.contains(source))
              {'source': source, 'library_uri': entry.key},
        ],
      'findings': [
        for (final finding in findings)
          {
            'status': _findingStatuses.contains(finding['status'])
                ? finding['status']
                : 'unknown_finding',
          },
      ],
    };
  }
}

final _publicIdentifier = RegExp(r'^[A-Za-z$][A-Za-z0-9_$]*$');
const _declarationKinds = {
  'class',
  'enum',
  'extension',
  'extension_type',
  'function',
  'getter',
  'mixin',
  'setter',
  'top_level_variable',
  'type_alias',
};
const _findingStatuses = {
  'analysis_errors',
  'missing_root',
  'out_of_scope_directive',
  'out_of_scope_library',
  'unresolved',
};
const _invalidSourceBaseline = FormatException(
  'Invalid core snapshot source baseline binding.',
);

_Snapshot _decode(List<int> bytes, String id) {
  if (bytes.length > maxProjectDocumentBytes) {
    throw const FormatException('Core snapshot exceeds its byte limit.');
  }
  late final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw FormatException('Invalid core snapshot JSON: $id.');
  } on StackOverflowError {
    throw FormatException('Core snapshot is nested too deeply: $id.');
  }
  if (decoded is! Map<String, Object?>) {
    throw FormatException('Invalid core snapshot object: $id.');
  }
  final version = decoded['schema_version'];
  if (version is! int || (version != 1 && version != 2)) {
    throw FormatException('Unsupported core snapshot schema: $id.');
  }
  final report = decoded['report'];
  if (report is! Map<String, Object?>) {
    throw FormatException('Core snapshot is missing its report: $id.');
  }

  final symbols = _indexRows(report['symbols'], 'id', 'symbols');
  for (final row in symbols.values) {
    _validateSignature(row);
    for (final key in ['library_uri', 'source']) {
      _nonempty(row[key], 'symbols.$key');
    }
    validateRelativePath(row['source']! as String);
    _strings(row['import_uris'], 'symbols.import_uris');
  }

  final roles = _indexRows(report['roles'], 'role', 'roles');
  for (final row in roles.values) {
    _nonempty(row['symbol'], 'roles.symbol');
    final candidates = _strings(row['candidates'], 'roles.candidates');
    if (candidates.toSet().length != candidates.length ||
        candidates.any((id) => !symbols.containsKey(id))) {
      throw const FormatException('Invalid core snapshot role candidates.');
    }
    final status = row['status'];
    final contract = row['contract_id'];
    final requirements = RoleRequirements(row);
    // Earlier snapshots did not capture export choices. Validate new
    // evidence against the declaration without reinterpreting old captures.
    final ambiguousImport = status == 'ambiguous_import';
    final hasImports =
        row.containsKey('import_candidates') ||
        row.containsKey('selected_import') ||
        ambiguousImport;
    if (hasImports) {
      final symbol = candidates.length == 1 ? symbols[candidates.single] : null;
      final imports = _strings(
        row['import_candidates'],
        'roles.import_candidates',
      );
      if (symbol == null ||
          symbol['name'] != row['symbol'] ||
          imports.length < 2 ||
          imports.toSet().length != imports.length ||
          !_same('import_uris', imports, symbol['import_uris']) ||
          (ambiguousImport
              ? row.containsKey('selected_import')
              : status != 'resolved' ||
                    !imports.contains(row['selected_import']))) {
        throw const FormatException('Invalid core snapshot import choices.');
      }
    }
    const issueKeys = {
      'missing_methods',
      'signature_mismatches',
      'missing_static_fields',
      'static_field_mismatches',
      'variable_type_mismatch',
    };
    if (!requirements.isEmpty) {
      final matches = [for (final id in candidates) symbols[id]!];
      final assessment = requirements.assess(matches);
      if (matches.any((symbol) => symbol['name'] != row['symbol']) ||
          (ambiguousImport ? 'resolved' : status) != assessment.status ||
          issueKeys.any(
            (key) =>
                row.containsKey(key) != assessment.issues.containsKey(key) ||
                !_same(key, row[key], assessment.issues[key]),
          )) {
        throw const FormatException('Invalid core snapshot role evidence.');
      }
    } else if (issueKeys.any(row.containsKey) || status == 'incompatible') {
      throw const FormatException('Unexpected core snapshot role evidence.');
    }
    final validStatus = switch (status) {
      'resolved' => candidates.length == 1 && contract == candidates.single,
      'incompatible' || 'ambiguous_import' => contract == null,
      'not_importable' => candidates.length == 1 && contract == null,
      'ambiguous' => candidates.length > 1 && contract == null,
      'missing' => candidates.isEmpty && contract == null,
      _ => false,
    };
    if (!validStatus) {
      throw const FormatException('Invalid core snapshot role resolution.');
    }
  }

  final roots = _strings(report['roots'], 'roots');
  final findings = _rows(report['findings'], 'findings');
  Map<String, Object?>? graph;
  Map<String, Object?>? git;
  Map<String, Object?>? sourceBaseline;
  List<_Row>? libraryUnits;
  if (version == 2) {
    final graphData = decoded['graph'];
    if (graphData is! Map<String, Object?> ||
        graphData.keys.any((key) => key != 'library_units' && key != 'git')) {
      throw const FormatException('Invalid core snapshot dependency graph.');
    }
    if (graphData.containsKey('git')) git = _graphGit(graphData['git']);
    if (report.containsKey('source_baseline')) {
      if (roots.isEmpty || findings.isNotEmpty) throw _invalidSourceBaseline;
      sourceBaseline = validateSourceBaselineReference(
        report['source_baseline'],
        git: git,
        invalid: _invalidSourceBaseline,
      );
    }
    libraryUnits = _graphUnits(graphData['library_units']);
    final hasDirectives = report.containsKey('conditional_directives');
    graph = {
      ...DependencyGraph.fromInfrastructure({
        'roots': roots,
        'findings': findings,
        'library_units': libraryUnits,
        if (hasDirectives)
          'conditional_directives': report['conditional_directives'],
      }),
      'conditional_evidence': hasDirectives ? 'captured' : 'unavailable',
    };
  } else {
    graph = null;
  }
  Map<String, Object?>? analyzerInputs;
  if (report.containsKey('analyzer_inputs')) {
    if (sourceBaseline == null) {
      throw const FormatException(
        'Core snapshot analyzer input evidence requires a source baseline.',
      );
    }
    analyzerInputs = AnalyzerInputs.validate(report['analyzer_inputs']);
  }
  return _Snapshot(
    sha256: sha256.convert(bytes).toString(),
    schemaVersion: version,
    graph: graph,
    libraryUnits: libraryUnits,
    git: git,
    sourceBaseline: sourceBaseline,
    analyzerInputs: analyzerInputs,
    roots: roots,
    symbols: symbols,
    roles: roles,
    widgetSlots: report.containsKey('api_widget_roles')
        ? apiWidgetSlots(report)
        : null,
    bindings: report.containsKey('generator_role_bindings')
        ? CoreBindings.snapshotBindings(report)
        : null,
    findings: findings,
    limitations: _strings(report['limitations'], 'limitations'),
  );
}

Map<String, Object?> _compareGraphGit(
  Map<String, Object?>? recorded,
  ({String status, String? head}) current,
) {
  final status = switch (current) {
    _ when recorded?['status'] != 'clean' => 'baseline_unavailable',
    (status: 'changed', head: _) => 'current_changed',
    (status: 'unavailable', head: _) ||
    (status: _, head: null) => 'current_unavailable',
    _ when recorded?['head'] != current.head => 'head_changed',
    (status: 'dirty', head: _) => 'worktree_dirty',
    (status: 'clean', head: _) => 'same_revision_clean',
    _ => 'current_unavailable',
  };
  return {
    'status': status,
    'current': {
      'status': current.status,
      if (current.head != null) 'head': current.head,
    },
    'limitations': [
      'The check compares recorded and current Git observations for the project scope.',
      'Ignored files, analyzer inputs and complete graph freshness require separate evidence.',
    ],
  };
}

Map<String, Object?> _graphGit(Object? raw) => validateGitProvenance(
  raw,
  const FormatException('Invalid graph snapshot Git provenance.'),
);

List<_Row> _graphUnits(Object? raw) {
  final rows = _rows(raw, 'graph.library_units');
  const fields = {
    'source',
    'library_uri',
    'library_dependencies',
    'library_exports',
  };
  final seen = <(String, String)>{};
  final normalized = <_Row>[];
  for (final row in rows) {
    if (row.keys.any((key) => !fields.contains(key))) {
      throw const FormatException(
        'Unsupported core snapshot library unit field.',
      );
    }
    final source = _nonempty(row['source'], 'graph.library_units.source');
    final library = _nonempty(
      row['library_uri'],
      'graph.library_units.library_uri',
    );
    if (!seen.add((source, library))) {
      throw const FormatException('Duplicate core snapshot library unit.');
    }
    normalized.add({
      'source': source,
      'library_uri': library,
      for (final key in ['library_dependencies', 'library_exports'])
        key: _strings(row[key], 'graph.library_units.$key').toSet().toList()
          ..sort(),
    });
  }
  return normalized..sort((a, b) {
    final paths = (a['source'] as String).compareTo(b['source'] as String);
    return paths == 0
        ? (a['library_uri'] as String).compareTo(b['library_uri'] as String)
        : paths;
  });
}

void _validateSignature(_Row row) {
  _nonempty(row['name'], 'signature.name');
  _nonempty(row['kind'], 'signature.kind');
  for (final key in [
    'methods',
    'constructors',
    'fields',
    'getters',
    'setters',
  ]) {
    if (!row.containsKey(key)) continue;
    for (final member in _rows(row[key], 'signature.$key')) {
      _validateSignature(member);
    }
  }
  for (final key in ['parameters', 'type_parameters']) {
    if (!row.containsKey(key)) continue;
    for (final parameter in _rows(row[key], 'signature.$key')) {
      _nonempty(parameter['name'], '$key.name');
      if (key == 'parameters') _nonempty(parameter['type'], '$key.type');
    }
  }
}

List<String> _strings(Object? value, String field) {
  if (value is! List) {
    throw FormatException('Expected a core snapshot string list: $field.');
  }
  return [for (final item in value) _nonempty(item, field)];
}

String _nonempty(Object? value, String field) {
  if (value is String && value.trim().isNotEmpty) return value;
  throw FormatException('Expected a core snapshot string: $field.');
}

List<_Row> _rows(Object? value, String field) {
  if (value is! List || value.any((item) => item is! _Row)) {
    throw FormatException('Expected a core snapshot object list: $field.');
  }
  return value.cast<_Row>();
}

Map<String, _Row> _indexRows(Object? value, String key, String field) {
  final index = <String, _Row>{};
  for (final row in _rows(value, field)) {
    final id = _nonempty(row[key], '$field.$key');
    if (index.containsKey(id)) {
      throw FormatException('Duplicate identifier in core snapshot $field.');
    }
    index[id] = row;
  }
  return index;
}

final class _Difference {
  _Difference(this.added, this.removed, this.changed);

  final List<String> added;
  final List<String> removed;
  final Map<String, List<String>> changed;

  Map<String, Object?> toJson() => {
    'added': added,
    'removed': removed,
    'changed': [
      for (final entry in changed.entries)
        {'id': entry.key, 'fields': entry.value},
    ],
  };
}

_Difference _compare(
  Map<String, _Row> before,
  Map<String, _Row> after, {
  Set<String> ignoredFields = const {},
}) {
  final ids = {...before.keys, ...after.keys}.toList()..sort();
  final added = <String>[];
  final removed = <String>[];
  final changed = <String, List<String>>{};
  for (final id in ids) {
    final earlier = before[id];
    final later = after[id];
    if (earlier == null) {
      added.add(id);
    } else if (later == null) {
      removed.add(id);
    } else {
      final keys = {...earlier.keys, ...later.keys}.difference(ignoredFields);
      final fields = [
        for (final key in keys)
          if (earlier.containsKey(key) != later.containsKey(key) ||
              !_same(key, earlier[key], later[key]))
            key,
      ]..sort();
      if (fields.isNotEmpty) changed[id] = fields;
    }
  }
  return _Difference(added, removed, changed);
}

const _unorderedFields = {
  'candidates',
  'constructors',
  'fields',
  'getters',
  'import_uris',
  'import_candidates',
  'interfaces',
  'library_dependencies',
  'methods',
  'missing_methods',
  'missing_static_fields',
  'static_field_mismatches',
  'signature_mismatches',
  'required_methods',
  'roots',
  'setters',
};

bool _same(String key, Object? before, Object? after) =>
    jsonEncode(_canonical(before, key)) == jsonEncode(_canonical(after, key));

Object? _canonical(Object? value, String field) {
  if (value is _Row) {
    return <String, Object?>{
      for (final key in value.keys.toList()..sort())
        key: _canonical(value[key], key),
    };
  }
  if (value is List) {
    final items = [for (final item in value) _canonical(item, '')];
    if (_unorderedFields.contains(field)) {
      items.sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
    }
    return items;
  }
  return value;
}
