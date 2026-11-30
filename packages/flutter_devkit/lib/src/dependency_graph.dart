import 'project.dart';

/// Builds a directed graph from resolved core discovery evidence.
final class DependencyGraph {
  /// Uses resolved source units, with public symbol rows for legacy reports.
  static Map<String, Object?> fromInfrastructure(Map<String, Object?> report) {
    final libraries = <String, ({Set<String> sources, Set<String> imports})>{};
    final hasUnits = report.containsKey('library_units');
    for (final unit in _rows(report, hasUnits ? 'library_units' : 'symbols')) {
      final id = _libraryId(unit['library_uri']);
      final library = libraries.putIfAbsent(
        id,
        () => (sources: <String>{}, imports: <String>{}),
      );
      library.sources.add(_relativePath(unit['source']));
      library.imports.addAll(
        stringList(
          unit['library_dependencies'],
          'library_dependencies',
        ).map(_libraryId),
      );
    }

    final ids = libraries.keys.toList()..sort();
    final adjacency = {for (final id in ids) id: <String>{}};
    final edges = <Map<String, String>>[];
    final outsideScope = <Map<String, String>>[];
    for (final from in ids) {
      final targets = libraries[from]!.imports.toList()..sort();
      for (final to in targets) {
        final edge = {'from': from, 'to': to};
        if (adjacency.containsKey(to)) {
          adjacency[from]!.add(to);
          edges.add(edge);
        } else {
          outsideScope.add(edge);
        }
      }
    }

    return {
      'roots': stringList(
        report['roots'],
        'roots',
      ).map(_relativePath).toSet().toList()..sort(),
      'nodes': [
        for (final id in ids)
          {'id': id, 'sources': libraries[id]!.sources.toList()..sort()},
      ],
      'edges': edges,
      'outside_scope': outsideScope,
      'cycles': _cycleGroups(adjacency),
      'findings': _rows(report, 'findings'),
      'limitations': [
        hasUnits
            ? 'Nodes and sources come from resolved units in configured infrastructure roots.'
            : 'Legacy evidence includes only resolved public declaration rows and declaring files.',
        'Library identities use the URIs from core discovery. Separate package contexts can use the same URI.',
        'Edges represent package and Dart SDK imports recorded by core discovery. Export, conditional alternative, and runtime dependencies require separate evidence.',
        'Outside-scope targets have no indexed library node. Their outgoing dependencies are unknown.',
        'Cycle groups are strongly connected components of the indexed graph. Unresolved and out-of-scope files may leave gaps.',
      ],
    };
  }
}

List<Map<String, Object?>> _rows(Map<String, Object?> report, String field) {
  final rows = report[field];
  if (rows is! List || rows.any((row) => row is! Map<String, Object?>)) {
    throw FormatException('Expected a list of core discovery $field.');
  }
  return rows.cast<Map<String, Object?>>();
}

String _relativePath(Object? value) {
  if (value is String) {
    try {
      validateRelativePath(value);
      return value;
    } on FormatException {
      // Keep out-of-scope paths out of the diagnostic.
    }
  }
  throw const FormatException('Expected project-relative core evidence.');
}

String _libraryId(Object? value) {
  if (value is String) {
    if (value.startsWith('project:')) {
      _relativePath(value.substring('project:'.length));
      return value;
    }
    final uri = Uri.tryParse(value);
    if (uri != null &&
        (uri.scheme == 'package' || uri.scheme == 'dart') &&
        !uri.hasAuthority &&
        !uri.hasQuery &&
        !uri.hasFragment &&
        uri.path.isNotEmpty &&
        !uri.path.startsWith('/')) {
      return uri.toString();
    }
  }
  throw const FormatException('Expected a scoped core library identifier.');
}

List<List<String>> _cycleGroups(Map<String, Set<String>> graph) {
  // Finishing order in the original graph gives the roots for the reverse
  // traversal. Keep the traversal stacks on the heap for deep import chains.
  final visited = <String>{};
  final finished = <String>[];
  for (final root in graph.keys) {
    if (!visited.add(root)) continue;
    final path = [(id: root, targets: graph[root]!.iterator)];
    while (path.isNotEmpty) {
      final current = path.last;
      if (!current.targets.moveNext()) {
        finished.add(path.removeLast().id);
        continue;
      }
      final next = current.targets.current;
      if (visited.add(next)) {
        path.add((id: next, targets: graph[next]!.iterator));
      }
    }
  }

  final reverse = {for (final id in graph.keys) id: <String>[]};
  for (final entry in graph.entries) {
    for (final target in entry.value) {
      reverse[target]!.add(entry.key);
    }
  }
  visited.clear();
  final cycles = <List<String>>[];
  for (final root in finished.reversed) {
    if (!visited.add(root)) continue;
    final group = [root];
    for (var index = 0; index < group.length; index++) {
      for (final predecessor in reverse[group[index]]!) {
        if (visited.add(predecessor)) group.add(predecessor);
      }
    }
    if (group.length > 1 || graph[root]!.contains(root)) {
      cycles.add(group..sort());
    }
  }
  return cycles..sort((a, b) => a.first.compareTo(b.first));
}
