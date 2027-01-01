import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'android_release_guidance.dart';
import 'cocoapods_release_guidance.dart';
import 'dart_guidance_data.dart';
import 'dart_guidance_source.dart';
import 'dart_release_inventory.dart';
import 'flutter_archive_download.dart';
import 'flutter_guidance_data.dart';
import 'flutter_migration_guidance.dart';
import 'linux_desktop_release_guidance.dart';
import 'package_release_guidance.dart';
import 'project.dart';
import 'pub_package_archive.dart';
import 'pub_package_metadata.dart';
import 'sdk_changelog_sections.dart';
import 'visual_studio_release_guidance.dart';
import 'xcode_release_guidance.dart';

const _kind = 'sdk_release_guidance';
const _maxNotesBytes = 2 * 1024 * 1024;
const _maxPinnedSourceBytes = 128 * 1024;
const _pubMetadataKey = 'pub_version_metadata';
const _pubArchiveKey = 'pub_package_archive';
const _maxCompressedPubBytes = 8 * 1024 * 1024;
const _maxSdkCacheBytes =
    4 * ((_maxNotesBytes + maxDartVersionMetadataBytes + 6) ~/ 3) + 4096;
const _maxCacheBytes =
    4 * ((_maxNotesBytes + _maxCompressedPubBytes + 6) ~/ 3) + 4096;
const _invalid = FormatException('Invalid SDK release guidance cache.');

final class SdkGuidanceCapture {
  SdkGuidanceCapture._(
    this.sdk,
    this.version,
    this.report, [
    this._pubMetadata,
  ]);

  final String sdk;
  final String version;
  final Map<String, Object?> report;
  final List<int>? _pubMetadata;

  static Uri initialSource(String sdk, String version) {
    if (_pubPackageName(sdk) case final name?) {
      return pubPackageMetadataUri(name, version);
    }
    if (_pinnedGuidance(sdk, version) case final pinned?) return pinned.uri;
    final stable = parseStableDartVersion(version);
    if (stable == null || !const {'flutter', 'dart'}.contains(sdk)) {
      throw const FormatException(
        'Select flutter or dart and an exact stable version such as 3.50.1.',
      );
    }
    if (sdk == 'dart') return dartStableVersionUri(version);
    return stable.patch == 0
        ? Uri.https(
            'docs.flutter.dev',
            '/release/release-notes/release-notes-$version.md',
          )
        : Uri.https(
            'raw.githubusercontent.com',
            '/flutter/flutter/refs/tags/$version/CHANGELOG.md',
          );
  }

  static Future<({String content, Map<String, Object?> report})> capture(
    String sdk,
    String version,
  ) async {
    if (_pubPackageName(sdk) case final name?) {
      final source = initialSource(sdk, version);
      final bytes = await downloadSdkReleaseEvidence(
        source,
        maxBytes: _maxNotesBytes,
        sourceName: 'pub.dev package metadata',
        accept: 'application/vnd.pub.v2+json',
      );
      final retrievedAt = DateTime.now().toUtc().toIso8601String();
      final report = pubPackageVersionReport(name, version, bytes, retrievedAt);
      final document = {
        'schema_version': 1,
        'kind': _kind,
        'sdk': sdk,
        'version': version,
        'retrieved_at': retrievedAt,
        _pubMetadataKey: _pack(bytes, source),
      };
      if (sdk.startsWith(pubArchiveSourcePrefix)) {
        final artifact = _publishedPubArchive(report);
        final compressed = await downloadSdkReleaseEvidence(
          artifact.uri,
          maxBytes: _maxCompressedPubBytes,
          sourceName: 'pub.dev package archive',
          preserveEncoding: true,
        );
        _attachPubArchive(report, artifact, compressed);
        document[_pubArchiveKey] = _pack(compressed, artifact.uri);
      }
      return (
        content: '${jsonEncode(document)}\n',
        report: {'sdk': sdk, ...report},
      );
    }
    final pinned = _pinnedGuidance(sdk, version);
    final source = pinned?.uri ?? initialSource(sdk, version);
    final metadata = sdk == 'dart'
        ? await downloadDartStableVersionMetadata(version)
        : null;
    final parsedMetadata = metadata == null
        ? null
        : parseDartStableVersionMetadata(metadata, version);
    final notesUri = parsedMetadata?.changelogUri ?? source;
    final notes = await downloadSdkReleaseEvidence(
      notesUri,
      maxBytes: pinned == null ? _maxNotesBytes : _maxPinnedSourceBytes,
      sourceName: pinned?.name ?? '$sdk release notes',
    );
    final retrievedAt = DateTime.now().toUtc().toIso8601String();
    final record = _pack(notes, notesUri);
    final document = {
      'schema_version': 1,
      'kind': _kind,
      'sdk': sdk,
      'version': version,
      'retrieved_at': retrievedAt,
      if (metadata != null) 'metadata': _pack(metadata, source),
      pinned?.recordKey ?? 'release_notes': record,
    };
    return (
      content: '${jsonEncode(document)}\n',
      report: {
        'sdk': sdk,
        'version': version,
        if (pinned != null)
          ..._pinnedReport(pinned, notes, retrievedAt)
        else
          ..._report(
            sdk,
            version,
            notes,
            notesUri,
            retrievedAt,
            metadata: parsedMetadata,
            metadataBytes: metadata,
          ),
      },
    );
  }

