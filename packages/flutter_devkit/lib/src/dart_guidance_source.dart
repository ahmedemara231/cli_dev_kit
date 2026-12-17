import 'dart:convert';
import 'dart:typed_data';

import 'dart_release_inventory.dart';
import 'flutter_archive_download.dart';

const maxDartVersionMetadataBytes = 16 * 1024;
const _invalidMetadata = FormatException(
  'Invalid Dart stable VERSION metadata.',
);
final _revisionPattern = RegExp(r'^[0-9a-fA-F]{40}$');
final _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

Uri dartStableVersionUri(String version) {
  if (parseStableDartVersion(version) == null) {
    throw const FormatException('Expected an exact stable Dart version.');
  }
  return Uri.https(
    'storage.googleapis.com',
    '/dart-archive/channels/stable/release/$version/VERSION',
  );
}

Future<Uint8List> downloadDartStableVersionMetadata(String version) =>
    downloadSdkReleaseEvidence(
      dartStableVersionUri(version),
      maxBytes: maxDartVersionMetadataBytes,
      sourceName: 'Dart stable VERSION metadata',
    );

/// Validates the archive date, version and full SDK commit for one release.
({String version, String revision, String releasedOn, Uri changelogUri})
parseDartStableVersionMetadata(List<int> bytes, String expectedVersion) {
  if (bytes.length > maxDartVersionMetadataBytes ||
      parseStableDartVersion(expectedVersion) == null) {
    throw _invalidMetadata;
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw _invalidMetadata;
  }
  if (decoded is! Map<String, dynamic> ||
      decoded['version'] != expectedVersion) {
    throw _invalidMetadata;
  }
  final rawRevision = decoded['revision'];
  final date = decoded['date'];
  if (rawRevision is! String ||
      _revisionPattern.stringMatch(rawRevision) != rawRevision ||
      date is! String ||
      !_isCalendarDate(date)) {
    throw _invalidMetadata;
  }
  final revision = rawRevision.toLowerCase();
  return (
    version: expectedVersion,
    revision: revision,
    releasedOn: date,
    changelogUri: Uri.https(
      'raw.githubusercontent.com',
      '/dart-lang/sdk/$revision/CHANGELOG.md',
    ),
  );
}

// Archive VERSION uses a calendar date, with no time or offset.
bool _isCalendarDate(String date) {
  if (_datePattern.stringMatch(date) != date || date.startsWith('0000')) {
    return false;
  }
  final parsed = DateTime.tryParse('${date}T00:00:00Z');
  return parsed != null && parsed.toIso8601String().startsWith('${date}T');
}
