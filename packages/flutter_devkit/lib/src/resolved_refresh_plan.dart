import 'dart:io';

import 'core_snapshots.dart';
import 'dependency_impact.dart';
import 'infrastructure.dart';
import 'maintenance.dart';
import 'project.dart';
import 'project_inspection.dart';
import 'source_fingerprints.dart';
import 'source_snapshots.dart';

typedef _Row = Map<String, Object?>;
typedef _PlanEvidence = ({_Row report, Map<String, _Row> paths});

/// Plans scoped reanalysis from immutable historical index evidence.
final class ResolvedRefreshPlan {
  static Map<String, Object?> build(
    Project project,
    String refreshId,
    String graphId,
  ) => _build(project, refreshId, graphId).report;

  static Future<Map<String, Object?>> reanalyze(
    Project project,
    String refreshId,
    String graphId,
    Map<String, dynamic> Function() loadConfig,
  ) async {
    final evidence = _build(project, refreshId, graphId);
    final plan = evidence.report;
    final result = <String, Object?>{
      'status': 'partial',
      'mode': 'resolved_reanalysis',
      'plan': plan,
      'selected_paths': const <String>[],
      'limitations': [
        'Analysis describes selected current source paths. Dependencies needed by the resolver may also be read.',
        'Unselected files and ignored analyzer inputs have separate coverage requirements.',
        'Producing a merged resolved graph requires a separate step.',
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
    final removed = (plan['removed_paths'] as List).cast<String>();
    final maintenance = MaintenanceService(project);
    final fingerprints = SourceFingerprints(project);
    result['selected_paths'] = selected.toList()..sort();

    final config = _matchingConfig(loadConfig, roots);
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
      selected,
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
      selected,
      removed,
      evidence.paths,
    );
    final after = await maintenance.graphRevision();
    final drift = [
      if (after != before) 'current_revision_changed',
      if (_matchingConfig(loadConfig, roots) == null) 'current_scope_changed',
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
    return {
      ...result,
      'status': complete ? 'available' : 'partial',
      'blocked_reasons': [if (!complete) 'scoped_analysis_partial'],
      'analysis': {
        'resolved_paths': resolved.toList()..sort(),
        'counts': counts,
        'finding_counts': summary['finding_counts'],
      },
    };
  }

  static _PlanEvidence _build(
    Project project,
    String refreshId,
    String graphId,
  ) {
    final sources = SourceSnapshots(project);
    final refresh = sources.inspectRefresh(refreshId);
    final recordedBase = refresh['base_snapshot'] as _Row;
    final base = sources.inspect(recordedBase['id'] as String);
    final baseSnapshot = base['snapshot'] as _Row;
    final graph = _readGraph(project, graphId);
    final graphSnapshot = graph['snapshot'] as _Row;
    final baseHead = recordedBase['head'];
    final roots = (refresh['roots'] as List).cast<String>();
    final blocked = [
      if (baseSnapshot['sha256'] != recordedBase['sha256'])
        'base_digest_mismatch',
      if (!_atCleanRevision(baseSnapshot, baseHead)) 'base_revision_mismatch',
      if (base['status'] != 'available' && base['status'] != 'clean')
        'base_fingerprints_incomplete',
      if (graph['status'] == 'unavailable')
        'base_graph_unavailable'
      else if (!_atCleanRevision(graphSnapshot, baseHead))
        'graph_revision_mismatch',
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
    _PlanEvidence unavailable() =>
        (report: {...report, 'status': 'unavailable'}, paths: const {});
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

  static Map<String, dynamic>? _matchingConfig(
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

  static _Row _readGraph(Project project, String id) {
    try {
      return CoreSnapshots(project).graph(id);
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