  static SdkGuidanceCapture load(Project project, String path) =>
      _load(project, path);

  static SdkGuidanceCapture loadPackageRangeEvidence(
    Project project,
    String path, {
    bool retainListing = false,
  }) => _load(
    project,
    path,
    retainPubMetadata: retainListing,
    includeSdkConstraints: true,
  );

  static Map<String, Object?> inspectPubPackageRange(
    Project project,
    String path, {
    required String from,
    required String to,
    List<String> guidance = const [],
    bool allowDescending = false,
    bool includeTargetSdkConstraints = false,
  }) {
    if (guidance.length > 64) {
      throw const FormatException('Select up to 64 package archive captures.');
    }
    final listing = _load(
      project,
      path,
      retainPubMetadata: true,
      includeSdkConstraints: includeTargetSdkConstraints,
    );
    final metadata = listing._pubMetadata;
    final name = _pubPackageName(listing.sdk);
    if (name == null || metadata == null) {
      throw const FormatException('Select a pub.dev package metadata capture.');
    }
    final archives = <String, Map<String, Object?>>{
      if (listing.sdk == '$pubArchiveSourcePrefix$name')
        listing.version: listing.report,
    };
    for (final source in guidance) {
      final capture = _load(
        project,
        source,
        includeSdkConstraints: includeTargetSdkConstraints,
      );
      if (capture.sdk != '$pubArchiveSourcePrefix$name') {
        throw const FormatException(
          'Select archive captures for the same public package.',
        );
      }
      if (archives.containsKey(capture.version)) {
        throw const FormatException(
          'Select one archive capture per package version.',
        );
      }
      archives[capture.version] = capture.report;
    }
    return listing.replayPackageRange(
      from: from,
      to: to,
      archives: archives.values,
      allowDescending: allowDescending,
      includeTargetSdkConstraints: includeTargetSdkConstraints,
    );
  }

  /// Replays one range using the same checked listing bytes across selections.
  Map<String, Object?> replayPackageRange({
    required String from,
    required String to,
    Iterable<Map<String, Object?>> archives = const [],
    bool allowDescending = true,
    bool includeTargetSdkConstraints = true,
  }) {
    final metadata = _pubMetadata;
    final name = _pubPackageName(sdk);
    if (name == null || metadata == null) {
      throw const FormatException('Select a pub.dev package metadata capture.');
    }
    return {
      'path': report['path'],
      ...pubPackageRangeReport(
        name,
        from,
        to,
        metadata,
        report['retrieved_at'] as String,
        archives,
        allowDescending: allowDescending,
        includeTargetSdkConstraints: includeTargetSdkConstraints,
      ),
      'project_applicability': 'unverified',
      'compatibility_status': 'pending',
    };
  }

