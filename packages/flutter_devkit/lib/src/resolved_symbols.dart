/// Selects exact public declaration names or resolved qualified identities.
Iterable<Map<String, Object?>> matchResolvedSymbols(
  Map<String, Object?> discovery,
  String query, {
  String? kind,
}) => (discovery['symbols'] as List).cast<Map<String, Object?>>().where(
  (symbol) =>
      (kind == null || symbol['kind'] == kind) &&
      (symbol['id'] == query || symbol['name'] == query),
);
