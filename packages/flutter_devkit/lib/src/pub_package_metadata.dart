import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'semantic_version.dart';

const pubPackageSourcePrefix = 'pub-package:';
const pubArchiveSourcePrefix = 'pub-archive:';

final _packageName = RegExp(r'^[A-Za-z_][A-Za-z0-9_]{0,63}(?![\s\S])');
final _archiveSha256 = RegExp(r'^[0-9a-f]{64}(?![\s\S])');
final _utcTimestamp = RegExp(
  r'^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]{1,6})?Z(?![\s\S])',
);
const _invalid = FormatException('Invalid exact pub.dev package metadata.');

bool isPubArchiveDigest(Object? value) =>
    value is String && _archiveSha256.hasMatch(value);

/// Resolves the official listing URL for an explicit package and exact version.
Uri pubPackageMetadataUri(String name, String version) {
  if (!_packageName.hasMatch(name) ||
      version.length > 64 ||
      !isExactSemanticVersion(version)) {
    throw const FormatException(
      'Select a public package name and an exact semantic version.',
    );
  }
  return Uri.https('pub.dev', '/api/packages/$name');
}

/// Selects and validates one exact release from retained Pub repository bytes.
Map<String, Object?> pubPackageVersionReport(
  String name,
  String version,
  List<int> bytes,
  String retrievedAt,
) {
  final source = pubPackageMetadataUri(name, version);
  final Object? document;
  try {
    document = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw _invalid;
  } on StackOverflowError {
    throw _invalid;
  }
  final releases = document is Map ? document['versions'] : null;
  if (document is! Map || document['name'] != name || releases is! List) {
    throw _invalid;
  }
  final matching = releases.whereType<Map>().where(
    (entry) => entry['version'] == version,
  );
  if (matching.length != 1) throw _invalid;
  final release = matching.single;
  final pubspec = release['pubspec'];
  final archived = release['archive_url'];
  final digest = release['archive_sha256'];
  final published = release['published'];
  final retracted = release['retracted'];
  final publishedAt = _publishedAt(published);
  final archiveUrl =
      'https://pub.dev/api/archives/'
      '${Uri.encodeComponent(name)}-${Uri.encodeComponent(version)}.tar.gz';
  if (pubspec is! Map ||
      pubspec['name'] != name ||
      pubspec['version'] != version ||
      (digest != null && !isPubArchiveDigest(digest)) ||
      (published != null && publishedAt == null) ||
      (retracted != null && retracted is! bool) ||
      archived != archiveUrl) {
    throw _invalid;
  }
  return {
    'status': 'metadata_available',
    'registry': 'pub.dev',
    'package': name,
    'version': version,
    'retrieved_at': retrievedAt,
    if (publishedAt != null) 'published_at': publishedAt,
    'retraction_status': retracted == true ? 'retracted' : 'not_retracted',
    'authenticity': 'recorded_local_cache',
    'source': {
      'url': source.toString(),
      'sha256': sha256.convert(bytes).toString(),
    },
    'archive': {
      'url': archiveUrl,
      if (digest != null) 'sha256': digest,
      'status': digest == null ? 'digest_unavailable' : 'pending',
    },
    'changelog_status': 'pending',
    'compatibility_status': 'pending',
    'project_applicability': 'unverified',
  };
}

String? _publishedAt(Object? value) {
  if (value is! String || !_utcTimestamp.hasMatch(value)) return null;
  final timestamp = DateTime.tryParse(value)?.toIso8601String();
  return timestamp != null && value.startsWith(timestamp.substring(0, 19))
      ? timestamp
      : null;
}
