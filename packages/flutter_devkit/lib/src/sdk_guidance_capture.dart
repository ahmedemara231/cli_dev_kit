import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'android_release_guidance.dart';
import 'dart_guidance_source.dart';
import 'dart_release_inventory.dart';
import 'flutter_archive_download.dart';
import 'project.dart';
import 'sdk_changelog_sections.dart';

const _kind = 'sdk_release_guidance';
const _maxNotesBytes = 2 * 1024 * 1024;
const _maxAndroidPolicyBytes = 64 * 1024;
const _maxCacheBytes =
    4 * ((_maxNotesBytes + maxDartVersionMetadataBytes + 6) ~/ 3) + 4096;
const _invalid = FormatException('Invalid SDK release guidance cache.');

final class SdkGuidanceCapture {
  SdkGuidanceCapture._(this.sdk, this.version, this.report);

  final String sdk;
  final String version;
  final Map<String, Object?> report;

  static Uri initialSource(String sdk, String version) {
    if (sdk == 'flutter-android') {
      return AndroidReleaseGuidance.forVersion(version)?.uri ??
          (throw const FormatException(
            'Reviewed Android toolchain guidance is unavailable for that Flutter release.',
          ));
    }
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
    final source = initialSource(sdk, version);
    final isDart = sdk == 'dart';
    final android = AndroidReleaseGuidance.forVersion(version);
    final isAndroid = sdk == 'flutter-android';
    final metadata = isDart
        ? await downloadDartStableVersionMetadata(version)
        : null;
    final parsedMetadata = metadata == null
        ? null
        : parseDartStableVersionMetadata(metadata, version);
    final notesUri = parsedMetadata?.changelogUri ?? source;
    final notes = await downloadSdkReleaseEvidence(
      notesUri,
      maxBytes: isAndroid ? _maxAndroidPolicyBytes : _maxNotesBytes,
      sourceName: isAndroid
          ? 'Flutter Android toolchain policy'
          : '$sdk release notes',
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
      if (isAndroid) 'native_policy': record else 'release_notes': record,
    };
    return (
      content: '${jsonEncode(document)}\n',
      report: {
        'sdk': sdk,
        'version': version,
        if (isAndroid)
          ..._androidReport(android!, notes, retrievedAt)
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
    final source = initialSource(sdk, version);
    if (sdk == 'flutter-android') {
      final policy = AndroidReleaseGuidance.forVersion(version)!;
      final bytes = _unpack(
        decoded['native_policy'],
        source,
        _maxAndroidPolicyBytes,
      );
      return SdkGuidanceCapture._(sdk, version, {
        'path': path,
        ..._androidReport(policy, bytes, date),
      });
    }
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

Map<String, Object?> _androidReport(
  AndroidReleaseGuidance policy,
  List<int> bytes,
  String retrievedAt,
) {
  if (sha256.convert(bytes).toString() != policy.sha256) {
    throw const FormatException(
      'Flutter Android toolchain source differs from the reviewed revision.',
    );
  }
  return {
    'retrieved_at': retrievedAt,
    'authenticity': 'verified_pinned_source',
    'source': {
      'url': policy.uri.toString(),
      'sha256': policy.sha256,
      'revision': policy.revision,
    },
    ...policy.report(),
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
  final String markdown;
  try {
    markdown = utf8.decode(notes);
  } on FormatException {
    throw const FormatException('SDK release notes must be valid UTF-8.');
  }
  final section = exactSdkChangelogSection(
    markdown,
    sdk: sdk,
    version: version,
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
