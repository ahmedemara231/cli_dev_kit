import 'dart:io';

import 'project.dart';
import 'sdk_guidance_capture.dart';
import 'security.dart';
import 'semantic_version.dart';

/// Selects only the exact SDK captures named by a requested release range.
abstract final class SdkGuidanceDirectory {
  static const _limit = 64;
  static const _breakingIndex = 'flutter-breaking-index';
  static const _sourceKinds = {
    'flutter',
    'dart',
    'flutter-supplement',
    _breakingIndex,
    'flutter-migration',
    'flutter-android',
    'flutter-xcode',
    'flutter-cocoapods',
    'flutter-visual-studio',
    'flutter-linux-desktop',
  };
  static final _guideKind = RegExp(r'^flutter-guide:[a-z0-9]+(?:-[a-z0-9]+)*$');
  static final _snapshotDate = RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$');
  static const _invalidDirectory = FormatException(
    'Expected a safe project-local SDK guidance directory.',
  );
  static const _captureLimit = FormatException(
    'Select up to 64 SDK guidance captures.',
  );

  static ({List<SdkGuidanceCapture> captures, Map<String, Object?> report})
  load(
    Project project,
    String directory, {
    required Iterable<({String sdk, String version})> expected,
    required List<SdkGuidanceCapture> explicit,
  }) {
    final requested = expected.take(_limit + 1).toList();
    if (requested.length > _limit) {
      throw const FormatException('Select up to 64 expected SDK versions.');
    }
    if (requested.toSet().length != requested.length) {
      throw const FormatException('Expected SDK identities must be distinct.');
    }
    if (explicit.length > _limit) throw _captureLimit;
    _validateDirectory(project, directory);

    final captures = [...explicit];
    final explicitIdentities = {
      for (final capture in explicit) (capture.sdk, capture.version),
    };
    final sources = <Map<String, Object?>>[];
    for (final (:sdk, :version) in requested) {
      if ((!_sourceKinds.contains(sdk) && _guideKind.stringMatch(sdk) != sdk) ||
          containsRecognizedCredential(sdk)) {
        throw const FormatException(
          'Expected a supported SDK guidance source.',
        );
      }
      if (version.length > 64 ||
          !_isVersionForSource(sdk, version) ||
          containsRecognizedCredential(version)) {
        sources.add({'sdk': sdk, 'status': 'unsupported_version'});
        continue;
      }
      final filenameKind = sdk.replaceFirst(':', '-');
      final path = '$directory/$filenameKind-$version.json';
      final url = _initialSource(sdk, version);
      final String status;
      if (url == null) {
        status = 'unsupported_version';
      } else if (explicitIdentities.contains((sdk, version))) {
        status = 'explicit';
      } else {
        final observed = _loadExpected(project, path, sdk, version);
        status = observed.status;
        if (observed.capture case final capture?) {
          if (captures.length >= _limit) throw _captureLimit;
          captures.add(capture);
        }
      }
      sources.add({
        'sdk': sdk,
        'version': version,
        'path': path,
        if (url != null) 'official_url': url.toString(),
        'status': status,
      });
    }

    return (
      captures: List.unmodifiable(captures),
      report: {
        'path': directory,
        'status':
            sources.every(
              (source) =>
                  const {'loaded', 'explicit'}.contains(source['status']),
            )
            ? 'available'
            : 'partial',
        'sources': sources,
      },
    );
  }

  static bool _isVersionForSource(String sdk, String version) =>
      sdk == _breakingIndex
      ? _snapshotDate.stringMatch(version) == version
      : isExactSemanticVersion(version);

  static void _validateDirectory(Project project, String directory) {
    try {
      if (containsRecognizedCredential(directory)) throw _invalidDirectory;
      final type = FileSystemEntity.typeSync(
        project.resolve(directory),
        followLinks: false,
      );
      if (type != FileSystemEntityType.directory &&
          type != FileSystemEntityType.notFound) {
        throw _invalidDirectory;
      }
    } on FormatException {
      throw _invalidDirectory;
    } on FileSystemException {
      throw _invalidDirectory;
    }
  }

  static Uri? _initialSource(String sdk, String version) {
    try {
      return SdkGuidanceCapture.initialSource(sdk, version);
    } on FormatException {
      return null;
    }
  }

  static ({String status, SdkGuidanceCapture? capture}) _loadExpected(
    Project project,
    String path,
    String sdk,
    String version,
  ) {
    const invalid = (status: 'invalid', capture: null);
    try {
      final type = FileSystemEntity.typeSync(
        project.resolve(path),
        followLinks: false,
      );
      if (type == FileSystemEntityType.notFound) {
        return (status: 'missing', capture: null);
      }
      if (type != FileSystemEntityType.file) return invalid;
      final capture = SdkGuidanceCapture.load(project, path);
      if (capture.sdk != sdk || capture.version != version) {
        return (status: 'identity_mismatch', capture: null);
      }
      return (status: 'loaded', capture: capture);
    } on FormatException {
      return invalid;
    } on FileSystemException {
      return invalid;
    }
  }
}
