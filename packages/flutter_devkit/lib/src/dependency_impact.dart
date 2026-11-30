import 'dependency_graph.dart';

/// Reports reverse library imports for one known declaration.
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
    final reverse = <String, Set<String>>{};
    final edges = (graph['edges'] as List).cast<Map<String, String>>();
    for (final edge in edges) {
      reverse.putIfAbsent(edge['to']!, () => {}).add(edge['from']!);
    }
    final direct = {...?reverse[target]}..remove(target);
    final reachable = {target, ...direct};
    final pending = direct.toList();
    for (var index = 0; index < pending.length; index++) {
      for (final importer in reverse[pending[index]] ?? const <String>{}) {
        if (reachable.add(importer)) pending.add(importer);
      }
    }
    final nodes = (graph['nodes'] as List).cast<Map<String, Object?>>();
    final outsideScope = (graph['outside_scope'] as List)
        .cast<Map<String, String>>();
    return {
      ...base,
      'status': 'resolved',
      'symbol': selected,
      'direct': [
        for (final node in nodes)
          if (direct.contains(node['id'])) node,
      ],
      'transitive': [
        for (final node in nodes)
          if (node['id'] != target &&
              reachable.contains(node['id']) &&
              !direct.contains(node['id']))
            node,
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
