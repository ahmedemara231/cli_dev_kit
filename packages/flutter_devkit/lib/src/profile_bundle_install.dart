import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'changes.dart';
import 'exclusive_file_publication.dart';
import 'profile_bundle.dart';
import 'project.dart';
import 'snapshot_reader.dart';

/// Publishes a reviewed local bundle without replacing an existing entry.
final class ProfileBundleInstallation {
  ProfileBundleInstallation(this.project, {required this.protectedPaths});

  final Project project;
  final List<String> Function() protectedPaths;

  static final _digest = RegExp(r'^[0-9a-f]{64}(?![\s\S])');
  static final _random = Random.secure();
  static const _protected = FormatException(
    'A bundle installation destination is protected.',
  );
  static const _conflict = FormatException(
    'A bundle receipt or destination conflicts with the reviewed bytes.',
  );

  Map<String, Object?> apply(String descriptorPath, String expectedDescriptor) {
    _validateApproval(expectedDescriptor);
    final plan = ProfileBundleInspection(project)
        .installPlan(descriptorPath, protectedPaths: protectedPaths());
    return _apply(plan, expectedDescriptor);
  }

  Future<Map<String, Object?>> applyCommit(
    String descriptorPath,
    String commit,
    String expectedDescriptor,
  ) async {
    _validateApproval(expectedDescriptor);
    final plan = await ProfileBundleInspection(project).installCommitPlan(
      descriptorPath,
      commit,
      protectedPaths: protectedPaths(),
    );
    return _apply(plan, expectedDescriptor);
  }

  static void _validateDigest(String expectedDescriptor) {
    if (!_digest.hasMatch(expectedDescriptor)) {
      throw const FormatException(
        'Expected a lowercase SHA-256 descriptor digest.',
      );
    }
  }

  static void _validateApproval(String expectedDescriptor) {
    _validateDigest(expectedDescriptor);
    if (!isExclusiveFilePublicationSupported) {
      throw const FileSystemException(
        'Profile installation requires native create-only publication.',
      );
    }
  }

  /// Rebuild the expected receipt from the reviewed source, never from paths
  /// in the installed receipt. Inspection does not need an active profile or
  /// native publication support, even if the selected catalog is damaged.
  static Future<Map<String, Object?>> verify(
    Project project,
    String descriptor,
    String expectedDescriptor, {
    String? commit,
  }) async {
    _validateDigest(expectedDescriptor);
    final inspection = ProfileBundleInspection(project);
    final plan = commit == null
        ? inspection.installPlan(descriptor, protectedPaths: const [])
        : await inspection.installCommitPlan(
            descriptor,
            commit,
            protectedPaths: const [],
          );
    final (:approval, :outputs) = _expected(plan, expectedDescriptor);
    final receiptStatus = _compare(project, plan.receiptPath, approval);
    final statuses = {
      for (final entry in outputs.entries)
        entry.key: _compare(project, entry.key, entry.value),
    };
    final matches =
        receiptStatus == 'matches' &&
        statuses.values.every((status) => status == 'matches');
    Map<String, Object?> member(Map<String, Object?> row) => {
      ...row,
      'destination_status': statuses[row['destination']],
    };
    return {
      ...plan.report,
      'status': matches ? 'matches' : 'drift',
      'receipt_status': receiptStatus,
      'profile': member(plan.report['profile'] as Map<String, Object?>),
      'resources': [
        for (final row
            in plan.report['resources'] as List<Map<String, Object?>>)
          member(row),
      ],
    }..remove('dry_run');
  }

  static String _compare(Project project, String path, _Output expected) {
    try {
      final absolute = project.resolve(path);
      final kind = FileSystemEntity.typeSync(absolute, followLinks: false);
      if (kind == FileSystemEntityType.notFound) return 'missing';
      if (kind != FileSystemEntityType.file) return 'unavailable';
      if (File(absolute).lengthSync() != expected.bytes.length) {
        return 'changed';
      }
      final observed = readSnapshotRecord(
        project,
        path,
        (_) => const {},
        _conflict,
        maxBytes: expected.bytes.length,
      );
      return observed.sha256 == expected.digest ? 'matches' : 'changed';
    } on FormatException {
      return 'unavailable';
    } on FileSystemException {
      return 'unavailable';
    }
  }

  static ({_Output approval, Map<String, _Output> outputs}) _expected(
    ProfileBundleInstallPlan plan,
    String expectedDescriptor,
  ) {
    if (plan.report['descriptor_sha256'] != expectedDescriptor) {
      throw const FormatException(
        'Profile bundle descriptor changed after review.',
      );
    }
    final outputs = plan.files.map(
      (path, bytes) => MapEntry(path, (
        bytes: bytes,
        digest: sha256.convert(bytes).toString(),
      )),
    );
    final receiptRecord = {
      'schema_version': 1,
      'descriptor_sha256': expectedDescriptor,
      if (plan.report['source'] == 'git_commit')
        'git_source': _gitSource(plan.report),
      'outputs': outputs.map((path, output) => MapEntry(path, output.digest)),
    };
    final receipt = utf8.encode('${jsonEncode(receiptRecord)}\n');
    if (receipt.length > maxProjectDocumentBytes) {
      throw const FormatException(
        'Profile bundle installation receipt exceeds its size limit.',
      );
    }
    final approval = (
      bytes: receipt,
      digest: sha256.convert(receipt).toString(),
    );
    return (approval: approval, outputs: outputs);
  }

