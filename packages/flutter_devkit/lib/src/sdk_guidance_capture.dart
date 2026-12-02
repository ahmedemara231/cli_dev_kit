import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'android_release_guidance.dart';
import 'cocoapods_release_guidance.dart';
import 'dart_guidance_source.dart';
import 'dart_release_inventory.dart';
import 'flutter_archive_download.dart';
import 'flutter_guidance_data.dart';
import 'flutter_migration_guidance.dart';
import 'linux_desktop_release_guidance.dart';
import 'package_release_guidance.dart';
import 'project.dart';
import 'pub_package_metadata.dart';
import 'sdk_changelog_sections.dart';
import 'visual_studio_release_guidance.dart';
import 'xcode_release_guidance.dart';

const _kind = 'sdk_release_guidance';
const _maxNotesBytes = 2 * 1024 * 1024;
const _maxPinnedSourceBytes = 128 * 1024;
const _pubMetadataKey = 'pub_version_metadata';
const _maxCacheBytes =
    4 * ((_maxNotesBytes + maxDartVersionMetadataBytes + 6) ~/ 3) + 4096;
const _invalid = FormatException('Invalid SDK release guidance cache.');

final class SdkGuidanceCapture {
  SdkGuidanceCapture._(this.sdk, this.version, this.report);

  final String sdk;
  final String version;
  final Map<String, Object?> report;

  static Uri initialSource(String sdk, String version) {
    if (sdk.startsWith(pubPackageSourcePrefix)) {
      return pubPackageMetadataUri(
        sdk.substring(pubPackageSourcePrefix.length),
        version,
      );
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
    if (sdk.startsWith(pubPackageSourcePrefix)) {
      final source = initialSource(sdk, version);
      final bytes = await downloadSdkReleaseEvidence(
        source,
        maxBytes: _maxNotesBytes,
        sourceName: 'pub.dev package metadata',
        accept: 'application/vnd.pub.v2+json',
      );
      final retrievedAt = DateTime.now().toUtc().toIso8601String();
      return (
        content:
            '${jsonEncode({'schema_version': 1, 'kind': _kind, 'sdk': sdk, 'version': version, 'retrieved_at': retrievedAt, _pubMetadataKey: _pack(bytes, source)})}\n',
        report: {
          'sdk': sdk,
          ...pubPackageVersionReport(
            sdk.substring(pubPackageSourcePrefix.length),
            version,
            bytes,
            retrievedAt,
          ),
        },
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

  static SdkGuidanceCapture load(Project project, String path) {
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
    if (sdk.startsWith(pubPackageSourcePrefix)) {
      final source = initialSource(sdk, version);
      final bytes = _unpack(decoded[_pubMetadataKey], source, _maxNotesBytes);
      return SdkGuidanceCapture._(sdk, version, {
        'path': path,
        ...pubPackageVersionReport(
          sdk.substring(pubPackageSourcePrefix.length),
          version,
          bytes,
          date,
        ),
      });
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
    if (version != '3.47.8') {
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
  final List<int> bytes;
  try {
    bytes = base64.decode(record['base64'] as String);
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
  final section = _exactSection(notes, sdk, version);
  return {
    'status': section == null
        ? 'version_section_unavailable'
        : 'version_section_available',
    'retrieved_at': date,
    'authenticity': 'recorded_local_cache',
    'project_applicability': 'unverified',
    'release_notes': {
      'url': notesUri.toString(),
      'sha256': sha256.convert(notes).toString(),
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
  String version,
) {
  final String markdown;
  try {
    markdown = utf8.decode(notes);
  } on FormatException {
    throw const FormatException('SDK release notes must be valid UTF-8.');
  }
  return exactSdkChangelogSection(markdown, sdk: sdk, version: version);
}