  static SdkGuidanceCapture _load(
    Project project,
    String path, {
    bool retainPubMetadata = false,
    bool includeSdkConstraints = false,
  }) {
    final absolute = project.resolve(path);
    if (FileSystemEntity.typeSync(absolute, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const FormatException(
        'Expected a project-local SDK release guidance cache.',
      );
    }
    final input = File(absolute).openSync();
    final List<int> bytes;
    try {
      bytes = input.readSync(_maxCacheBytes + 1);
    } finally {
      input.closeSync();
    }
    if (bytes.length > _maxCacheBytes) throw _invalid;
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw _invalid;
    } on StackOverflowError {
      throw _invalid;
    }
    if (decoded is! Map<String, dynamic> ||
        decoded['schema_version'] != 1 ||
        decoded['kind'] != _kind) {
      throw _invalid;
    }
    final sdk = decoded['sdk'];
    final version = decoded['version'];
    final date = decoded['retrieved_at'];
    if (sdk is! String ||
        version is! String ||
        date is! String ||
        !date.endsWith('Z') ||
        DateTime.tryParse(date)?.toIso8601String() != date ||
        (sdk != 'dart' && decoded.containsKey('metadata'))) {
      throw _invalid;
    }
    final includesPubArchive = sdk.startsWith(pubArchiveSourcePrefix);
    if (!includesPubArchive &&
        (bytes.length > _maxSdkCacheBytes ||
            decoded.containsKey(_pubArchiveKey))) {
      throw _invalid;
    }
    if (_pubPackageName(sdk) case final name?) {
      final source = initialSource(sdk, version);
      final bytes = _unpack(decoded[_pubMetadataKey], source, _maxNotesBytes);
      final report = pubPackageVersionReport(
        name,
        version,
        bytes,
        date,
        includeSdkConstraints: includeSdkConstraints && includesPubArchive,
      );
      if (includesPubArchive) {
        final artifact = _publishedPubArchive(report);
        final compressed = _unpack(
          decoded[_pubArchiveKey],
          artifact.uri,
          _maxCompressedPubBytes,
        );
        _attachPubArchive(report, artifact, compressed);
      }
      return SdkGuidanceCapture._(sdk, version, {
        'path': path,
        ...report,
      }, retainPubMetadata ? bytes : null);
    }
    final pinned = _pinnedGuidance(sdk, version);
    if (pinned != null) {
      final bytes = _unpack(
        decoded[pinned.recordKey],
        pinned.uri,
        _maxPinnedSourceBytes,
      );
      return SdkGuidanceCapture._(sdk, version, {
        'path': path,
        ..._pinnedReport(pinned, bytes, date),
      });
    }
    final source = initialSource(sdk, version);
    final metadata = sdk == 'dart'
        ? _unpack(decoded['metadata'], source, maxDartVersionMetadataBytes)
        : null;
    final parsedMetadata = metadata == null
        ? null
        : parseDartStableVersionMetadata(metadata, version);
    final notesUri = parsedMetadata?.changelogUri ?? source;
    final notes = _unpack(decoded['release_notes'], notesUri, _maxNotesBytes);
    return SdkGuidanceCapture._(sdk, version, {
      'path': path,
      ..._report(
        sdk,
        version,
        notes,
        notesUri,
        date,
        metadata: parsedMetadata,
        metadataBytes: metadata,
      ),
    });
  }
}

String? _pubPackageName(String sdk) {
  for (final prefix in [pubPackageSourcePrefix, pubArchiveSourcePrefix]) {
    if (sdk.startsWith(prefix)) return sdk.substring(prefix.length);
  }
  return null;
}

({Uri uri, String digest}) _publishedPubArchive(Map<String, Object?> report) {
  if (report case {
    'archive': {'url': final String url, 'sha256': final String digest},
  }) {
    return (uri: Uri.parse(url), digest: digest);
  }
  throw const FormatException(
    'The exact pub.dev version has no published archive digest.',
  );
}

void _attachPubArchive(
  Map<String, Object?> report,
  ({Uri uri, String digest}) artifact,
  List<int> compressed,
) {
  if (sha256.convert(compressed).toString() != artifact.digest) {
    throw const FormatException(
      'The pub.dev archive differs from its published SHA-256.',
    );
  }
  final changelog = inspectPubPackageChangelog(
    compressed,
    version: report['version'] as String,
    verifiedArchive: (
      package: report['package'] as String,
      digest: artifact.digest,
    ),
  );
  report['archive'] = {
    'url': artifact.uri.toString(),
    'sha256': artifact.digest,
    'bytes': compressed.length,
    'status': 'verified_against_metadata',
  };
  report['changelog_status'] = changelog['status'];
  if (changelog['status'] == 'available') report['changelog'] = changelog;
}

