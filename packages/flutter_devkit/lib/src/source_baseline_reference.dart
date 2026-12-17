import 'git_provenance.dart';

final _identifier = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*(?![\s\S])');
final _digest = RegExp(r'^[a-f0-9]{64}(?![\s\S])');

/// Validates a source baseline reference against an observed clean graph HEAD.
Map<String, Object?> validateSourceBaselineReference(
  Object? raw, {
  required Map<String, Object?>? git,
  required FormatException invalid,
}) {
  if (raw is! Map<String, Object?> || raw.length != 3) throw invalid;
  final id = raw['id'];
  final digest = raw['sha256'];
  if (id is! String ||
      !_identifier.hasMatch(id) ||
      digest is! String ||
      !_digest.hasMatch(digest)) {
    throw invalid;
  }
  final head = validateGitProvenance({
    'status': 'clean',
    'head': raw['head'],
  }, invalid)['head'];
  if (git?['status'] != 'clean' || git?['head'] != head) throw invalid;
  return {'id': id, 'sha256': digest, 'head': head};
}
