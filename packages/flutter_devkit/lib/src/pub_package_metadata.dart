import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:pub_semver/pub_semver.dart';

import 'security.dart';
import 'semantic_version.dart';

const pubPackageSourcePrefix = 'pub-package:';
const pubArchiveSourcePrefix = 'pub-archive:';
const _maxRangeRows = 1024;
const _maxListingBytes = 2 * 1024 * 1024;
const _maxSdkConstraintLength = 256;
const _sdkEnvironmentFields = {'dart': 'sdk', 'flutter': 'flutter'};

final _packageName = RegExp(r'^[A-Za-z_][A-Za-z0-9_]{0,63}(?![\s\S])');
final _archiveSha256 = RegExp(r'^[0-9a-f]{64}(?![\s\S])');
final _constraintText = RegExp(r'^[ A-Za-z0-9.+^<>=-]+(?![\s\S])');
final _constraintWhitespace = RegExp(r'\s+');
final _utcTimestamp = RegExp(
  r'^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]{1,6})?Z(?![\s\S])',
);
const _invalid = FormatException('Invalid exact pub.dev package metadata.');
const _rangeTooLarge = FormatException(
  'The pub.dev package range exceeds its 1024-record limit.',
);

bool isPubArchiveDigest(Object? value) =>
    value is String && _archiveSha256.hasMatch(value);

