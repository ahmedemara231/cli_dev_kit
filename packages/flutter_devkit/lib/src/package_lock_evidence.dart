import 'project.dart';
import 'pub_package_metadata.dart';
import 'security.dart';
import 'semantic_version.dart';
import 'snapshot_reader.dart';

/// Observes recorded package versions independently of target resolution.
final class PackageLockEvidence {
  PackageLockEvidence._(
    this.status,
    this._relativePath, [
    this.sha256,
    this._packages,
  ]);

  static const path = 'pubspec.lock';
  static const _unreadable = FormatException('Unavailable package lockfile.');

  final String status;
  final String? sha256;
  final String _relativePath;
  final Map? _packages;

  static PackageLockEvidence observe(
    Project project,
    String pathStatus, {
    String relativePath = path,
  }) {
    if (pathStatus != 'present') {
      return PackageLockEvidence._(pathStatus, relativePath);
    }
    final ({Map<String, Object?> record, String sha256}) snapshot;
    try {
      snapshot = readSnapshotRecord(
        project,
        relativePath,
        (bytes) => {'content': bytes},
        _unreadable,
      );
    } on FormatException {
      return PackageLockEvidence._('unavailable', relativePath);
    }
    try {
      final document = decodeProjectYamlObject(
        snapshot.record['content'] as List<int>,
        'Package lockfile',
        boundExpandedText: true,
      );
      final packages = document['packages'];
      return packages is Map
          ? PackageLockEvidence._(
              'observed',
              relativePath,
              snapshot.sha256,
              packages,
            )
          : PackageLockEvidence._('invalid', relativePath);
    } on FormatException {
      return PackageLockEvidence._('invalid', relativePath);
    } on StackOverflowError {
      return PackageLockEvidence._('invalid', relativePath);
    }
  }

  Map<String, Object?> report() => {
    'path': _relativePath,
    'status': status,
    if (sha256 != null) 'sha256': sha256,
  };

  Map<String, Object?> package(String name, Iterable<Map> reviewedReleases) {
    final (status, entry, version) = _packageEntry(name);
    if (entry == null || version == null) return {'status': status};
    final source = _source(name, entry);
    final review = reviewedReleases
        .where((release) => release['version'] == version)
        .firstOrNull;
    return {
      'status': status,
      'version': version,
      'source': source,
      'changelog_status': source == 'pub_dev'
          ? (review?['status'] ?? 'review_unavailable')
          : 'source_unmatched',
    };
  }

  Map<String, Object?> pubPackageMatch(
    String name,
    String expectedVersion, {
    String? expectedArchiveDigest,
  }) {
    final (status, entry, version) = _packageEntry(name);
    if (entry == null || version == null) return {'status': status};
    final source = _source(name, entry);
    final description = entry['description'];
    final digest = description is Map ? description['sha256'] : null;
    return {
      'locked_version': version,
      'source': source,
      'status': switch (digest) {
        _ when source != 'pub_dev' => 'source_unmatched',
        _ when version != expectedVersion => 'version_unmatched',
        _ when expectedArchiveDigest == null => 'matched',
        null => 'digest_unavailable',
        _ when !isPubArchiveDigest(digest) => 'digest_invalid',
        _ when digest != expectedArchiveDigest => 'digest_mismatch',
        _ => 'matched',
      },
    };
  }

  (String, Map?, String?) _packageEntry(String name) {
    final packages = _packages;
    if (packages == null) return ('lockfile_unavailable', null, null);
    if (!packages.containsKey(name)) return ('not_recorded', null, null);
    final entry = packages[name];
    final version = entry is Map ? entry['version'] : null;
    if (entry is! Map ||
        version is! String ||
        version.length > 128 ||
        !isExactSemanticVersion(version) ||
        containsRecognizedCredential(version)) {
      return ('invalid_entry', null, null);
    }
    return ('recorded', entry, version);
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
