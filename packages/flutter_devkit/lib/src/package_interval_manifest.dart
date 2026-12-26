import 'dart:convert';
import 'dart:io';

import 'project.dart';
import 'security.dart';
import 'semantic_version.dart';
import 'snapshot_reader.dart';

/// An explicit selection of local package interval evidence for upgrade plans.
final class PackageIntervalManifest {
  PackageIntervalManifest._(this.path, this.sha256, this.intervals);

  static const _invalid = FormatException(
    'Invalid or unavailable package interval manifest.',
  );
  static const _rowKeys = {'listing', 'from', 'to', 'guidance'};

  final String path;
  final String sha256;
  final List<({String listing, String from, String to, List<String> guidance})>
  intervals;

  static PackageIntervalManifest load(Project project, String path) {
    try {
      if (containsRecognizedCredential(path)) throw _invalid;
      final snapshot = readSnapshotRecord(
        project,
        path,
        (bytes) {
          if (containsRecognizedCredential(utf8.decode(bytes))) throw _invalid;
          return decodeProjectYamlObject(
            bytes,
            'Package interval manifest',
            boundExpandedText: true,
          );
        },
        _invalid,
        maxBytes: 64 * 1024,
      );
      final document = snapshot.record;
      final schemaVersion = document['schema_version'];
      final rows = document['intervals'];
      if (document.length != 2 ||
          schemaVersion is! int ||
          schemaVersion != 1 ||
          rows is! List ||
          rows.isEmpty ||
          rows.length > 16) {
        throw _invalid;
      }

      final seen = <(String, String, String)>{};
      final intervals =
          <({String listing, String from, String to, List<String> guidance})>[];
      var guidanceRemaining = 64;
      for (final row in rows) {
        if (row is! Map || row.keys.any((key) => !_rowKeys.contains(key))) {
          throw _invalid;
        }
        final listing = row['listing'];
        final from = row['from'];
        final to = row['to'];
        final rawGuidance = row.containsKey('guidance')
            ? row['guidance']
            : const <String>[];
        if (listing is! String ||
            from is! String ||
            to is! String ||
            !_isVersion(from) ||
            !_isVersion(to) ||
            !seen.add((listing, from, to)) ||
            rawGuidance is! List ||
            rawGuidance.length > guidanceRemaining) {
          throw _invalid;
        }
        final guidance = stringList(rawGuidance, 'Package interval guidance');
        guidanceRemaining -= guidance.length;
        for (final input in [listing, ...guidance]) {
          if (containsRecognizedCredential(input)) throw _invalid;
          project.resolve(input);
        }
        intervals.add((
          listing: listing,
          from: from,
          to: to,
          guidance: List.unmodifiable(guidance),
        ));
      }
      return PackageIntervalManifest._(
        path,
        snapshot.sha256,
        List.unmodifiable(intervals),
      );
    } on FormatException {
      throw _invalid;
    } on FileSystemException {
      throw _invalid;
    } on StackOverflowError {
      throw _invalid;
    }
  }

  static bool _isVersion(String value) =>
      value.length <= 64 &&
      isExactSemanticVersion(value) &&
      !containsRecognizedCredential(value);
}
