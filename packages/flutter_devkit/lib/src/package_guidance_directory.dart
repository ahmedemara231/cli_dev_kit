import 'dart:io';

import 'project.dart';
import 'pub_package_metadata.dart';
import 'sdk_guidance_capture.dart';
import 'security.dart';
import 'semantic_version.dart';

/// Selects exact local package captures for recorded pub.dev version changes.
abstract final class PackageGuidanceDirectory {
  static const _maxPackages = 16;
  static const _maxArchives = 64;
  static const _invalid = FormatException(
    'Expected a safe project-local package guidance directory.',
  );

  static ({List<Map<String, Object?>> ranges, Map<String, Object?> report})
  load(Project project, String directory, Map<String, Object?> comparison) {
    _validate(project, directory);
    final changes = comparison['packages'] as List<Map<String, Object?>>;
    final candidates = changes
        .where((row) => row['evidence_status'] == 'interval_review_required')
        .toList();
    final omitted = candidates.length > _maxPackages
        ? candidates.length - _maxPackages
        : 0;
    final reports = <Map<String, Object?>>[];
    final ranges = <Map<String, Object?>>[];
    var archivesRemaining = _maxArchives;

    for (final row in candidates.take(_maxPackages)) {
      final name = row['name'] as String;
      final from = (row['baseline'] as Map)['version'] as String;
      final to = (row['candidate'] as Map)['version'] as String;
      final evidence = <String, Object?>{'name': name, 'from': from, 'to': to};
      reports.add(evidence);
      if (!_pathVersion(from) || !_pathVersion(to)) {
        evidence['status'] = 'unsupported_version';
        continue;
      }
      final listingPath = '$directory/pub-package-$name.json';
      final listing = _read(
        project,
        listingPath,
        sdk: '$pubPackageSourcePrefix$name',
      );
      evidence['listing'] = {'path': listingPath, 'status': listing.status};
      final capture = listing.capture;
      if (capture == null) {
        evidence['status'] = 'listing_unavailable';
        continue;
      }
      final List<Map<String, Object?>> releases;
      try {
        releases =
            capture.replayPackageRange(from: from, to: to)['releases']
                as List<Map<String, Object?>>;
      } on FormatException {
        evidence['status'] = 'range_unavailable';
        continue;
      }

      final archiveEvidence = <Map<String, Object?>>[];
      final archiveReports = <Map<String, Object?>>[];
      evidence['archives'] = archiveEvidence;
      for (final release in [
        ...releases.where((row) => row['role'] != 'intervening'),
        ...releases.where((row) => row['role'] == 'intervening'),
      ]) {
        final version = release['version'] as String;
        final archive = release['archive'];
        if (archive is! Map || archive['sha256'] == null) {
          archiveEvidence.add({
            'version': version,
            'status': 'metadata_unavailable',
          });
          continue;
        }
        if (!_pathVersion(version)) {
          archiveEvidence.add({
            'version': version,
            'status': 'unsupported_version',
          });
          continue;
        }
        final path = '$directory/pub-archive-$name-$version.json';
        if (archivesRemaining == 0) {
          archiveEvidence.add({
            'version': version,
            'path': path,
            'status': 'limit_exceeded',
          });
          continue;
        }
        archivesRemaining--;
        final observed = _read(
          project,
          path,
          sdk: '$pubArchiveSourcePrefix$name',
          version: version,
        );
        archiveEvidence.add({
          'version': version,
          'path': path,
          'status': observed.status,
        });
        if (observed.capture case final capture?) {
          archiveReports.add(capture.report);
        }
      }
      final selected = capture.replayPackageRange(
        from: from,
        to: to,
        archives: archiveReports,
      );
      evidence['status'] = selected['status'] == 'available'
          ? 'observed'
          : 'partial';
      ranges.add(selected);
    }

    return (
      ranges: ranges,
      report: {
        'path': directory,
        'status':
            omitted == 0 &&
                comparison['reason'] == null &&
                reports.every((entry) => entry['status'] == 'observed')
            ? 'observed'
            : 'partial',
        'candidates': candidates.length,
        'omitted_count': omitted,
        'packages': reports,
      },
    );
  }

  static void _validate(Project project, String directory) {
    if (containsRecognizedCredential(directory)) throw _invalid;
    try {
      final type = FileSystemEntity.typeSync(
        project.resolve(directory),
        followLinks: false,
      );
      if (type != FileSystemEntityType.directory &&
          type != FileSystemEntityType.notFound) {
        throw _invalid;
      }
    } on FormatException {
      throw _invalid;
    } on FileSystemException {
      throw _invalid;
    }
  }

  static bool _pathVersion(String version) =>
      version.length <= 64 &&
      isExactSemanticVersion(version) &&
      !containsRecognizedCredential(version);

  static ({String status, SdkGuidanceCapture? capture}) _read(
    Project project,
    String path, {
    required String sdk,
    String? version,
  }) {
    try {
      final type = FileSystemEntity.typeSync(
        project.resolve(path),
        followLinks: false,
      );
      if (type == FileSystemEntityType.notFound) {
        return (status: 'missing', capture: null);
      }
      if (type != FileSystemEntityType.file) {
        return (status: 'unavailable', capture: null);
      }
    } on FormatException {
      return (status: 'blocked_path', capture: null);
    } on FileSystemException {
      return (status: 'unavailable', capture: null);
    }
    try {
      final capture = SdkGuidanceCapture.loadPackageRangeEvidence(
        project,
        path,
        retainListing: version == null,
      );
      if (capture.sdk != sdk ||
          (version != null && capture.version != version)) {
        return (status: 'identity_mismatch', capture: null);
      }
      return (status: 'loaded', capture: capture);
    } on FormatException {
      return (status: 'invalid_capture', capture: null);
    } on FileSystemException {
      return (status: 'unavailable', capture: null);
    }
  }
}
