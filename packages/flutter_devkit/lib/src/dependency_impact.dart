import 'dependency_graph.dart';

/// Reports reverse library dependencies for indexed declarations and changed files.
final class DependencyImpact {
  static const notEvaluatedTestEvidence = {
    'status': 'not_evaluated',
    'configured_roots': <String>[],
    'candidates': <Object>[],
  };

  static Map<String, Object?> fromInfrastructure(
    Map<String, Object?> report,
    String symbol,
  ) {
    if (symbol.trim().isEmpty) {
      throw const FormatException('Provide a symbol name or qualified ID.');
    }
    final graph = DependencyGraph.fromInfrastructure(report);
    final symbols = (report['symbols'] as List).cast<Map<String, Object?>>();
    final candidates =
        [
          for (final declaration in symbols)
            if (declaration['name'] == symbol || declaration['id'] == symbol)
              {
                for (final field in ['id', 'name', 'library_uri', 'source'])
                  field: _requiredString(declaration[field]),
              },
        ]..sort((a, b) {
          final identity = a['id']!.compareTo(b['id']!);
          return identity == 0
              ? a['source']!.compareTo(b['source']!)
              : identity;
        });
    final base = {
      'query': symbol,
      'candidates': candidates,
      'roots': graph['roots'],
      'findings': graph['findings'],
      'limitations': [
        ...(graph['limitations'] as List<String>),
        'Imports and re-exports identify potential library-level impact. Symbol references and runtime callers require separate evidence.',
        'Direct and indirect-only dependents are reported separately. Both exclude the selected library.',
        _testLimit,
      ],
    };
    if (candidates.length != 1) {
      return {
        ...base,
        'status': candidates.isEmpty ? 'missing' : 'ambiguous',
        'direct': <Object>[],
        'transitive': <Object>[],
        'outside_scope': <Object>[],
        'outside_scope_exports': <Object>[],
        'test_evidence': notEvaluatedTestEvidence,
      };
    }

    final selected = candidates.single;
    final library = selected['library_uri']!;
    final target = library.startsWith('project:')
        ? library
        : Uri.parse(library).toString();
    return {
      ...base,
      'status': 'resolved',
      'symbol': selected,
      ..._reverseReport(graph, {target}),
    };
  }

  /// Maps current changed source paths to indexed libraries and reports
  /// coverage gaps for changes that cannot be mapped from the current graph.
  static Map<String, Object?> fromChangedPaths(
    Map<String, Object?> report,
    Set<String> paths,
    Set<String> currentPaths,
  ) {
    final graph = DependencyGraph.fromInfrastructure(report);
    return _pathImpact(graph, paths, currentPaths, historical: false);
  }

  /// Maps old sides of Git changes using an already validated snapshot graph.
  static Map<String, Object?> fromRemovedPaths(
    Map<String, Object?> graph,
    Set<String> paths,
  ) => _pathImpact(graph, paths, paths, historical: true);

  /// Reports public declarations located on exact current changed paths.
  static Map<String, Object?> changedDeclarations(
    Map<String, Object?>? report,
    List<Map<String, Object?>> changedPaths, {
    required String gitStatus,
    required bool worktreeDirty,
  }) {
    final bySource = <String, List<Map<String, Object?>>>{};
    for (final row in changedPaths) {
      if (row['status'] == 'indexed') bySource[row['path'] as String] = [];
    }
    final symbols = (report?['symbols'] as List?) ?? const [];
    for (final symbol in symbols.cast<Map<String, Object?>>()) {
      final declarations = bySource[symbol['source']];
      if (declarations == null) continue;
      declarations.add({
        for (final key in ['id', 'name', 'kind', 'library_uri', 'line'])
          key: symbol[key],
      });
    }
    for (final declarations in bySource.values) {
      declarations.sort(
        (a, b) => (a['id'] as String).compareTo(b['id'] as String),
      );
    }
    final sources = [
      for (final row in changedPaths)
        if (row['status'] != 'removed')
          {
            'path': row['path'],
            'status': row['status'],
            'declarations': bySource[row['path']] ?? const <Object>[],
          },
    ];
    final status = switch (gitStatus) {
      'unavailable' => 'unavailable',
      'partial' => 'partial',
      _ when sources.isEmpty => 'not_applicable',
      _
          when worktreeDirty ||
              report == null ||
              (report['findings'] as List).isNotEmpty ||
              sources.any((row) => row['status'] == 'unindexed') =>
        'partial',
      _ => 'indexed_only',
    };
    return {
      'status': status,
      'sources': sources,
      'limitations': [
        'Candidates are public declarations in currently indexed source files.',
        'A changed file can contain unchanged declarations. Symbol edits, references, and runtime use require separate evidence.',
        if (worktreeDirty) 'The current worktree includes uncommitted changes.',
      ],
    };
  }