typedef _PinnedGuidance = ({
  String recordKey,
  String name,
  Uri uri,
  String revision,
  String sha256,
  Map<String, Object?> Function(List<int>) report,
});

_PinnedGuidance? _pinnedGuidance(String sdk, String version) {
  if (sdk == 'flutter-supplement') {
    if (version != flutter347HotfixVersion) {
      throw const FormatException(
        'No reviewed supplemental changelog is available for that Flutter release.',
      );
    }
    const changelog = flutter347HotfixChangelog;
    final uri = Uri.parse(changelog.url);
    return (
      recordKey: 'supplemental_release_notes',
      name: 'Supplemental Flutter changelog',
      uri: uri,
      revision: flutter347HotfixRevision,
      sha256: changelog.sha256,
      report: (notes) {
        final section = _exactSection(notes, 'flutter', version);
        if (section == null) {
          throw const FormatException(
            'The supplemental changelog lacks the exact reviewed section.',
          );
        }
        return {
          'status': 'version_section_available',
          'published_with_flutter': '3.47.9',
          'project_applicability': 'unverified',
          'release_notes': {
            'url': uri.toString(),
            'sha256': changelog.sha256,
            'exact_section': section,
          },
        };
      },
    );
  }
  if (sdk == 'flutter-breaking-index' ||
      sdk == 'flutter-migration' ||
      sdk.startsWith('flutter-guide:')) {
    final guide = FlutterMigrationGuidance.forSource(sdk, version);
    if (guide == null) {
      throw const FormatException(
        'Reviewed Flutter breaking-change guidance is unavailable for that source revision.',
      );
    }
    return (
      recordKey: 'breaking_change_source',
      name: 'Flutter breaking-change guidance',
      uri: guide.uri,
      revision: guide.revision,
      sha256: guide.sha256,
      report: (_) => guide.report(),
    );
  }
  if (sdk == 'flutter-android') {
    final policy = AndroidReleaseGuidance.forVersion(version);
    if (policy == null) {
      throw const FormatException(
        'Reviewed Android toolchain guidance is unavailable for that Flutter release.',
      );
    }
    return (
      recordKey: 'native_policy',
      name: 'Flutter Android toolchain source',
      uri: policy.uri,
      revision: policy.revision,
      sha256: policy.sha256,
      report: (_) => policy.report(),
    );
  }
  if (sdk == 'flutter-xcode') {
    final policy = XcodeReleaseGuidance.forVersion(version);
    if (policy == null) {
      throw const FormatException(
        'Reviewed Xcode toolchain guidance is unavailable for that Flutter release.',
      );
    }
    return (
      recordKey: 'native_policy',
      name: 'Flutter Xcode toolchain source',
      uri: policy.uri,
      revision: policy.revision,
      sha256: policy.sha256,
      report: (_) => policy.report(),
    );
  }
  if (sdk == 'flutter-cocoapods') {
    final policy = CocoaPodsReleaseGuidance.forVersion(version);
    if (policy == null) {
      throw const FormatException(
        'Reviewed CocoaPods guidance is unavailable for that Flutter release.',
      );
    }
    return (
      recordKey: 'native_policy',
      name: 'Flutter CocoaPods toolchain source',
      uri: policy.uri,
      revision: policy.revision,
      sha256: policy.sha256,
      report: (_) => policy.report(),
    );
  }
  if (sdk == 'flutter-visual-studio') {
    final policy = VisualStudioReleaseGuidance.forVersion(version);
    if (policy == null) {
      throw const FormatException(
        'Reviewed Visual Studio guidance is unavailable for that Flutter release.',
      );
    }
    return (
      recordKey: 'native_policy',
      name: 'Flutter Windows Visual Studio toolchain source',
      uri: policy.uri,
      revision: policy.revision,
      sha256: policy.sha256,
      report: (_) => policy.report(),
    );
  }
  if (sdk == 'flutter-linux-desktop') {
    final policy = LinuxDesktopReleaseGuidance.forVersion(version);
    if (policy == null) {
      throw const FormatException(
        'Reviewed Linux desktop guidance is unavailable for that Flutter release.',
      );
    }
    return (
      recordKey: 'native_policy',
      name: 'Flutter Linux desktop application template',
      uri: policy.uri,
      revision: policy.revision,
      sha256: policy.sha256,
      report: (_) => policy.report(),
    );
  }
  const prefix = 'package:';
  if (sdk.startsWith(prefix)) {
    final package = PackageReleaseGuidance.forVersion(
      sdk.substring(prefix.length),
      version,
    );
    if (package == null) {
      throw const FormatException(
        'Reviewed changelog guidance is unavailable for that exact package version.',
      );
    }
    return (
      recordKey: 'package_changelog',
      name: 'Published package changelog',
      uri: package.uri,
      revision: package.revision,
      sha256: package.sha256,
      report: (_) => package.report(),
    );
  }
  return null;
}

