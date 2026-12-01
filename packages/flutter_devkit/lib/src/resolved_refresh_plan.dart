import 'dart:io';

import 'core_snapshots.dart';
import 'dependency_graph.dart';
import 'dependency_impact.dart';
import 'infrastructure.dart';
import 'maintenance.dart';
import 'project.dart';
import 'project_inspection.dart';
import 'resolved_graph_snapshots.dart';
import 'source_fingerprints.dart';
import 'source_snapshots.dart';

typedef _Row = Map<String, Object?>;
typedef _PlanEvidence = ({_Row report, Map<String, _Row> paths, _Row graph});

/// Plans scoped reanalysis from immutable historical index evidence.
final class ResolvedRefreshPlan {
  static Map<String, Object?> build(
    Project project,
    String refreshId,
    String graphId, {
    bool useResolvedBase = false,
  }) => _build(
    project,
    refreshId,
    graphId,
    useResolvedBase: useResolvedBase,
  ).report;

  static Future<Map<String, Object?>> reanalyze(
    Project project,
    String refreshId,
    String graphId,
    Map<String, dynamic> Function() loadConfig, {
    bool previewGraph = false,
    bool includeUnits = false,
    bool useResolvedBase = false,
  }) async {
    final evidence = _build(
      project,
      refreshId,
      graphId,
      includeLibraryUnits: previewGraph,
      useResolvedBase: useResolvedBase,
    );
    final plan = evidence.report;
    final result = <String, Object?>{
      'status': 'partial',
      'mode': previewGraph ? 'resolved_graph_preview' : 'resolved_reanalysis',
      'plan': plan,
      'selected_paths': const <String>[],
      'limitations': [
        'Analysis describes selected current source paths. Dependencies needed by the resolver may also be read.',
        if (previewGraph)
          'The preview checks scoped source bytes and carries unselected units from the exact base snapshot. Ignored analyzer inputs require separate evidence.'
        else ...[
          'Unselected files and ignored analyzer inputs have separate coverage requirements.',
          'Producing a merged resolved graph requires a separate step.',
        ],
      ],
    };
    if (plan['status'] != 'available') {
      return {
        ...result,
        'blocked_reasons': ['refresh_plan_incomplete'],
      };
    }

    final roots = (plan['roots'] as List).cast<String>();
    final selected = _analysisPaths(plan);
    final checked = previewGraph ? evidence.paths.keys.toSet() : selected;
    final removed = (plan['removed_paths'] as List).cast<String>();
    final maintenance = MaintenanceService(project);
    final fingerprints = SourceFingerprints(project);
    result['selected_paths'] = selected.toList()..sort();

    final config = matchingConfig(loadConfig, roots);
    if (config == null) {
      return {
        ...result,
        'blocked_reasons': ['current_scope_mismatch'],
      };
    }
    final before = await maintenance.graphRevision();
    if (before.status != 'clean' || before.head != plan['head']) {
      return {
        ...result,
        'blocked_reasons': ['current_revision_mismatch'],
      };
    }
    final initialMismatches = _fingerprintMismatches(
      fingerprints,
      checked,
      removed,
      evidence.paths,
    );
    if (initialMismatches.isNotEmpty) {
      return {
        ...result,
        'blocked_reasons': ['source_fingerprint_mismatch'],
        'fingerprint_mismatches': initialMismatches,
      };
    }

    final _Row discovery;
    try {
      discovery = await InfrastructureService(
        project,
        config,
      ).discoverFiles(selected);
    } on FileSystemException {
      return {
        ...result,
        'blocked_reasons': ['scoped_analysis_unavailable'],
      };
    } on FormatException {
      return {
        ...result,
        'blocked_reasons': ['scoped_analysis_unavailable'],
      };
    }
    final finalMismatches = _fingerprintMismatches(
      fingerprints,
      checked,
      removed,
      evidence.paths,
    );
    final after = await maintenance.graphRevision();
    final drift = [
      if (after != before) 'current_revision_changed',
      if (matchingConfig(loadConfig, roots) == null) 'current_scope_changed',
      if (finalMismatches.isNotEmpty) 'source_fingerprint_changed',
    ];
    if (drift.isNotEmpty) {
      return {
        ...result,
        'blocked_reasons': drift,
        'fingerprint_mismatches': finalMismatches,
      };
    }

    final resolved = {
      for (final row in (discovery['library_units'] as List).cast<_Row>())
        row['source'] as String,
    };
    final summary = ProjectInspection.summarize(discovery);
    final counts = {...summary['counts'] as Map<String, int>}..remove('roles');
    final complete =
        summary['status'] == 'available' && resolved.containsAll(selected);
    final analyzed = <String, Object?>{
      ...result,
      'status': complete ? 'available' : 'partial',
      'blocked_reasons': [if (!complete) 'scoped_analysis_partial'],
      'analysis': {
        'resolved_paths': resolved.toList()..sort(),
        'counts': counts,
        'finding_counts': summary['finding_counts'],
      },
    };
    if (!previewGraph || !complete) return analyzed;
    return {
      ...analyzed,
      ..._graphPreview(evidence, discovery, {
        ...selected,
        ...removed,
      }, includeUnits: includeUnits),
    };
  }

