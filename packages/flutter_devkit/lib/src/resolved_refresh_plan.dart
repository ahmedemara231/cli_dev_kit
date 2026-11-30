import 'core_snapshots.dart';
import 'dependency_impact.dart';
import 'project.dart';
import 'source_snapshots.dart';

typedef _Row = Map<String, Object?>;

/// Plans scoped reanalysis from immutable historical index evidence.
final class ResolvedRefreshPlan {
  static Map<String, Object?> build(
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
    if (blocked.isNotEmpty) return {...report, 'status': 'unavailable'};

    final before = _paths(base);
    final after = _paths(refresh);
    final inconsistentCarry = after.entries.any(
      (entry) =>
          entry.value['evidence'] == 'carried' &&
          !_sameFingerprint(before[entry.key], entry.value),
    );
    if (inconsistentCarry) {
      blocked.add('carried_fingerprint_mismatch');
      return {...report, 'status': 'unavailable'};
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
      return {...report, 'status': 'unavailable'};
    }

    final graphSources = {
      for (final node in (graph['nodes'] as List).cast<_Row>())
        ...(node['sources'] as List).cast<String>(),
    };
    if (graphSources.any(
      (path) => !roots.any((root) => path.startsWith('$root/')),
    )) {
      blocked.add('base_graph_source_out_of_scope');
      return {...report, 'status': 'unavailable'};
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
    return {
      ...report,
      'status': blocked.isEmpty ? 'available' : 'partial',
      'added_paths': added,
      'changed_paths': changed,
      'removed_paths': removed,
      'unmapped_paths': unmapped,
      'affected_libraries': impact['changed_libraries'],
      'direct_dependents': impact['direct'],
      'transitive_dependents': impact['transitive'],
    };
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
