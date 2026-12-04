import 'project.dart';
import 'pub_package_metadata.dart';
import 'security.dart';
import 'semantic_version.dart';
import 'snapshot_reader.dart';

typedef _LockEntry = ({
  String status,
  String? version,
  String? source,
  String? archiveDigest,
  String? archiveDigestStatus,
});

typedef _LockedSdkConstraint = ({
  String status,
  String? constraint,
  String? source,
});

/// Observes recorded package versions independently of target resolution.
final class PackageLockEvidence {
  PackageLockEvidence._(
    this.status,
    this._relativePath, [
    this.sha256,
    this._packages,
    this._sdkConstraints = const {},
  ]);

  static const path = 'pubspec.lock';
  static const _unreadable = FormatException('Unavailable package lockfile.');
  static const _maxComparedPackages = 1024;
  static final _packageName = RegExp(r'^[a-z_][a-z0-9_]{0,63}(?![\s\S])');

  final String status;
  final String? sha256;
  final String _relativePath;
  final Map? _packages;
  final Map<String, _LockedSdkConstraint> _sdkConstraints;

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
              _readSdkConstraints(document),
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

  /// Observes a recorded SDK constraint separately from any SDK installation.
  ({String status, String? constraint, String? source}) sdkConstraint(
    String sdk,
  ) =>
      _sdkConstraints[sdk] ??
      (
        status: _packages == null ? 'lockfile_unavailable' : 'not_recorded',
        constraint: null,
        source: null,
      );

  static Map<String, _LockedSdkConstraint> _readSdkConstraints(
    Map<String, Object?> document,
  ) {
    final sdks = document['sdks'];
    if (document.containsKey('sdks') && sdks is! Map) {
      const invalid = (
        status: 'invalid_constraint',
        constraint: null,
        source: 'sdks',
      );
      return const {'dart': invalid, 'flutter': invalid};
    }
    return {
      if (sdks is Map && sdks.containsKey('dart'))
        'dart': _recordedSdkConstraint(sdks['dart'], 'sdks')
      else if (document.containsKey('sdk'))
        'dart': _recordedSdkConstraint(document['sdk'], 'legacy_sdk'),
      if (sdks is Map && sdks.containsKey('flutter'))
        'flutter': _recordedSdkConstraint(sdks['flutter'], 'sdks'),
    };
  }

  static _LockedSdkConstraint _recordedSdkConstraint(
    Object? value,
    String source,
  ) {
    final constraint = parseBoundedSdkConstraint(value)?.text;
    return (
      status: constraint == null ? 'invalid_constraint' : 'recorded',
      constraint: constraint,
      source: source,
    );
  }

  /// Compares recorded changes and identifies where package evidence is needed.
  Map<String, Object?> compareWith(PackageLockEvidence candidate) {
    final rows = <Map<String, Object?>>[];
    var compared = 0;
    var changed = 0;
    var unchanged = 0;
    var unverified = 0;

    Map<String, Object?> result({String? reason}) => {
      'baseline': report(),
      'candidate': candidate.report(),
      'status': reason == null && unverified == 0 ? 'observed' : 'partial',
      if (reason != null) 'reason': reason,
      'packages': rows,
      'counts': {
        'compared': compared,
        'changed': changed,
        'unchanged': unchanged,
        'unverified': unverified,
      },
    };

    final baselinePackages = _packages;
    final candidatePackages = candidate._packages;
    if (baselinePackages == null || candidatePackages == null) {
      return result(reason: 'lockfile_unavailable');
    }
    if (baselinePackages.length > _maxComparedPackages ||
        candidatePackages.length > _maxComparedPackages) {
      return result(reason: 'limit_exceeded');
    }
    final names = <Object?>{
      ...baselinePackages.keys,
      ...candidatePackages.keys,
    };
    if (names.length > _maxComparedPackages) {
      return result(reason: 'limit_exceeded');
    }
    final sortedNames =
        names
            .whereType<String>()
            .where(
              (name) =>
                  _packageName.hasMatch(name) &&
                  !containsRecognizedCredential(name),
            )
            .toList()
          ..sort();
    compared = sortedNames.length;
    unverified = names.length - compared;

    for (final name in sortedNames) {
      final before = _comparisonEntry(name);
      final after = candidate._comparisonEntry(name);
      final bothRecorded = before.version != null && after.version != null;
      final bothPublic =
          before.source == 'pub_dev' && after.source == 'pub_dev';
      final added = before.status == 'not_recorded' && after.version != null;
      final removed = before.version != null && after.status == 'not_recorded';
      final versionChanged = bothRecorded && before.version != after.version;
      final sourceChanged = bothRecorded && before.source != after.source;
      final comparableDigests =
          bothPublic &&
          !versionChanged &&
          before.archiveDigest != null &&
          after.archiveDigest != null;
      final digestChanged =
          comparableDigests && before.archiveDigest != after.archiveDigest;
      final changes = [
        if (added) 'added',
        if (removed) 'removed',
        if (versionChanged) 'version_changed',
        if (sourceChanged) 'source_changed',
        if (digestChanged) 'archive_digest_changed',
      ];
      final evidenceStatus = switch ((before.status, after.status)) {
        ('invalid_entry', _) || (_, 'invalid_entry') => 'entry_unverified',
        ('not_recorded', _) when after.source == 'pub_dev' => 'package_added',
        (_, 'not_recorded') when before.source == 'pub_dev' =>
          'package_removed',
        _ when !bothPublic => 'source_unverified',
        _ when versionChanged => 'interval_review_required',
        _ when !comparableDigests => 'digest_unverified',
        _ when digestChanged => 'archive_digest_changed',
        _ => null,
      };
      if (evidenceStatus == null) {
        unchanged++;
        continue;
      }
      if (changes.isNotEmpty) changed++;
      if (evidenceStatus == 'entry_unverified' ||
          evidenceStatus == 'source_unverified' ||
          evidenceStatus == 'digest_unverified') {
        unverified++;
      }
      rows.add({
        'name': name,
        'baseline': _entryReport(before),
        'candidate': _entryReport(after),
        'changes': changes,
        'evidence_status': evidenceStatus,
      });
    }
    return result();
  }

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
    final digest = _archiveDigest(entry);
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

  _LockEntry _comparisonEntry(String name) {
    final (status, entry, version) = _packageEntry(name);
    final source = entry == null ? null : _source(name, entry);
    final digest = source == 'pub_dev' ? _archiveDigest(entry!) : null;
    final validDigest = isPubArchiveDigest(digest) ? digest as String : null;
    return (
      status: status,
      version: version,
      source: source,
      archiveDigest: validDigest,
      archiveDigestStatus: switch (source) {
        'pub_dev' when validDigest != null => 'recorded',
        'pub_dev' when digest != null => 'invalid',
        'pub_dev' => 'unavailable',
        _ => null,
      },
    );
  }

  static Map<String, Object?> _entryReport(_LockEntry entry) => {
    'status': entry.status,
    if (entry.version != null) 'version': entry.version,
    if (entry.source != null) 'source': entry.source,
    if (entry.archiveDigestStatus != null)
      'archive_digest_status': entry.archiveDigestStatus,
  };

  static Object? _archiveDigest(Map entry) {
    final description = entry['description'];
    return description is Map ? description['sha256'] : null;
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
