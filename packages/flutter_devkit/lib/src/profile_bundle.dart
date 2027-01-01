import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'changes.dart';
import 'maintenance.dart';
import 'profiles.dart';
import 'project.dart';
import 'security.dart';
import 'snapshot_reader.dart';

typedef _BundleMember = ({String path, String sha256});
typedef ProfileBundleInstallPlan = ({
  Map<String, Object?> report,
  Map<String, List<int>> files,
  String receiptPath,
});
const _maxResources = 128;
final _license = RegExp(r'^[A-Za-z0-9][A-Za-z0-9 .+()-]{0,127}(?![\s\S])');

/// Validates an explicitly selected local bundle and reports import evidence.
final class ProfileBundleInspection {
  ProfileBundleInspection(this.project);

  final Project project;

  static const _invalid = FormatException(
    'Invalid, unavailable, or inconsistent local profile bundle.',
  );
  static final _digest = RegExp(r'^[0-9a-f]{64}(?![\s\S])');

  Map<String, Object?> inspect(String descriptorPath) =>
      _inspect(descriptorPath, ProfileCatalog(project).bundleManifestEvidence);

  /// Reports install inputs and exact proposed destinations without writes.
  Map<String, Object?> previewInstall(
    String descriptorPath, {
    required Iterable<String> protectedPaths,
  }) => installPlan(descriptorPath, protectedPaths: protectedPaths).report;

  /// Captures verified install bytes with resource files before the profile.
  ProfileBundleInstallPlan installPlan(
    String descriptorPath, {
    required Iterable<String> protectedPaths,
  }) {
    final capture = _InstallPlanCapture(project, protectedPaths);
    final evidence = _inspect(
      descriptorPath,
      capture.profile,
      captureResource: capture.resource,
    );
    return capture.plan(evidence);
  }

  /// Captures a reviewed install plan from one exact project's Git commit.
  Future<ProfileBundleInstallPlan> installCommitPlan(
    String descriptorPath,
    String commit, {
    required Iterable<String> protectedPaths,
  }) async {
    final capture = _InstallPlanCapture(project, protectedPaths);
    final evidence = await _inspectCommit(
      descriptorPath,
      commit,
      capture.profile,
      captureResource: capture.resource,
    );
    return capture.plan(evidence);
  }

