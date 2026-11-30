/// Produces compact counts from the configured resolved discovery scope.
final class ProjectInspection {
  static Map<String, Object?> summarize(Map<String, Object?>? discovery) {
    final roots = (discovery?['roots'] as List?)?.cast<String>() ?? const [];
    final units = _rows(discovery, 'library_units');
    final symbols = _rows(discovery, 'symbols');
    final roles = _rows(discovery, 'roles');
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
      'counts': {
        'libraries': {for (final unit in units) unit['library_uri']}.length,
        'source_files': {for (final unit in units) unit['source']}.length,
        'public_declarations': {
          for (final symbol in symbols) (symbol['id'], symbol['source']),
        }.length,
        'roles': roles.length,
      },
      'finding_counts': {
        for (final status in statuses) status: countsByStatus[status],
      },
      'limitations': [
        'Counts describe successfully resolved files and public declarations in the configured roots.',
        'Libraries are counted by resolved URI. Different package contexts can reuse an identity.',
        if (discovery == null)
          'Effective configuration or scoped discovery could not be loaded.',
        if (discovery != null && roots.isEmpty)
          'No infrastructure roots are configured.',
      ],
    };
  }

  static List<Map<String, Object?>> _rows(
    Map<String, Object?>? report,
    String key,
  ) => (report?[key] as List?)?.cast<Map<String, Object?>>() ?? const [];
}