  static _Row _graphPreview(
    _PlanEvidence evidence,
    _Row discovery,
    Set<String> replaced, {
    required bool includeUnits,
  }) {
    final baseGraph = evidence.graph;
    ({_Row row, String source, String library, String evidence}) unit(
      _Row row,
      String origin,
    ) => (
      row: row,
      source: row['source'] as String,
      library: scopedLibraryIdentity(row['library_uri']),
      evidence: origin,
    );
    final units = [
      for (final row in (baseGraph['library_units'] as List).cast<_Row>())
        if (!replaced.contains(row['source'])) unit(row, 'carried'),
      for (final row in (discovery['library_units'] as List).cast<_Row>())
        unit(row, 'resolved'),
    ];
    if (baseGraph['conditional_evidence'] != 'captured' &&
        units.any((entry) => entry.evidence == 'carried')) {
      return {
        'status': 'partial',
        'blocked_reasons': ['base_conditional_evidence_unavailable'],
      };
    }
    final identities = {
      for (final entry in units) (entry.source, entry.library),
    };
    if (identities.length != units.length) {
      return {
        'status': 'partial',
        'blocked_reasons': ['proposed_duplicate_unit_identity'],
      };
    }
    final sources = {for (final entry in units) entry.source};
    if (sources.length != evidence.paths.length ||
        !sources.containsAll(evidence.paths.keys)) {
      return {
        'status': 'partial',
        'blocked_reasons': ['proposed_membership_mismatch'],
      };
    }
    final directives = [
      for (final row
          in (baseGraph['conditional_directives'] as List).cast<_Row>())
        if (!replaced.contains(row['source'])) row,
      ...(discovery['conditional_directives'] as List).cast<_Row>(),
    ];
    if (directives.any((row) => !sources.contains(row['source']))) {
      return {
        'status': 'partial',
        'blocked_reasons': ['proposed_directive_membership_mismatch'],
      };
    }

    units.sort((a, b) {
      final source = a.source.compareTo(b.source);
      return source == 0 ? a.library.compareTo(b.library) : source;
    });
    final graph = DependencyGraph.fromInfrastructure({
      'roots': discovery['roots'],
      'findings': discovery['findings'],
      'library_units': [for (final entry in units) entry.row],
      'conditional_directives': directives,
    });
    return {
      'proposal': {
        'graph': graph,
        if (includeUnits)
          'library_units': [
            for (final entry in units)
              {
                ...entry.row,
                'library_uri': entry.library,
                'evidence': entry.evidence,
              },
          ],
        'unit_evidence': [
          for (final entry in units)
            {
              'source': entry.source,
              'library_uri': entry.library,
              'evidence': entry.evidence,
            },
        ],
      },
    };
  }

