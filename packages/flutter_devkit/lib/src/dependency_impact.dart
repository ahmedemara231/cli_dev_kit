import 'dependency_graph.dart';

/// Reports reverse library imports for indexed declarations and changed files.
final class DependencyImpact {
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
        'Imports identify potential library-level impact. Symbol references, affected tests, and runtime callers require separate evidence.',
        'Direct importers and indirect-only importers are reported separately. Both exclude the selected library.',
      ],
    };
    if (candidates.length != 1) {
      return {
        ...base,
        'status': candidates.isEmpty ? 'missing' : 'ambiguous',
        'direct': <Object>[],
        'transitive': <Object>[],
        'outside_scope': <Object>[],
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

  /// Maps current changed declaration paths to indexed libraries and reports
  /// coverage gaps for changes that cannot be mapped from the current graph.
  static Map<String, Object?> fromChangedPaths(
    Map<String, Object?> report,
    Set<String> paths,
    Set<String> currentPaths,
  ) {
    final graph = DependencyGraph.fromInfrastructure(report);
    final nodes = (graph['nodes'] as List).cast<Map<String, Object?>>();
    final librariesByPath = <String, List<String>>{};
    for (final node in nodes) {
      for (final source in node['sources'] as List<String>) {
        if (currentPaths.contains(source)) {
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
              : currentPaths.contains(path)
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
      'findings': findings,
      'limitations': [
        ...(graph['limitations'] as List<String>),
        'Results use current indexed declaring files. Removed and unindexed paths do not establish library identities.',
        'Direct and indirect-only importers exclude all selected libraries. Affected symbols, tests, and runtime callers require separate evidence.',
      ],
      ..._reverseReport(graph, changedLibraries),
    };
  }

  static Map<String, Object?> _reverseReport(
    Map<String, Object?> graph,
    Set<String> targets,
  ) {
    final reverse = <String, Set<String>>{};
    final edges = (graph['edges'] as List).cast<Map<String, String>>();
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
      'outside_scope': [
        for (final edge in outsideScope)
          if (reachable.contains(edge['from'])) edge,
      ],
    };
  }
}

String _requiredString(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value;
  throw const FormatException(
    'Incomplete declaration identity in core discovery.',
  );
}
