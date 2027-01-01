/// A read-only observation of the selected project's Git scope.
typedef ScopedGitObservation = ({String status, String? head});

final _commit = RegExp(r'^(?:[0-9a-f]{40}|[0-9a-f]{64})(?![\s\S])');

Map<String, Object?>? capturedGitProvenance(
  ScopedGitObservation? before,
  ScopedGitObservation? after,
) {
  if (before == null || after == null) return null;
  return {
    'status': before == after ? after.status : 'changed',
    if (before.head == after.head && after.head != null) 'head': after.head,
  };
}

Map<String, Object?> validateGitProvenance(
  Object? raw,
  FormatException invalid,
) {
  if (raw is! Map<String, Object?> ||
      raw.keys.any((key) => key != 'status' && key != 'head')) {
    throw invalid;
  }
  final status = raw['status'];
  final head = raw['head'];
  if (!const {'clean', 'dirty', 'changed', 'unavailable'}.contains(status) ||
      (raw.containsKey('head') &&
          (head is! String || !_commit.hasMatch(head))) ||
      ((status == 'clean' || status == 'dirty') && head == null)) {
    throw invalid;
  }
  return {'status': status, if (head != null) 'head': head};
}