  static _PlanEvidence _build(
    Project project,
    String refreshId,
    String graphId, {
    bool includeLibraryUnits = false,
    bool useResolvedBase = false,
  }) {
    final sources = SourceSnapshots(project);
    final refresh = sources.inspectRefresh(refreshId);
    final recordedBase = refresh['base_snapshot'] as _Row;
    final base = sources.inspect(recordedBase['id'] as String);
    final baseSnapshot = base['snapshot'] as _Row;
    final savedGraph = useResolvedBase
        ? ResolvedGraphSnapshots(project).compareBaseline(
            graphId,
            recordedBase['id'] as String,
            includeLibraryUnits: includeLibraryUnits,
          )
        : null;
    final baseCompatibility = savedGraph?['baseline_comparison'] as _Row?;
    final comparedBaseline = baseCompatibility?['candidate'] as _Row?;
    final graph = savedGraph == null
        ? _readGraph(project, graphId, includeLibraryUnits)
        : {
            ...savedGraph['graph'] as _Row,
            'status': 'available',
            'conditional_evidence': 'captured',
            if (includeLibraryUnits)
              'library_units': savedGraph['library_units'],
            'snapshot': {
              ...savedGraph['snapshot'] as _Row,
              'kind': 'resolved_refresh',
              'head': savedGraph['head'],
            },
          };
    final graphSnapshot = graph['snapshot'] as _Row;
    final graphSource = graphSnapshot['source_baseline'] as _Row?;
    final baseHead = recordedBase['head'];
    final roots = (refresh['roots'] as List).cast<String>();
    final blocked = [
      if (baseSnapshot['sha256'] != recordedBase['sha256'])
        'base_digest_mismatch',
      if (!_atCleanRevision(baseSnapshot, baseHead)) 'base_revision_mismatch',
      if (base['status'] != 'available' && base['status'] != 'clean')
        'base_fingerprints_incomplete',
      if (savedGraph != null) ...[
        if (baseCompatibility?['status'] != 'compatible' ||
            comparedBaseline?['sha256'] != baseSnapshot['sha256'])
          'resolved_base_incompatible',
      ] else if (graph['status'] == 'unavailable')
        'base_graph_unavailable'
      else if (!_atCleanRevision(graphSnapshot, baseHead))
        'graph_revision_mismatch',
      if (graphSource != null &&
          [
            'id',
            'sha256',
            'head',
          ].any((field) => graphSource[field] != recordedBase[field]))
        'graph_source_baseline_mismatch',
      if (!_sameRoots(base['roots'], roots) ||
          (graph['status'] != 'unavailable' &&
              !_sameRoots(graph['roots'], roots)))
        'scope_mismatch',
    ];
    final report = <String, Object?>{
      'mode': 'resolved_refresh_plan',
      'refresh': refresh['refresh'],
      'base_snapshot': recordedBase,
      'graph_snapshot': graphSnapshot,
      if (baseCompatibility != null) 'base_compatibility': baseCompatibility,
      'base_head': baseHead,
      'head': refresh['head'],
      'roots': roots,
      'blocked_reasons': blocked,
      'limitations': [
        'Candidates use the recorded source fingerprints and resolved base graph.',
        'Changed library identities, conditional or external consumers, and ignored inputs require current analysis.',
        'This read-only plan leaves the refreshed graph pending.',
      ],
    };
    _PlanEvidence unavailable() => (
      report: {...report, 'status': 'unavailable'},
      paths: const {},
      graph: graph,
    );
    if (blocked.isNotEmpty) return unavailable();

    final before = _paths(base);
    final after = _paths(refresh);
    final inconsistentCarry = after.entries.any(
      (entry) =>
          entry.value['evidence'] == 'carried' &&
          !_sameFingerprint(before[entry.key], entry.value),
    );
    if (inconsistentCarry) {
      blocked.add('carried_fingerprint_mismatch');
      return unavailable();
    }

    final added = [
      for (final path in after.keys)
        if (!before.containsKey(path)) path,
    ];
    final changed = [
      for (final path in after.keys)
        if (before.containsKey(path) &&
            !_sameFingerprint(before[path], after[path]!))
          path,
    ];
    final removed = [
      for (final path in before.keys)
        if (!after.containsKey(path)) path,
    ];
    if (baseHead == refresh['head'] &&
        (added.isNotEmpty || changed.isNotEmpty || removed.isNotEmpty)) {
      blocked.add('same_revision_fingerprint_conflict');
      return unavailable();
    }

    final graphSources = {
      for (final node in (graph['nodes'] as List).cast<_Row>())
        ...(node['sources'] as List).cast<String>(),
    };
    if (graphSources.any(
      (path) => !roots.any((root) => path.startsWith('$root/')),
    )) {
      blocked.add('base_graph_source_out_of_scope');
      return unavailable();
    }

    final impact = DependencyImpact.fromRemovedPaths(graph, {
      ...changed,
      ...removed,
    });
    final unmapped = [
      for (final row in (impact['changed_paths'] as List).cast<_Row>())
        if (row['status'] != 'indexed') row['path'] as String,
    ];
    if (graph['status'] == 'partial') blocked.add('base_graph_partial');
    if (graphSources.length != before.length ||
        !graphSources.containsAll(before.keys)) {
      blocked.add('base_graph_membership_incomplete');
    }
    if (added.isNotEmpty) blocked.add('added_paths_require_resolution');
    if (unmapped.isNotEmpty) blocked.add('base_paths_unmapped');
    return (
      report: {
        ...report,
        'status': blocked.isEmpty ? 'available' : 'partial',
        'added_paths': added,
        'changed_paths': changed,
        'removed_paths': removed,
        'unmapped_paths': unmapped,
        'affected_libraries': impact['changed_libraries'],
        'direct_dependents': impact['direct'],
        'transitive_dependents': impact['transitive'],
      },
      paths: after,
      graph: graph,
    );
  }

