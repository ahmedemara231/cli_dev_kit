import 'resolved_symbols.dart';

/// Produces compact evidence from the configured resolved discovery scope.
final class ProjectInspection {
  static Map<String, Object?> summarize(Map<String, Object?>? discovery) {
    final coverage = _coverage(discovery);
    final units = _rows(discovery, 'library_units');
    final symbols = _rows(discovery, 'symbols');
    final roles = _rows(discovery, 'roles');
    return {
      'status': coverage['status'],
      'scope': coverage['scope'],
      'roots': coverage['roots'],
      'counts': {
        'libraries': {for (final unit in units) unit['library_uri']}.length,
        'source_files': {for (final unit in units) unit['source']}.length,
        'public_declarations': {
          for (final symbol in symbols) (symbol['id'], symbol['source']),
        }.length,
        'roles': roles.length,
      },
      'finding_counts': coverage['finding_counts'],
      'limitations': [
        'Counts describe successfully resolved files and public declarations in the configured roots.',
        'Libraries are counted by resolved URI. Different package contexts can reuse an identity.',
        ..._scopeLimits(coverage),
      ],
    };
  }

  static Map<String, Object?> lookup(
    Map<String, Object?>? discovery,
    String query, {
    String? kind,
  }) {
    final coverage = _coverage(discovery);
    final candidates =
        [
          if (discovery != null)
            for (final symbol in matchResolvedSymbols(
              discovery,
              query,
              kind: kind,
            ))
              {
                for (final field in [
                  'id',
                  'name',
                  'kind',
                  'library_uri',
                  'source',
                  'line',
                ])
                  field: symbol[field],
              },
        ]..sort((a, b) {
          final identity = (a['id'] as String).compareTo(b['id'] as String);
          if (identity != 0) return identity;
          final source = (a['source'] as String).compareTo(
            b['source'] as String,
          );
          return source != 0
              ? source
              : (a['line'] as int).compareTo(b['line'] as int);
        });
    final match = discovery == null
        ? 'not_evaluated'
        : switch (candidates.length) {
            0 => 'missing',
            1 => 'resolved',
            _ => 'ambiguous',
          };
    return {
      'status': coverage['status'] == 'available' ? match : coverage['status'],
      'match': match,
      'query': query,
      if (kind != null) 'kind_filter': kind,
      'coverage': coverage,
      'candidates': candidates,
      'limitations': [
        'Matches use exact public declaration names or qualified identities in the configured roots.',
        ..._scopeLimits(coverage),
      ],
    };
  }

  static Map<String, Object?> _coverage(Map<String, Object?>? discovery) {
    final roots = (discovery?['roots'] as List?)?.cast<String>() ?? const [];
    final findings = _rows(discovery, 'findings');
    final countsByStatus = <String, int>{};
    for (final row in findings) {
      final status = row['status'] as String;
      countsByStatus.update(status, (count) => count + 1, ifAbsent: () => 1);
    }
    final statuses = countsByStatus.keys.toList()..sort();
    return {
      'status': discovery == null
          ? 'unavailable'
          : roots.isEmpty || findings.isNotEmpty
          ? 'partial'
          : 'available',
      'scope': 'configured_infrastructure_roots',
      'roots': roots,
      'finding_counts': {
        for (final status in statuses) status: countsByStatus[status],
      },
    };
  }

  static List<String> _scopeLimits(Map<String, Object?> coverage) => [
    if (coverage['status'] == 'unavailable')
      'Effective configuration or scoped discovery could not be loaded.',
    if (coverage['status'] != 'unavailable' &&
        (coverage['roots'] as List).isEmpty)
      'No infrastructure roots are configured.',
  ];

  static List<Map<String, Object?>> _rows(
    Map<String, Object?>? report,
    String key,
  ) => (report?[key] as List?)?.cast<Map<String, Object?>>() ?? const [];
}