  Map<String, Object?> _inspect(
    String descriptorPath,
    Map<String, Object?> Function(List<int>) manifestEvidence, {
    void Function(String, List<int>)? captureResource,
  }) {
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
      final (:license, :profile, resources: resourceMembers) = _parseDescriptor(
        descriptorPath,
        descriptor.record,
      );

      final directory = p.posix.dirname(descriptorPath);
      var remaining = maxProjectDocumentBytes;
      Map<String, Object?> read(
        _BundleMember member, {
        Map<String, Object?> Function(List<int>)? manifestEvidence,
      }) {
        final relative = directory == '.'
            ? member.path
            : '$directory/${member.path}';
        final observed = _readMember(project, relative, remaining, _invalid);
        if (observed.sha256 != member.sha256) throw _invalid;
        final bytes = observed.bytes;
        remaining -= bytes.length;
        if (manifestEvidence == null) captureResource?.call(member.path, bytes);
        return {
          'path': member.path,
          'sha256': observed.sha256,
          'bytes': bytes.length,
          if (manifestEvidence != null) ...manifestEvidence(bytes),
        };
      }

      final profileEvidence = read(profile, manifestEvidence: manifestEvidence);
      return _report(descriptor.sha256, profileEvidence, [
        for (final member in resourceMembers) read(member),
      ], license);
    } on FormatException {
      throw _invalid;
    } on FileSystemException {
      throw _invalid;
    } on StackOverflowError {
      throw _invalid;
    }
  }

  /// Inspects raw regular Git blobs without using the index or worktree.
  Future<Map<String, Object?>> inspectCommit(
    String descriptorPath,
    String commit,
  ) => _inspectCommit(
    descriptorPath,
    commit,
    ProfileCatalog(project).bundleManifestEvidence,
  );

  Future<Map<String, Object?>> _inspectCommit(
    String descriptorPath,
    String commit,
    Map<String, Object?> Function(List<int>) manifestEvidence, {
    void Function(String, List<int>)? captureResource,
  }) async {
    try {
      final read = await MaintenanceService(project)
          .committedBlobReader(commit);
      final descriptor = await read(descriptorPath, maxProjectDocumentBytes);
      final (:license, :profile, :resources) = _parseDescriptor(
        descriptorPath,
        decodeProjectYamlObject(
          descriptor.bytes,
          'Profile bundle descriptor',
          boundExpandedText: true,
        ),
      );
      final directory = p.posix.dirname(descriptorPath);
      var remaining = maxProjectDocumentBytes;
      Future<Map<String, Object?>> memberEvidence(_BundleMember member) async {
        final relative = directory == '.'
            ? member.path
            : '$directory/${member.path}';
        final blob = await read(relative, remaining);
        final observed = sha256.convert(blob.bytes).toString();
        if (observed != member.sha256) throw _invalid;
        remaining -= blob.bytes.length;
        final isProfile = member == profile;
        if (!isProfile) captureResource?.call(member.path, blob.bytes);
        return {
          'path': member.path,
          'sha256': observed,
          'bytes': blob.bytes.length,
          'git_blob': blob.id,
          if (isProfile) ...manifestEvidence(blob.bytes),
        };
      }

      final profileEvidence = await memberEvidence(profile);
      final resourceEvidence = [
        for (final member in resources) await memberEvidence(member),
      ];
      return {
        ..._report(
          sha256.convert(descriptor.bytes).toString(),
          profileEvidence,
          resourceEvidence,
          license,
        ),
        'source': 'git_commit',
        'source_path': descriptorPath,
        'git_commit': commit.toLowerCase(),
        'git_descriptor_blob': descriptor.id,
      };
    } on FormatException {
      throw _invalid;
    } on FileSystemException {
      throw _invalid;
    } on ProcessException {
      throw _invalid;
    } on TimeoutException {
      throw _invalid;
    } on StackOverflowError {
      throw _invalid;
    }
  }

  static ({
    String? license,
    _BundleMember profile,
    List<_BundleMember> resources,
  })
  _parseDescriptor(String descriptorPath, Map<String, Object?> document) {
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
        resources.length > _maxResources ||
        (document.containsKey('license') &&
            (license is! String || !_license.hasMatch(license)))) {
      throw _invalid;
    }
    final profile = _member(document['profile']);
    final resourceMembers = resources.map(_member).toList();
    _checkBundlePaths([
      p.posix.basename(descriptorPath),
      profile.path,
      ...resourceMembers.map((member) => member.path),
    ], _invalid);
    return (
      license: license as String?,
      profile: profile,
      resources: resourceMembers,
    );
  }

  static Map<String, Object?> _report(
    String descriptorDigest,
    Map<String, Object?> profile,
    List<Map<String, Object?>> resources,
    String? license,
  ) => {
    'status': profile['destination_status'] == 'occupied'
        ? 'collision'
        : 'available',
    'schema_version': 1,
    'descriptor_sha256': descriptorDigest,
    'profile': profile,
    'resources': resources,
    if (license != null) 'license': license,
  };

  static _BundleMember _member(Object? value) {
    if (value is! Map || value.length != 2) throw _invalid;
    final path = value['path'];
    final checksum = value['sha256'];
    if (path is! String || checksum is! String || !_digest.hasMatch(checksum)) {
      throw _invalid;
    }
    return (path: path, sha256: checksum);
  }
}

final class _InstallPlanCapture {
  _InstallPlanCapture(Project project, Iterable<String> protectedPaths)
    : _catalog = ProfileCatalog(project),
      _create = CreateFiles(project, protectedPaths: protectedPaths);

  final ProfileCatalog _catalog;
  final CreateFiles _create;
  final _payload = <String, List<int>>{};
  late final List<int> _normalized;

  Map<String, Object?> profile(List<int> bytes) {
    final manifest = _catalog.bundleManifest(bytes);
    _normalized = utf8.encode(manifest.normalized);
    if (_normalized.length > maxProjectDocumentBytes) {
      throw ProfileBundleInspection._invalid;
    }
    return {
      'id': manifest.id,
      'version': manifest.version,
      'destination': manifest.destination,
      'destination_status': _status(manifest.destination),
      'normalized_sha256': sha256.convert(_normalized).toString(),
      'normalized_bytes': _normalized.length,
      ...manifest.sdk,
    };
  }

  void resource(String path, List<int> bytes) => _payload[path] = bytes;

  ProfileBundleInstallPlan plan(Map<String, Object?> evidence) {
    final profile = evidence['profile'] as Map<String, Object?>;
    final identity = '${profile['id']}/${profile['version']}';
    final resourceRoot = '.devkit/profile-resources/$identity';
    final receiptPath = '.devkit/profile-installs/$identity.json';
    final resources = <Map<String, Object?>>[];
    for (final resource
        in evidence['resources'] as List<Map<String, Object?>>) {
      final destination = '$resourceRoot/${resource['path']}';
      resources.add({
        ...resource,
        'destination': destination,
        'destination_status': _status(destination),
      });
    }
    resources.sort(
      (a, b) => (a['path'] as String).compareTo(b['path'] as String),
    );
    final receiptStatus = _status(receiptPath);
    final available =
        receiptStatus == 'available' &&
        [
          profile,
          ...resources,
        ].every((member) => member['destination_status'] == 'available');
    return (
      report: {
        ...evidence,
        'status': available ? 'preview' : 'blocked',
        'dry_run': true,
        'resources': resources,
        'receipt_path': receiptPath,
        'receipt_status': receiptStatus,
        'trust_status': 'pending',
        'compatibility_status': 'pending',
      },
      files: {
        for (final resource in resources)
          resource['destination'] as String: _payload[resource['path']]!,
        profile['destination'] as String: _normalized,
      },
      receiptPath: receiptPath,
    );
  }

