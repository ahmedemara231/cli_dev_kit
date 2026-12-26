import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:pub_semver/pub_semver.dart';

import 'flutter_archive_download.dart';
import 'project.dart';

const _prefix = 'channels/stable/release/';
const _kind = 'dart_stable_release_inventory';
const _maxPages = 8;
const _maxPageBytes = 64 * 1024;
const _maxCacheBytes =
    _maxPages * (4 * ((_maxPageBytes + 2) ~/ 3) + 256) + 4096;
const _invalid = FormatException(
  'Invalid or incomplete Dart release inventory.',
);

Uri _listingUri([String? token]) =>
    Uri.https('storage.googleapis.com', '/storage/v1/b/dart-archive/o', {
      'prefix': _prefix,
      'delimiter': '/',
      'maxResults': '100',
      'fields': 'prefixes,nextPageToken',
      if (token != null) 'pageToken': token,
    });

final class DartReleaseInventory {
  DartReleaseInventory._(this.versions, this.source);

  final List<Version> versions;
  final Map<String, Object?> source;

  static String get officialUrl => _listingUri().toString();

  static Future<({String content, Map<String, Object?> report})>
  capture() async {
    final pages = _InventoryPages();
    do {
      final bytes = await downloadSdkReleaseEvidence(
        _listingUri(pages.nextToken),
        maxBytes: _maxPageBytes,
        sourceName: 'Dart stable release inventory',
      );
      pages.add(bytes);
    } while (pages.nextToken != null);
    final date = DateTime.now().toUtc().toIso8601String();
    final inventory = pages.finish(date);
    final document = {
      'schema_version': 1,
      'kind': _kind,
      'source_url': officialUrl,
      'retrieved_at': date,
      'pages': pages.records,
    };
    return (
      content: '${jsonEncode(document)}\n',
      report: {
        ...inventory.source,
        'stable_version_count': inventory.versions.length,
      },
    );
  }

  static DartReleaseInventory load(Project project, String path) {
    final absolute = project.resolve(path);
    if (FileSystemEntity.typeSync(absolute, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const FormatException(
        'Expected a project-local Dart inventory file.',
      );
    }
    final file = File(absolute).openSync();
    final List<int> bytes;
    try {
      bytes = file.readSync(_maxCacheBytes + 1);
    } finally {
      file.closeSync();
    }
    if (bytes.length > _maxCacheBytes) throw _invalid;
    final decoded = _object(bytes);
    final records = decoded['pages'];
    final date = decoded['retrieved_at'];
    if (decoded['schema_version'] != 1 ||
        decoded['kind'] != _kind ||
        decoded['source_url'] != officialUrl ||
        date is! String ||
        !date.endsWith('Z') ||
        DateTime.tryParse(date)?.toIso8601String() != date ||
        records is! List ||
        records.isEmpty ||
        records.length > _maxPages) {
      throw _invalid;
    }
    final pages = _InventoryPages();
    for (final record in records) {
      if (record is! Map<String, dynamic> || record['base64'] is! String) {
        throw _invalid;
      }
      final List<int> body;
      try {
        body = base64.decode(record['base64'] as String);
      } on FormatException {
        throw _invalid;
      }
      if (sha256.convert(body).toString() != record['sha256']) {
        throw _invalid;
      }
      pages.add(body);
    }
    final inventory = pages.finish(date);
    return DartReleaseInventory._(inventory.versions, {
      'path': path,
      ...inventory.source,
    });
  }
}

final class _InventoryPages {
  final versions = <Version>{};
  final tokens = <String>{};
  final records = <Map<String, String>>[];
  String? nextToken;

  void add(List<int> bytes) {
    if (bytes.length > _maxPageBytes ||
        records.length >= _maxPages ||
        records.isNotEmpty && nextToken == null) {
      throw _invalid;
    }
    final page = _object(bytes);
    final prefixes = page['prefixes'] ?? const [];
    if (prefixes is! List || prefixes.length > 100) throw _invalid;
    for (final path in prefixes) {
      if (path is! String ||
          !path.startsWith(_prefix) ||
          !path.endsWith('/') ||
          path.length <= _prefix.length + 1) {
        throw _invalid;
      }
      final version = path.substring(_prefix.length, path.length - 1);
      if (version == 'latest' ||
          _legacyRevision.stringMatch(version) == version) {
        continue;
      }
      final stable = parseStableDartVersion(version);
      if (stable == null || !versions.add(stable)) throw _invalid;
    }
    final token = page['nextPageToken'];
    if (page.containsKey('nextPageToken') &&
        (token is! String ||
            token.length > 4096 ||
            _printableToken.stringMatch(token) != token ||
            !tokens.add(token))) {
      throw _invalid;
    }
    nextToken = token as String?;
    records.add({
      'sha256': sha256.convert(bytes).toString(),
      'base64': base64.encode(bytes),
    });
    if (records.length == _maxPages && nextToken != null) throw _invalid;
  }

  DartReleaseInventory finish(String date) {
    if (nextToken != null || versions.isEmpty) throw _invalid;
    return DartReleaseInventory._(versions.toList()..sort(), {
      'official_url': DartReleaseInventory.officialUrl,
      'retrieved_at': date,
      'authenticity': 'recorded_local_cache',
      'page_sha256': records.map((record) => record['sha256']!).toList(),
    });
  }
}

Map<String, dynamic> _object(List<int> bytes) {
  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw _invalid;
  }
  if (decoded is! Map<String, dynamic>) throw _invalid;
  return decoded;
}

Version? parseStableDartVersion(String version) {
  if (_stableVersion.stringMatch(version) != version) return null;
  try {
    return Version.parse(version);
  } on FormatException {
    return null;
  }
}

final _stableVersion = RegExp(r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$');
final _legacyRevision = RegExp(r'^\d+$');
final _printableToken = RegExp(r'^[!-~]+$');
