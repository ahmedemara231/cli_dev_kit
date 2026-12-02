import 'dart:io';

import 'package:path/path.dart' as p;

import 'profiles.dart';
import 'project.dart';
import 'snapshot_reader.dart';

typedef _BundleMember = ({String path, String sha256});

/// Validates an explicitly selected local bundle and reports import evidence.
final class ProfileBundleInspection {
  ProfileBundleInspection(this.project);

  final Project project;

  static const _invalid = FormatException(
    'Invalid, unavailable, or inconsistent local profile bundle.',
  );
  static final _digest = RegExp(r'^[0-9a-f]{64}(?![\s\S])');
  static final _license = RegExp(
    r'^[A-Za-z0-9][A-Za-z0-9 .+()-]{0,127}(?![\s\S])',
  );

  Map<String, Object?> inspect(String descriptorPath) {
    try {
      final descriptor = readSnapshotRecord(
        project,
        descriptorPath,
        (bytes) => decodeProjectYamlObject(
          bytes,
          'Profile bundle descriptor',
          boundExpandedText: true,
        ),
        _invalid,
      );
      final document = descriptor.record;
      final license = document['license'];
      final resources = document['resources'];
      if (document['schema_version'] is! int ||
          document['schema_version'] != 1 ||
          document.keys.any(
            (key) => !const {
              'schema_version',
              'profile',
              'resources',
              'license',
            }.contains(key),
          ) ||
          resources is! List ||
          resources.length > 128 ||
          (document.containsKey('license') &&
              (license is! String || !_license.hasMatch(license)))) {
        throw _invalid;
      }
      final profile = _member(document['profile']);
      final resourceMembers = resources.map(_member).toList();
      _checkPaths([
        p.posix.basename(descriptorPath),
        profile.path,
        ...resourceMembers.map((member) => member.path),
      ]);

      final directory = p.posix.dirname(descriptorPath);
      var remaining = maxProjectDocumentBytes;
      Map<String, Object?> read(
        _BundleMember member, {
        Map<String, Object?> Function(List<int>)? manifestEvidence,
      }) {
        final relative = directory == '.'
            ? member.path
            : '$directory/${member.path}';
        final observed = readSnapshotRecord(
          project,
          relative,
          (bytes) => {'content': bytes},
          _invalid,
          maxBytes: remaining,
        );
        if (observed.sha256 != member.sha256) throw _invalid;
        final bytes = observed.record['content'] as List<int>;
        remaining -= bytes.length;
        return {
          'path': member.path,
          'sha256': observed.sha256,
          'bytes': bytes.length,
          if (manifestEvidence != null) ...manifestEvidence(bytes),
        };
      }

      final profileEvidence = read(
        profile,
        manifestEvidence: ProfileCatalog(project).bundleManifestEvidence,
      );
      return {
        'status': profileEvidence['destination_status'] == 'occupied'
            ? 'collision'
            : 'available',
        'schema_version': 1,
        'descriptor_sha256': descriptor.sha256,
        'profile': profileEvidence,
        'resources': [for (final member in resourceMembers) read(member)],
        if (license != null) 'license': license,
      };
    } on FormatException {
      throw _invalid;
    } on FileSystemException {
      throw _invalid;
    } on StackOverflowError {
      throw _invalid;
    }
  }

  static _BundleMember _member(Object? value) {
    if (value is! Map || value.length != 2) throw _invalid;
    final path = value['path'];
    final checksum = value['sha256'];
    if (path is! String || checksum is! String || !_digest.hasMatch(checksum)) {
      throw _invalid;
    }
    return (path: path, sha256: checksum);
  }

  static void _checkPaths(Iterable<String> paths) {
    final names = <String>{};
    final parents = <String, String>{};
    for (final path in paths) {
      final parts = validateRelativePath(path);
      final key = path.toLowerCase();
      if (!names.add(key) || parents.containsKey(key)) throw _invalid;
      var parent = '';
      for (final part in parts.take(parts.length - 1)) {
        parent = parent.isEmpty ? part : '$parent/$part';
        final parentKey = parent.toLowerCase();
        final spelling = parents.putIfAbsent(parentKey, () => parent);
        if (spelling != parent || names.contains(parentKey)) throw _invalid;
      }
    }
  }
}