  String _status(String destination) {
    try {
      return _create.destinationStatus(destination).name;
    } on FormatException {
      return 'unsafe';
    } on FileSystemException {
      return 'unsafe';
    }
  }
}

/// Plans a portable local copy of one installed profile and selected assets.
final class ProfileBundleExport {
  ProfileBundleExport(this.project);

  final Project project;

  static const _memberPath = 'profile.json';
  static const _invalid = FormatException(
    'Invalid local profile bundle export input or unreadable resource.',
  );
  static const _credential = FormatException(
    'A selected bundle path or member contains a recognized credential shape.',
  );

  ({Map<String, List<int>> files, String descriptorSha256}) plan(
    String id,
    String version,
    String descriptorPath,
    List<String> resources, {
    String? license,
  }) {
    if (!const {
          '.json',
          '.yaml',
          '.yml',
        }.contains(p.posix.extension(descriptorPath).toLowerCase()) ||
        resources.length > _maxResources ||
        (license != null && !_license.hasMatch(license))) {
      throw _invalid;
    }
    if ([
      descriptorPath,
      ...resources,
      if (license != null) license,
    ].any(containsRecognizedCredential)) {
      throw _credential;
    }
    project.resolve(descriptorPath);
    final orderedResources = resources.toList()..sort();
    _checkBundlePaths([
      p.posix.basename(descriptorPath),
      _memberPath,
      ...orderedResources,
    ], _invalid);

    final directory = p.posix.dirname(descriptorPath);
    String destination(String path) =>
        directory == '.' ? path : '$directory/$path';
    final profilePath = destination(_memberPath);
    final profileText = ProfileCatalog(project)
        .exportManifest(id, version, profilePath)[profilePath]!;
    if (containsRecognizedCredential(profileText)) throw _credential;
    final profileBytes = utf8.encode(profileText);
    final files = <String, List<int>>{profilePath: profileBytes};
    final resourceRecords = <Map<String, String>>[];
    var remaining = maxProjectDocumentBytes - profileBytes.length;
    for (final path in orderedResources) {
      final observed = _readMember(project, path, remaining, _invalid);
      if (containsRecognizedCredential(
        utf8.decode(observed.bytes, allowMalformed: true),
      )) {
        throw _credential;
      }
      files[destination(path)] = observed.bytes;
      remaining -= observed.bytes.length;
      resourceRecords.add({'path': path, 'sha256': observed.sha256});
    }
    final descriptor = {
      'schema_version': 1,
      'profile': {
        'path': _memberPath,
        'sha256': sha256.convert(profileBytes).toString(),
      },
      'resources': resourceRecords,
      if (license != null) 'license': license,
    };
    final descriptorBytes = utf8.encode(
      '${const JsonEncoder.withIndent('  ').convert(descriptor)}\n',
    );
    if (descriptorBytes.length > maxProjectDocumentBytes) throw _invalid;
    files[descriptorPath] = descriptorBytes;
    return (
      files: files,
      descriptorSha256: sha256.convert(descriptorBytes).toString(),
    );
  }
}

({List<int> bytes, String sha256}) _readMember(
  Project project,
  String path,
  int maxBytes,
  FormatException invalid,
) {
  final observed = readSnapshotRecord(
    project,
    path,
    (bytes) => {'content': bytes},
    invalid,
    maxBytes: maxBytes,
  );
  return (
    bytes: observed.record['content'] as List<int>,
    sha256: observed.sha256,
  );
}

void _checkBundlePaths(Iterable<String> paths, FormatException invalid) {
  final names = <String>{};
  final parents = <String, String>{};
  for (final path in paths) {
    final parts = validateRelativePath(path);
    final key = path.toLowerCase();
    if (!names.add(key) || parents.containsKey(key)) throw invalid;
    var parent = '';
    for (final part in parts.take(parts.length - 1)) {
      parent = parent.isEmpty ? part : '$parent/$part';
      final parentKey = parent.toLowerCase();
      final spelling = parents.putIfAbsent(parentKey, () => parent);
      if (spelling != parent || names.contains(parentKey)) throw invalid;
    }
  }
}
