import 'project.dart';
import 'security.dart';
import 'semantic_version.dart';
import 'snapshot_reader.dart';

/// Observes recorded package versions independently of target resolution.
final class PackageLockEvidence {
  PackageLockEvidence._(this.status, [this.sha256, this._packages]);

  static const path = 'pubspec.lock';
  static const _unreadable = FormatException('Unavailable package lockfile.');

  final String status;
  final String? sha256;
  final Map? _packages;

  static PackageLockEvidence observe(Project project, String pathStatus) {
    if (pathStatus != 'present') return PackageLockEvidence._(pathStatus);
    final ({Map<String, Object?> record, String sha256}) snapshot;
    try {
      snapshot = readSnapshotRecord(
        project,
        path,
        (bytes) => {'content': bytes},
        _unreadable,
      );
    } on FormatException {
      return PackageLockEvidence._('unavailable');
    }
    try {
      final document = decodeProjectYamlObject(
        snapshot.record['content'] as List<int>,
        'Package lockfile',
        boundExpandedText: true,
      );
      final packages = document['packages'];
      return packages is Map
          ? PackageLockEvidence._('observed', snapshot.sha256, packages)
          : PackageLockEvidence._('invalid');
    } on FormatException {
      return PackageLockEvidence._('invalid');
    } on StackOverflowError {
      return PackageLockEvidence._('invalid');
    }
  }

  Map<String, Object?> report() => {
    'path': path,
    'status': status,
    if (sha256 != null) 'sha256': sha256,
  };

  Map<String, Object?> package(String name, Iterable<Map> reviewedReleases) {
    final packages = _packages;
    if (packages == null) return const {'status': 'lockfile_unavailable'};
    if (!packages.containsKey(name)) return const {'status': 'not_recorded'};
    final entry = packages[name];
    final version = entry is Map ? entry['version'] : null;
    if (entry is! Map ||
        version is! String ||
        version.length > 128 ||
        !isExactSemanticVersion(version) ||
        containsRecognizedCredential(version)) {
      return const {'status': 'invalid_entry'};
    }
    final source = _source(name, entry);
    final review = reviewedReleases
        .where((release) => release['version'] == version)
        .firstOrNull;
    return {
      'status': 'recorded',
      'version': version,
      'source': source,
      'changelog_status': source == 'pub_dev'
          ? (review?['status'] ?? 'review_unavailable')
          : 'source_unmatched',
    };
  }

  static String _source(String name, Map entry) {
    final source = entry['source'];
    if (source == 'hosted') {
      final description = entry['description'];
      if (description is! Map || description['name'] != name) {
        return 'hosted_unverified';
      }
      final url = description['url'];
      if (url is! String) return 'hosted_unverified';
      if (url == 'https://pub.dev' || url == 'https://pub.dev/') {
        return 'pub_dev';
      }
      final uri = Uri.tryParse(url);
      return uri != null &&
              uri.host.isNotEmpty &&
              (uri.scheme == 'http' || uri.scheme == 'https')
          ? 'alternate_hosted'
          : 'hosted_unverified';
    }
    return switch (source) {
      'git' => 'git',
      'path' => 'path',
      'sdk' => 'sdk',
      _ => 'unknown',
    };
  }
}