  static Map<String, Object?> _pathImpact(
    Map<String, Object?> graph,
    Set<String> paths,
    Set<String> indexedCandidates, {
    required bool historical,
  }) {
    final nodes = (graph['nodes'] as List).cast<Map<String, Object?>>();
    final librariesByPath = <String, List<String>>{};
    for (final node in nodes) {
      for (final source in node['sources'] as List<String>) {
        if (indexedCandidates.contains(source)) {
          librariesByPath
              .putIfAbsent(source, () => [])
              .add(node['id'] as String);
        }
      }
    }
    final orderedPaths = paths.toList()..sort();
    final changedPaths = [
      for (final path in orderedPaths)
        {
          'path': path,
          'status': librariesByPath.containsKey(path)
              ? 'indexed'
              : indexedCandidates.contains(path)
              ? 'unindexed'
              : 'removed',
          'libraries': librariesByPath[path] ?? const <String>[],
        },
    ];
    final changedLibraries = librariesByPath.values
        .expand((ids) => ids)
        .toSet();
    final findings = graph['findings'] as List;
    return {
      'status':
          findings.isEmpty &&
              changedPaths.every((row) => row['status'] == 'indexed')
          ? 'resolved'
          : 'partial',
      'changed_paths': changedPaths,
      'changed_libraries': [
        for (final node in nodes)
          if (changedLibraries.contains(node['id'])) node,
      ],
      'roots': graph['roots'],
      if (historical)
        'findings_count': findings.length
      else
        'findings': findings,
      'limitations': [
        ...(graph['limitations'] as List<String>),
        if (historical)
          'Results use the captured graph at the observed base. They cover indexed library identities for removed and old rename paths.'
        else
          'Results use current indexed source files. Removed and unindexed paths do not establish library identities.',
        'Direct and indirect-only dependents exclude all selected libraries. Affected symbols and runtime callers require separate evidence.',
        _testLimit,
      ],
      ..._reverseReport(graph, changedLibraries, includeChangedTests: true),
    };
  }

  static Map<String, Object?> _reverseReport(
    Map<String, Object?> graph,
    Set<String> targets, {
    bool includeChangedTests = false,
  }) {
    final reverse = <String, Set<String>>{};
    final edges = [
      ...(graph['edges'] as List<Map<String, String>>),
      ...(graph['export_edges'] as List<Map<String, String>>),
    ];
    for (final edge in edges) {
      reverse.putIfAbsent(edge['to']!, () => {}).add(edge['from']!);
    }
    final direct = {for (final target in targets) ...?reverse[target]}
      ..removeAll(targets);
    final reachable = {...targets, ...direct};
    final pending = direct.toList();
    for (var index = 0; index < pending.length; index++) {
      for (final importer in reverse[pending[index]] ?? const <String>{}) {
        if (reachable.add(importer)) pending.add(importer);
      }
    }
    final transitive = reachable.difference(targets).difference(direct);
    final nodes = (graph['nodes'] as List).cast<Map<String, Object?>>();
    final outsideScope = (graph['outside_scope'] as List)
        .cast<Map<String, String>>();
    return {
      'direct': [
        for (final node in nodes)
          if (direct.contains(node['id'])) node,
      ],
      'transitive': [
        for (final node in nodes)
          if (transitive.contains(node['id'])) node,
      ],
      'test_evidence': _testEvidence(nodes, graph['roots'] as List<String>, {
        if (includeChangedTests) 'changed': targets,
        'direct': direct,
        'transitive': transitive,
      }),
      'outside_scope': [
        for (final edge in outsideScope)
          if (reachable.contains(edge['from'])) edge,
      ],
      'outside_scope_exports': [
        for (final edge
            in graph['outside_scope_exports'] as List<Map<String, String>>)
          if (reachable.contains(edge['from'])) edge,
      ],
    };
  }

  static Map<String, Object?> _testEvidence(
    List<Map<String, Object?>> nodes,
    List<String> roots,
    Map<String, Set<String>> groups,
  ) {
    final configured = roots.where(_inTestDirectory).toList();
    final candidates =
        <String, ({Set<String> libraries, Set<String> relationships})>{};
    for (final group in groups.entries) {
      for (final node in nodes) {
        final id = node['id'] as String;
        if (!group.value.contains(id)) continue;
        for (final path in node['sources'] as List<String>) {
          if (!path.endsWith('_test.dart') ||
              !configured.any(
                (root) => path == root || path.startsWith('$root/'),
              )) {
            continue;
          }
          final candidate = candidates.putIfAbsent(
            path,
            () => (libraries: <String>{}, relationships: <String>{}),
          );
          candidate.libraries.add(id);
          candidate.relationships.add(group.key);
        }
      }
    }
    final paths = candidates.keys.toList()..sort();
    return {
      'status': configured.isEmpty ? 'not_indexed' : 'indexed_only',
      'configured_roots': configured,
      'candidates': [
        for (final path in paths)
          {
            'path': path,
            'libraries': candidates[path]!.libraries.toList()..sort(),
            'relationships': candidates[path]!.relationships.toList(),
          },
      ],
    };
  }

  static const _testLimit =
      'Test candidates use indexed conventional test paths. This report does not execute tests or establish complete test coverage.';

  static bool _inTestDirectory(String path) =>
      path == 'test' ||
      path == 'integration_test' ||
      path.startsWith('test/') ||
      path.startsWith('integration_test/');
}

String _requiredString(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value;
  throw const FormatException(
    'Incomplete declaration identity in core discovery.',
  );
}