  static Set<String> _analysisPaths(_Row plan) => {
    ...(plan['changed_paths'] as List).cast<String>(),
    for (final field in [
      'affected_libraries',
      'direct_dependents',
      'transitive_dependents',
    ])
      for (final node in (plan[field] as List).cast<_Row>())
        ...(node['sources'] as List).cast<String>(),
  }..removeAll((plan['removed_paths'] as List).cast<String>());

  static Map<String, dynamic>? matchingConfig(
    Map<String, dynamic> Function() loadConfig,
    List<String> roots,
  ) {
    try {
      final config = loadConfig();
      final configured = stringList(
        config['infrastructure_roots'],
        'infrastructure_roots',
      ).toSet().toList()..sort();
      return _sameRoots(configured, roots) ? config : null;
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  static List<_Row> _fingerprintMismatches(
    SourceFingerprints fingerprints,
    Set<String> selected,
    List<String> removed,
    Map<String, _Row> expected,
  ) => [
    for (final row in fingerprints.exactPaths(selected))
      if (row['status'] != 'fingerprinted' ||
          !_sameFingerprint(expected[row['path']], row))
        {
          'path': row['path'],
          'status': row['status'] == 'fingerprinted'
              ? 'changed'
              : row['status'],
        },
    for (final path in removed)
      if (!_isAbsent(fingerprints.project, path))
        {'path': path, 'status': 'expected_removed'},
  ];

  static bool _isAbsent(Project project, String path) {
    try {
      return FileSystemEntity.typeSync(
            project.resolve(path),
            followLinks: false,
          ) ==
          FileSystemEntityType.notFound;
    } on FormatException {
      return false;
    } on FileSystemException {
      return false;
    }
  }

  static _Row _readGraph(Project project, String id, bool includeLibraryUnits) {
    try {
      return CoreSnapshots(project)
          .graph(id, includeLibraryUnits: includeLibraryUnits);
    } on FormatException {
      throw const FormatException(
        'Expected an existing, valid base graph snapshot.',
      );
    } on StackOverflowError {
      throw const FormatException(
        'The base graph snapshot is nested too deeply.',
      );
    }
  }

  static bool _atCleanRevision(_Row snapshot, Object? head) {
    final git = snapshot['git'] as _Row?;
    return git?['status'] == 'clean' && git?['head'] == head;
  }

  static bool _sameRoots(Object? raw, List<String> roots) =>
      raw is List &&
      raw.length == roots.length &&
      raw.indexed.every((entry) => entry.$2 == roots[entry.$1]);

  static Map<String, _Row> _paths(_Row snapshot) => {
    for (final row in (snapshot['paths'] as List).cast<_Row>())
      row['path'] as String: row,
  };

  static bool _sameFingerprint(_Row? before, _Row after) =>
      before?['sha256'] == after['sha256'] &&
      before?['bytes'] == after['bytes'];
}
