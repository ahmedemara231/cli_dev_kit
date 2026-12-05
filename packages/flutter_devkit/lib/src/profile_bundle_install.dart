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
    if (!_digest.hasMatch(expectedDescriptor)) {
      throw const FormatException(
        'Expected a lowercase SHA-256 descriptor digest.',
      );
    }
    if (!isExclusiveFilePublicationSupported) {
      throw const FileSystemException(
        'Profile installation requires native create-only publication.',
      );
    }
    final plan = ProfileBundleInspection(project)
        .installPlan(descriptorPath, protectedPaths: protectedPaths());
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
    final receipt = utf8.encode(
      '${jsonEncode({'schema_version': 1, 'descriptor_sha256': expectedDescriptor, 'outputs': outputs.map((path, output) => MapEntry(path, output.digest))})}\n',
    );
    if (receipt.length > maxProjectDocumentBytes) {
      throw const FormatException(
        'Profile bundle installation receipt exceeds its size limit.',
      );
    }
    final approval = (
      bytes: receipt,
      digest: sha256.convert(receipt).toString(),
    );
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
