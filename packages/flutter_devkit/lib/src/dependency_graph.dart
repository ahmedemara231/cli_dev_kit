import 'project.dart';

/// Builds a directed graph from resolved core discovery evidence.
final class DependencyGraph {
  /// Uses resolved source units, with public symbol rows for legacy reports.
  static Map<String, Object?> fromInfrastructure(Map<String, Object?> report) {
    final libraries =
        <
          String,
          ({Set<String> sources, Set<String> imports, Set<String> exports})
        >{};
    final hasUnits = report.containsKey('library_units');
    final roots = stringList(
      report['roots'],
      'roots',
    ).map(_relativePath).toSet().toList()..sort();
    for (final unit in _rows(report, hasUnits ? 'library_units' : 'symbols')) {
      final id = scopedLibraryIdentity(unit['library_uri']);
      final library = libraries.putIfAbsent(
        id,
        () => (sources: <String>{}, imports: <String>{}, exports: <String>{}),
      );
      library.sources.add(_relativePath(unit['source']));
      library.imports.addAll(
        stringList(
          unit['library_dependencies'],
          'library_dependencies',
        ).map(scopedLibraryIdentity),
      );
      library.exports.addAll(
        stringList(
          unit['library_exports'],
          'library_exports',
        ).map(scopedLibraryIdentity),
      );
    }

    final ids = libraries.keys.toList()..sort();
    final adjacency = {for (final id in ids) id: <String>{}};
    final edges = <Map<String, String>>[];
    final outsideScope = <Map<String, String>>[];
    final exportEdges = <Map<String, String>>[];
    final outsideScopeExports = <Map<String, String>>[];

    void recordEdges(
      String from,
      Set<String> targets,
      List<Map<String, String>> indexed,
      List<Map<String, String>> outside,
    ) {
      for (final to in targets.toList()..sort()) {
        final edge = {'from': from, 'to': to};
        if (adjacency.containsKey(to)) {
          adjacency[from]!.add(to);
          indexed.add(edge);
        } else {
          outside.add(edge);
        }
      }
    }

    for (final from in ids) {
      final library = libraries[from]!;
      recordEdges(from, library.imports, edges, outsideScope);
      recordEdges(from, library.exports, exportEdges, outsideScopeExports);
    }

    return {
      'roots': roots,
      'nodes': [
        for (final id in ids)
          {'id': id, 'sources': libraries[id]!.sources.toList()..sort()},
      ],
      'edges': edges,
      'outside_scope': outsideScope,
      'export_edges': exportEdges,
      'outside_scope_exports': outsideScopeExports,
      'conditional_directives': conditionalDeclarations(report, roots),
      'cycles': _cycleGroups(adjacency),
      'findings': _rows(report, 'findings'),
      'limitations': [
        hasUnits
            ? 'Nodes and sources come from resolved units in configured infrastructure roots.'
            : 'Legacy evidence includes only resolved public declaration rows and declaring files.',
        'Library identities use the URIs from core discovery. Separate package contexts can use the same URI.',
        'Import and export edges are recorded separately. Resolved edges reflect the analyzer context. Conditional declarations record source alternatives.',
        'Outside-scope targets have no indexed library node. Their outgoing dependencies are unknown.',
        'Cycle groups combine resolved import and export edges. Unresolved and out-of-scope files may leave gaps.',
      ],
    };
  }

  /// Normalizes parsed directives while retaining alternative precedence.
  static List<Map<String, Object?>> conditionalDeclarations(
    Map<String, Object?> report,
    List<String> roots,
  ) {
    if (!report.containsKey('conditional_directives')) return [];
    final declarations = _rows(report, 'conditional_directives');
    final normalized = [
      for (final entry in declarations) _conditionalDeclaration(entry, roots),
    ];
    final ordered = normalized.indexed.toList()
      ..sort((a, b) {
        final source = (a.$2['source'] as String).compareTo(
          b.$2['source'] as String,
        );
        if (source != 0) return source;
        final line = (a.$2['line'] as int).compareTo(b.$2['line'] as int);
        return line != 0 ? line : a.$1.compareTo(b.$1);
      });
    return [for (final (_, declaration) in ordered) declaration];
  }
}

List<Map<String, Object?>> _rows(Map<String, Object?> report, String field) {
  final rows = report[field];
  if (rows is! List || rows.any((row) => row is! Map<String, Object?>)) {
    throw FormatException('Expected a list of core discovery $field.');
  }
  return rows.cast<Map<String, Object?>>();
}

Map<String, Object?> _conditionalDeclaration(
  Map<String, Object?> entry,
  List<String> roots,
) {
  final source = _relativePath(entry['source']);
  final line = entry['line'];
  final kind = entry['kind'];
  final alternatives = _rows(entry, 'alternatives');
  if (line is! int ||
      line < 1 ||
      (kind != 'import' && kind != 'export') ||
      !entry.containsKey('default_target') ||
      !source.endsWith('.dart') ||
      !roots.any((root) => source.startsWith('$root/')) ||
      alternatives.isEmpty) {
    throw const FormatException('Invalid conditional core directive evidence.');
  }
  return {
    'source': source,
    'line': line,
    'kind': kind,
    'default_target': _declaredTarget(entry['default_target']),
    'alternatives': [
      for (final alternative in alternatives)
        _conditionalAlternative(alternative),
    ],
    'evidence': 'declared',
  };
}

final _conditionName = RegExp(
  r'^[A-Za-z_$][A-Za-z0-9_$]*(?:\.[A-Za-z_$][A-Za-z0-9_$]*)*$',
);

Map<String, Object?> _conditionalAlternative(Map<String, Object?> alternative) {
  final condition = alternative['condition'];
  final hasComparison = alternative['has_comparison'];
  if (condition is! String ||
      _conditionName.matchAsPrefix(condition)?.end != condition.length ||
      hasComparison is! bool ||
      !alternative.containsKey('target')) {
    throw const FormatException(
      'Invalid conditional core directive alternative.',
    );
  }
  return {
    'condition': condition,
    'target': _declaredTarget(alternative['target']),
    'has_comparison': hasComparison,
  };
}

String? _declaredTarget(Object? value) {
  if (value == null) return null;
  final id = scopedLibraryIdentity(value);
  if (!id.startsWith('project:') &&
      Uri.parse(id).pathSegments
          .any((segment) => segment == '.' || segment == '..')) {
    throw const FormatException(
      'Expected a scoped conditional directive target.',
    );
  }
  return id;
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

String scopedLibraryIdentity(Object? value) {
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