Map<String, Object?> _pinnedReport(
  _PinnedGuidance source,
  List<int> bytes,
  String retrievedAt,
) {
  if (sha256.convert(bytes).toString() != source.sha256) {
    throw FormatException('${source.name} differs from the reviewed revision.');
  }
  return {
    'retrieved_at': retrievedAt,
    'authenticity': 'verified_pinned_source',
    'source': {
      'url': source.uri.toString(),
      'sha256': source.sha256,
      'revision': source.revision,
    },
    ...source.report(bytes),
  };
}

Map<String, String> _pack(List<int> bytes, Uri uri) => {
  'url': uri.toString(),
  'sha256': sha256.convert(bytes).toString(),
  'base64': base64.encode(bytes),
};

List<int> _unpack(Object? record, Uri uri, int maxBytes) {
  if (record is! Map<String, dynamic> ||
      record['url'] != uri.toString() ||
      record['base64'] is! String) {
    throw _invalid;
  }
  final encoded = record['base64'] as String;
  if (encoded.length > 4 * ((maxBytes + 2) ~/ 3)) throw _invalid;
  final List<int> bytes;
  try {
    bytes = base64.decode(encoded);
  } on FormatException {
    throw _invalid;
  }
  if (bytes.length > maxBytes ||
      sha256.convert(bytes).toString() != record['sha256']) {
    throw _invalid;
  }
  return bytes;
}

Map<String, Object?> _report(
  String sdk,
  String version,
  List<int> notes,
  Uri notesUri,
  String date, {
  required ({
    String version,
    String revision,
    String releasedOn,
    Uri changelogUri,
  })?
  metadata,
  required List<int>? metadataBytes,
}) {
  final digest = sha256.convert(notes).toString();
  final review = switch (sdk) {
    'dart' => dartMinorLineReviews[version],
    'flutter' => flutterMinorLineReviews[version],
    _ => null,
  };
  final reviewedCoordinates =
      review != null &&
          review.source.sha256 == digest &&
          review.source.url == notesUri.toString()
      ? {
          ...review.structuralLines,
          for (final lines in review.findings.values) ...lines,
        }
      : const <int>{};
  final section = _exactSection(
    notes,
    sdk,
    version,
    reviewedCoordinates: reviewedCoordinates,
  );
  return {
    'status': section == null
        ? 'version_section_unavailable'
        : 'version_section_available',
    'retrieved_at': date,
    'authenticity': 'recorded_local_cache',
    'project_applicability': 'unverified',
    'release_notes': {
      'url': notesUri.toString(),
      'sha256': digest,
      if (section != null) 'exact_section': section,
    },
    if (metadata != null)
      'stable_release': {
        'released_on': metadata.releasedOn,
        'revision': metadata.revision,
        'url': dartStableVersionUri(version).toString(),
        'sha256': sha256.convert(metadataBytes!).toString(),
      },
  };
}

Map<String, Object?>? _exactSection(
  List<int> notes,
  String sdk,
  String version, {
  Set<int> reviewedCoordinates = const {},
}) {
  final String markdown;
  try {
    markdown = utf8.decode(notes);
  } on FormatException {
    throw const FormatException('SDK release notes must be valid UTF-8.');
  }
  return exactSdkChangelogSection(
    markdown,
    sdk: sdk,
    version: version,
    reviewedCoordinates: reviewedCoordinates,
  );
}