  Map<String, Object?> _apply(
    ProfileBundleInstallPlan plan,
    String expectedDescriptor,
  ) {
    final (:approval, :outputs) = _expected(plan, expectedDescriptor);
    final baseline = _create();
    final receiptState = baseline.destinationStatus(plan.receiptPath);
    if (receiptState == CreateDestinationStatus.occupied) {
      _requirePublished(plan.receiptPath, approval);
      final missing = <String>{};
      for (final entry in outputs.entries) {
        switch (baseline.destinationStatus(entry.key)) {
          case CreateDestinationStatus.protected:
            throw _protected;
          case CreateDestinationStatus.occupied:
            _requirePublished(entry.key, entry.value);
          case CreateDestinationStatus.available:
            missing.add(entry.key);
        }
      }
      if (missing.isEmpty) return _result(plan.report, 'already_installed');
      if (!missing.contains(outputs.keys.last)) {
        throw const FormatException(
          'The installed profile is missing a resource.',
        );
      }
    } else {
      baseline.preflight([plan.receiptPath, ...outputs.keys]);
      _publish(plan.receiptPath, approval);
    }

    final profile = outputs.entries.last;
    final resources = outputs.entries.take(outputs.length - 1);
    for (final resource in resources) {
      _requireReceipt(plan.receiptPath, approval);
      _publish(resource.key, resource.value);
    }
    for (final resource in resources) {
      _requirePublished(resource.key, resource.value);
    }
    _requireReceipt(plan.receiptPath, approval);
    _publish(profile.key, profile.value);
    return _result(plan.report, 'installed');
  }

  CreateFiles _create() =>
      CreateFiles(project, protectedPaths: protectedPaths());

  static Map<String, Object?> _gitSource(Map<String, Object?> report) {
    final profile = report['profile'] as Map<String, Object?>;
    final resources = report['resources'] as List<Map<String, Object?>>;
    return {
      'commit': report['git_commit'],
      'descriptor_path': report['source_path'],
      'descriptor_blob': report['git_descriptor_blob'],
      'member_blobs': {
        for (final member in [profile, ...resources])
          member['path'] as String: member['git_blob'],
      },
    };
  }

  void _requireReceipt(String path, _Output receipt) {
    if (_create().destinationStatus(path) ==
        CreateDestinationStatus.protected) {
      throw _protected;
    }
    _requirePublished(path, receipt);
  }

  void _publish(String path, _Output output) {
    switch (_create().destinationStatus(path)) {
      case CreateDestinationStatus.protected:
        throw _protected;
      case CreateDestinationStatus.occupied:
        _requirePublished(path, output);
        return;
      case CreateDestinationStatus.available:
        break;
    }
    final directory = Directory(p.dirname(project.resolve(path)))
      ..createSync(recursive: true);
    final suffix = List.generate(
      16,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final stage = File(p.join(directory.path, '.publish-$suffix'));
    stage.createSync(exclusive: true);
    try {
      stage.writeAsBytesSync(output.bytes, flush: true);
      switch (_create().destinationStatus(path)) {
        case CreateDestinationStatus.protected:
          throw _protected;
        case CreateDestinationStatus.available:
          try {
            publishExclusiveFile(stage.path, project.resolve(path));
          } on FileSystemException {
            if (_create().destinationStatus(path) !=
                CreateDestinationStatus.occupied) {
              rethrow;
            }
          }
        case CreateDestinationStatus.occupied:
          break;
      }
      _requirePublished(path, output);
    } finally {
      try {
        stage.deleteSync();
      } on FileSystemException {
        // An interrupted cleanup can leave an uncatalogued stage.
      }
    }
  }

  void _requirePublished(String path, _Output output) {
    final observed = readSnapshotRecord(
      project,
      path,
      (_) => const {},
      _conflict,
      maxBytes: output.bytes.length,
    );
    if (observed.sha256 != output.digest) throw _conflict;
  }

  static Map<String, Object?> _result(
    Map<String, Object?> report,
    String status,
  ) => {
    ...report,
    'status': status,
    'dry_run': false,
    'receipt_status': 'published',
    'profile': {
      ...report['profile'] as Map<String, Object?>,
      'destination_status': 'published',
    },
    'resources': [
      for (final resource in report['resources'] as List<Map<String, Object?>>)
        {...resource, 'destination_status': 'published'},
    ],
  };
}

typedef _Output = ({List<int> bytes, String digest});