/// Resolves the official listing URL for an explicit package and exact version.
Uri pubPackageMetadataUri(String name, String version) {
  if (!_packageName.hasMatch(name) || !_isExactVersion(version)) {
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
  String retrievedAt, {
  bool includeSdkConstraints = false,
}) {
  final source = pubPackageMetadataUri(name, version);
  final matching = _listingRecords(
    name,
    bytes,
  ).whereType<Map>().where((entry) => entry['version'] == version);
  if (matching.length != 1) throw _invalid;
  final record = matching.single;
  final release = _archiveMetadata(name, version, record);
  if (release == null) throw _invalid;
  return {
    'status': 'metadata_available',
    'registry': 'pub.dev',
    'package': name,
    'version': version,
    'retrieved_at': retrievedAt,
    if (release.publishedAt != null) 'published_at': release.publishedAt,
    'retraction_status': release.retractionStatus,
    'authenticity': 'recorded_local_cache',
    'source': _listingSource(source, bytes),
    if (includeSdkConstraints)
      for (final sdk in _sdkEnvironmentFields.keys)
        '${sdk}_sdk_constraint': _sdkConstraint(record['pubspec'] as Map, sdk),
    'archive': {
      'url': release.url,
      if (release.digest != null) 'sha256': release.digest,
      'status': release.digest == null ? 'digest_unavailable' : 'pending',
    },
    'changelog_status': 'pending',
    'compatibility_status': 'pending',
    'project_applicability': 'unverified',
  };
}

/// Replays the exact versions observed in a captured pub.dev listing interval.
/// Archive reports come from independently validated archive captures.
Map<String, Object?> pubPackageRangeReport(
  String name,
  String from,
  String to,
  List<int> bytes,
  String retrievedAt,
  Iterable<Map<String, Object?>> archives, {
  bool allowDescending = false,
  bool includeTargetSdkConstraints = false,
}) {
  final source = pubPackageMetadataUri(name, from);
  final first = _orderedVersion(from);
  final last = _orderedVersion(to);
  if (first == null || last == null || _publishedAt(retrievedAt) == null) {
    throw _invalid;
  }
  final descending = _compareVersions(first, last) > 0;
  if (descending && !allowDescending) {
    throw const FormatException('The pub.dev package range is reversed.');
  }
  final lower = descending ? last : first;
  final upper = descending ? first : last;
  if (bytes.length > _maxListingBytes) {
    throw const FormatException('The pub.dev package listing is too large.');
  }

  final rows = <String, ({Version order, Map? record})>{};
  var invalidMetadataRecords = 0;
  for (final record in _listingRecords(name, bytes)) {
    final label = record is Map ? record['version'] : null;
    final order = _orderedVersion(label);
    if (order == null) {
      invalidMetadataRecords++;
      continue;
    }
    if (_compareVersions(order, lower) < 0 ||
        _compareVersions(order, upper) > 0) {
      continue;
    }
    final version = order.toString();
    rows[version] = (
      order: order,
      record: rows.containsKey(version) ? null : record as Map,
    );
    if (rows.length > _maxRangeRows) throw _rangeTooLarge;
  }
  if (!rows.containsKey(from) || !rows.containsKey(to)) {
    throw const FormatException(
      'The pub.dev package listing is missing an exact range endpoint.',
    );
  }

  final metadata = {
    for (final row in rows.entries)
      if (row.value.record case final record?)
        row.key: _archiveMetadata(name, row.key, record),
  };
  final matchedArchives = <String, Map<String, Object?>>{};
  final suppliedVersions = <String>{};
  var archiveCount = 0;
  for (final report in archives) {
    if (++archiveCount > _maxRangeRows) throw _rangeTooLarge;
    final version = report['version'];
    if (report['package'] != name ||
        version is! String ||
        !rows.containsKey(version)) {
      continue;
    }
    suppliedVersions.add(version);
    final digest = metadata[version]?.digest;
    if (report
        case {
          'archive': {
            'status': 'verified_against_metadata',
            'sha256': final observed,
          },
        }
        when digest != null && observed == digest) {
      matchedArchives.putIfAbsent(version, () => report);
    }
  }

  final versions = rows.values.map((row) => row.order).toList()
    ..sort(_compareVersions);
  final releases = <Map<String, Object?>>[];
  var complete = invalidMetadataRecords == 0;
  for (final order in descending ? versions.reversed : versions) {
    final version = order.toString();
    final release = metadata[version];
    final archive = matchedArchives[version];
    final archiveRetrievedAt = _publishedAt(archive?['retrieved_at']);
    final changelogStatus = archive?['changelog_status'];
    final changelog = archive != null && changelogStatus == 'available'
        ? archive['changelog']
        : null;
    complete &= _hasClassifiedNotes(changelog);
    releases.add({
      'version': version,
      'role': version == to
          ? 'target'
          : version == from
          ? 'baseline'
          : 'intervening',
      'metadata_status': release != null
          ? 'available'
          : metadata.containsKey(version)
          ? 'invalid'
          : 'duplicate',
      if (release != null) 'retraction_status': release.retractionStatus,
      if (release != null)
        'archive': {
          'url': release.url,
          if (release.digest != null) 'sha256': release.digest,
          if (archiveRetrievedAt != null) 'retrieved_at': archiveRetrievedAt,
        },
      'archive_status': release?.digest == null
          ? 'metadata_unavailable'
          : archive != null
          ? 'verified_against_metadata'
          : suppliedVersions.contains(version)
          ? 'metadata_mismatch'
          : 'missing',
      if (changelogStatus != null) 'changelog_status': changelogStatus,
      if (changelog != null) 'changelog': changelog,
    });
  }
  final listingSource = _listingSource(source, bytes);
  return {
    'status': complete ? 'available' : 'partial',
    'registry': 'pub.dev',
    'package': name,
    'from': from,
    'to': to,
    if (descending) 'direction': 'descending',
    'retrieved_at': retrievedAt,
    'source': listingSource,
    if (includeTargetSdkConstraints)
      for (final sdk in _sdkEnvironmentFields.keys)
        'target_${sdk}_constraint': _targetSdkConstraint(
          sdk,
          metadata[to] == null ? null : rows[to]!.record?['pubspec'] as Map?,
          matchedArchives[to],
          listingSource['sha256']!,
        ),
    if (invalidMetadataRecords != 0)
      'invalid_metadata_records': invalidMetadataRecords,
    'releases': releases,
  };
}

Map<String, Object?> _sdkConstraint(Map pubspec, String sdk) {
  const invalid = {'status': 'invalid_constraint'};
  const notDeclared = {'status': 'not_declared'};
  if (!pubspec.containsKey('environment')) return notDeclared;
  final environment = pubspec['environment'];
  if (environment is! Map) return invalid;
  final field = _sdkEnvironmentFields[sdk]!;
  if (!environment.containsKey(field)) return notDeclared;
  final value = environment[field];
  // Pub treats an explicit null Flutter constraint as allowing any version.
  if (sdk == 'flutter' && value == null) {
    return {'status': 'declared', 'constraint': 'any'};
  }
  if (value is! String || value.length > _maxSdkConstraintLength) {
    return invalid;
  }
  final constraint = value.trim().replaceAll(_constraintWhitespace, ' ');
  if (!_constraintText.hasMatch(constraint) ||
      containsRecognizedCredential(constraint)) {
    return invalid;
  }
  try {
    VersionConstraint.parse(constraint);
  } on FormatException {
    return invalid;
  }
  return {'status': 'declared', 'constraint': constraint};
}

Map<String, Object?> _targetSdkConstraint(
  String sdk,
  Map? pubspec,
  Map<String, Object?>? matchedArchive,
  String listingDigest,
) {
  if (pubspec == null) return {'status': 'metadata_unavailable'};
  final listing = _sdkConstraint(pubspec, sdk);
  final archive = matchedArchive?['${sdk}_sdk_constraint'];
  if (archive is! Map || _sameSdkConstraint(listing, archive)) return listing;
  return {
    'status': 'conflicting_metadata',
    'listing_sha256': listingDigest,
    if (matchedArchive?['source'] case {'sha256': final String digest}
        when isPubArchiveDigest(digest))
      'archive_listing_sha256': digest,
  };
}

bool _sameSdkConstraint(Map listing, Map archive) {
  if (listing['status'] != archive['status']) return false;
  final listed = listing['constraint'];
  final archived = archive['constraint'];
  if (listed == archived) return true;
  if (listed is! String ||
      archived is! String ||
      archived.length > _maxSdkConstraintLength) {
    return false;
  }
  try {
    return VersionConstraint.parse(listed) == VersionConstraint.parse(archived);
  } on FormatException {
    return false;
  }
}

bool _isExactVersion(String version) =>
    version.length <= 64 && isExactSemanticVersion(version);

Version? _orderedVersion(Object? label) {
  if (label is! String || !_isExactVersion(label)) return null;
  try {
    return Version.parse(label);
  } on FormatException {
    return null;
  }
}

int _compareVersions(Version left, Version right) {
  final order = left.compareTo(right);
  return order == 0 ? left.toString().compareTo(right.toString()) : order;
}

List<Object?> _listingRecords(String name, List<int> bytes) {
  final Object? document;
  try {
    document = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw _invalid;
  } on StackOverflowError {
    throw _invalid;
  }
  if (document
      case {'name': final observed, 'versions': final List<Object?> rows}
      when observed == name) {
    return rows;
  }
  throw _invalid;
}

Map<String, String> _listingSource(Uri uri, List<int> bytes) => {
  'url': uri.toString(),
  'sha256': sha256.convert(bytes).toString(),
};

typedef _ArchiveMetadata = ({
  String url,
  String? digest,
  String? publishedAt,
  String retractionStatus,
});

_ArchiveMetadata? _archiveMetadata(String name, String version, Map release) {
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
    return null;
  }
  return (
    url: archiveUrl,
    digest: digest as String?,
    publishedAt: publishedAt,
    retractionStatus: retracted == true ? 'retracted' : 'not_retracted',
  );
}

bool _hasClassifiedNotes(Object? changelog) {
  if (changelog case {
    'exact_section': {'reviewed_coverage': {'status': 'complete'}},
  }) {
    return true;
  }
  if (changelog case {
    'exact_section':
        final Map section &&
        {
          'status': 'section_found',
          'explicit_findings': final List findings,
          'unclassified_lines_observed': 0,
        },
  }) {
    return findings.isNotEmpty &&
        section['findings_truncated'] != true &&
        section['scan_truncated'] != true;
  }
  return false;
}

String? _publishedAt(Object? value) {
  if (value is! String || !_utcTimestamp.hasMatch(value)) return null;
  final timestamp = DateTime.tryParse(value)?.toIso8601String();
  return timestamp != null && value.startsWith(timestamp.substring(0, 19))
      ? timestamp
      : null;
}
