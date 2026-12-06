import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'dart_release_inventory.dart';
import 'flutter_guidance_data.dart';
import 'project.dart';
import 'sdk_guidance_capture.dart';
import 'sdk_guidance_directory.dart';
import 'sdk_release_guidance.dart';

/// Examines an existing project-local copy of an official Flutter archive index.
final class FlutterReleaseCatalog {
  FlutterReleaseCatalog(this._project);

  static const supportedPlatforms = ['linux', 'macos', 'windows'];
  static const _baseUrl =
      'https://storage.googleapis.com/flutter_infra_release/releases';
  static const maxSnapshotBytes = 16 * 1024 * 1024;
  static const _maxCacheBytes = 4 * ((maxSnapshotBytes + 2) ~/ 3) + 4096;
  static const _cacheKind = 'flutter_release_archive_cache';

  static Uri snapshotUri(String platform) {
    if (!supportedPlatforms.contains(platform)) {
      throw const FormatException(
        'Flutter archive platform must be linux, macos or windows.',
      );
    }
    return Uri.parse('$_baseUrl/releases_$platform.json');
  }

  static ({String content, String sha256}) captureCache(
    List<int> bytes, {
    required String platform,
    required DateTime retrievedAt,
  }) {
    final uri = snapshotUri(platform);
    _parseArchive(_decodeSnapshot(bytes), platform);
    final digest = sha256.convert(bytes).toString();
    final document = {
      'schema_version': 1,
      'kind': _cacheKind,
      'archive_platform': platform,
      'source_url': uri.toString(),
      'retrieved_at': retrievedAt.toUtc().toIso8601String(),
      'snapshot_sha256': digest,
      'snapshot_base64': base64.encode(bytes),
    };
    return (content: '${jsonEncode(document)}\n', sha256: digest);
  }

  final Project _project;

  /// Reports the inclusive stable version range without downloading archives.
  ///
  /// A host catalog can contain multiple records for the same release and
  /// historical records without architecture metadata. Ambiguities and gaps
  /// are reported separately from the version and archive metadata.
  Map<String, Object?> inspect(
    String relativeSnapshot, {
    required String from,
    required String to,
    required String architecture,
    String platform = 'linux',
    String? dartArchive,
    List<String> guidance = const [],
    String? guidanceDirectory,
  }) {
    if (guidance.length > 64) {
      throw const FormatException('Select up to 64 SDK guidance captures.');
    }
    if (architecture != 'x64' && architecture != 'arm64') {
      throw const FormatException(
        'Flutter release architecture must be x64 or arm64.',
      );
    }
    final baseline = _Version.parse(from, 'Baseline version');
    final target = _Version.parse(to, 'Target version');
    if (baseline.compareTo(target) > 0) {
      throw const FormatException(
        'The target must be at or after the baseline version.',
      );
    }

    final uri = snapshotUri(platform);
    final local = _readArchiveInput(relativeSnapshot, platform, uri);
    final (stable: stable, currentRevision: currentRevision) = _parseArchive(
      local.document,
      platform,
    );
    if (!stable.containsKey(baseline.text) ||
        !stable.containsKey(target.text)) {
      throw const FormatException(
        'Both exact versions must be listed on the stable channel.',
      );
    }

    final entries = stable.values.where((records) {
      final version = records.first.version!;
      return version.compareTo(baseline) >= 0 && version.compareTo(target) <= 0;
    }).toList()..sort((a, b) => a.first.version!.compareTo(b.first.version!));

    final releases = <Map<String, Object?>>[];
    final guidanceInputs = <FlutterGuidanceInput>[];
    final gaps = <String>[];
    final unspecified = <String>[];
    final ambiguous = <String>[];
    for (final records in entries) {
      final version = records.first.version!.text;
      final explicit = records
          .where((row) => row.architecture == architecture)
          .toList();
      final candidates = explicit.isNotEmpty
          ? explicit
          : records.where((row) => row.architecture == null).toList();
      final role = switch ((version == baseline.text, version == target.text)) {
        (true, true) => 'baseline_and_target',
        (true, false) => 'baseline',
        (false, true) => 'target',
        (false, false) => 'intervening',
      };
      guidanceInputs.add((
        version: version,
        rangeRole: role,
        bundledDart: candidates.map((row) => row.dartVersion).toSet(),
        revisions: candidates.map((row) => row.revision).toSet(),
      ));
      if (candidates.isEmpty) {
        gaps.add(version);
        continue;
      }
      if (explicit.isEmpty) unspecified.add(version);

      final seen = <Object>{};
      final distinct =
          candidates.where((row) => seen.add(row.identity)).toList()
            ..sort((a, b) {
              final date = b.releasedAt.compareTo(a.releasedAt);
              return date == 0 ? a.revision.compareTo(b.revision) : date;
            });
      if (distinct.length > 1) ambiguous.add(version);
      releases.addAll(distinct.map((row) => row.report(role, _baseUrl)));
    }

    final dartInventory = dartArchive == null
        ? null
        : DartReleaseInventory.load(_project, dartArchive);
    final explicit = [
      for (final path in guidance) SdkGuidanceCapture.load(_project, path),
    ];
    final selected = guidanceDirectory == null
        ? null
        : SdkGuidanceDirectory.load(
            _project,
            guidanceDirectory,
            expected: sdkGuidanceSources(guidanceInputs, dartInventory),
            explicit: explicit,
          );
    return {
      'status': gaps.isEmpty && unspecified.isEmpty && ambiguous.isEmpty
          ? 'available'
          : 'partial',
      'from': baseline.text,
      'to': target.text,
      'architecture': architecture,
      'archive_platform': platform,
      'source': {
        'path': relativeSnapshot,
        'official_url': uri.toString(),
        'archive_base_url': _baseUrl,
        'snapshot_sha256': local.sha256,
        'current_stable_revision': currentRevision,
        'authenticity': local.retrievedAt == null
            ? 'unverified_local_snapshot'
            : 'recorded_local_cache',
        'retrieved_at': local.retrievedAt,
      },
      'releases': releases,
      'architecture_gaps': gaps,
      'architecture_unspecified': unspecified,
      'ambiguous_versions': ambiguous,
      'release_notes': _guidanceReferences(
        entries.map((records) => records.first.version!),
      ),
      if (selected != null) 'guidance_selection': selected.report,
      'release_guidance': sdkReleaseGuidance(
        guidanceInputs,
        dartInventory: dartInventory,
        captures: selected?.captures ?? explicit,
      ),
      'project_compatibility': {
        'status': 'unknown',
        'reason': 'The index does not verify project, dependency, or platform compatibility.',
      },
    };
  }

  ({Object? document, String sha256, String? retrievedAt}) _readArchiveInput(
    String relativeSnapshot,
    String platform,
    Uri uri,
  ) {
    final path = _project.resolve(relativeSnapshot);
    if (FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const FormatException(
        'The Flutter release snapshot must be a project-local file.',
      );
    }
    final input = File(path).openSync();
    final List<int> bytes;
    try {
      bytes = input.readSync(_maxCacheBytes + 1);
    } finally {
      input.closeSync();
    }
    if (bytes.length > _maxCacheBytes) {
      throw const FormatException(
        'The Flutter release archive cache exceeds its limit.',
      );
    }
    const oversize = FormatException(
      'The Flutter release snapshot exceeds 16 MiB.',
    );
    final Object? record;
    try {
      record = _decodeSnapshot(bytes, maxBytes: _maxCacheBytes);
    } on FormatException {
      if (bytes.length > maxSnapshotBytes) throw oversize;
      rethrow;
    }
    if (record is! Map<String, dynamic> || record['kind'] != _cacheKind) {
      if (bytes.length > maxSnapshotBytes) throw oversize;
      return (
        document: record,
        sha256: sha256.convert(bytes).toString(),
        retrievedAt: null,
      );
    }

    const invalid = FormatException('Invalid Flutter release archive cache.');
    if (record['schema_version'] != 1 ||
        record['archive_platform'] != platform ||
        record['source_url'] != uri.toString() ||
        record['snapshot_base64'] is! String) {
      throw invalid;
    }
    final retrievedAt = record['retrieved_at'];
    if (retrievedAt is! String ||
        _datePattern.stringMatch(retrievedAt) != retrievedAt ||
        DateTime.tryParse(retrievedAt)?.toIso8601String() != retrievedAt) {
      throw invalid;
    }
    final List<int> snapshot;
    try {
      snapshot = base64.decode(record['snapshot_base64'] as String);
    } on FormatException {
      throw invalid;
    }
    final digest = sha256.convert(snapshot).toString();
    if (snapshot.length > maxSnapshotBytes ||
        digest != record['snapshot_sha256']) {
      throw invalid;
    }
    return (
      document: _decodeSnapshot(snapshot),
      sha256: digest,
      retrievedAt: retrievedAt,
    );
  }

  static Object? _decodeSnapshot(
    List<int> bytes, {
    int maxBytes = maxSnapshotBytes,
  }) {
    if (bytes.length > maxBytes) {
      throw const FormatException(
        'The Flutter release snapshot exceeds its size limit.',
      );
    }
    try {
      return jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const FormatException(
        'The Flutter release snapshot must contain valid UTF-8 JSON.',
      );
    }
  }

  static ({Map<String, List<_Release>> stable, String currentRevision})
  _parseArchive(Object? decoded, String platform) {
    final snapshot = _mapping(decoded, 'Flutter release snapshot');
    if (snapshot['base_url'] != _baseUrl) {
      throw const FormatException(
        'Expected the official Flutter archive base_url.',
      );
    }
    final current = _mapping(snapshot['current_release'], 'current_release');
    if (!current.containsKey('stable')) {
      throw const FormatException(
        'The snapshot must identify the current stable revision.',
      );
    }
    final records = snapshot['releases'];
    if (records is! List || records.isEmpty) {
      throw const FormatException(
        'The snapshot releases must be a non-empty list.',
      );
    }

    final published = <String, Set<String>>{};
    final stable = <String, List<_Release>>{};
    for (var rowIndex = 0; rowIndex < records.length; rowIndex++) {
      final release = _Release.parse(records[rowIndex], rowIndex, platform);
      published.putIfAbsent(release.channel, () => {}).add(release.revision);
      if (release.version case final version?) {
        stable.putIfAbsent(version.text, () => []).add(release);
      }
    }
    for (final entry in current.entries) {
      final revision = _formatString(
        entry.value,
        _revisionPattern,
        'current_release revision',
      );
      if (!(published[entry.key]?.contains(revision) ?? false)) {
        throw const FormatException(
          'A current_release revision is missing from its channel.',
        );
      }
    }
    return (stable: stable, currentRevision: current['stable'] as String);
  }
}

const _guidanceCheckedOn = '2026-11-30';
const _docs = 'https://docs.flutter.dev/release';
const _verifiedSeries = {'3.44', '3.47', '3.50'};
const _flutterRaw = 'https://raw.githubusercontent.com/flutter/flutter';
const _stableChangelog =
    '$_flutterRaw/ae9b586f34a8443573f82ef57c3bf914a908cbf7/CHANGELOG.md';
const _changelog3479 =
    '$_flutterRaw/c197ca5199e9ee5661e865596c9c07294dfab51c/CHANGELOG.md';
const _stablePatchNotes = {
  '3.44.1',
  '3.44.2',
  '3.44.3',
  '3.44.4',
  '3.44.5',
  '3.44.6',
  '3.44.7',
  '3.44.8',
  '3.44.9',
  '3.47.1',
  '3.47.2',
  '3.47.3',
  '3.47.4',
  '3.47.5',
  '3.47.6',
  '3.47.7',
  '3.50.1',
};

Map<String, Object?> _guidanceReferences(Iterable<_Version> versions) {
  final series = <String>{};
  final patchReferences = <Map<String, String>>[];
  final missingPatches = <String>[];
  for (final version in versions) {
    final [major, minor, patch] = version.core;
    series.add('$major.$minor');
    if (patch == '0' && version.preRelease.isEmpty && version.build.isEmpty) {
      continue;
    }
    final changelog = switch (version.text) {
      '3.47.8' || '3.47.9' => _changelog3479,
      '3.50.2' => flutter3502Changelog.url,
      final text when _stablePatchNotes.contains(text) => _stableChangelog,
      _ => null,
    };
    if (changelog == null) {
      missingPatches.add(version.text);
    } else {
      patchReferences.add({
        'version': version.text,
        'changelog_url': changelog,
        if (version.text == '3.50.2')
          'checked_on': flutter3502Changelog.retrievedOn,
      });
    }
  }
  final selectedSeries = series.where(_verifiedSeries.contains);
  return {
    'status': selectedSeries.isEmpty ? 'unknown' : 'references_available',
    'checked_on': _guidanceCheckedOn,
    'series_references': [
      for (final version in selectedSeries)
        {
          'series': version,
          'release_notes_url': '$_docs/release-notes/release-notes-$version.0',
          'migration_guide_url':
              '$_docs/breaking-changes#released-in-flutter-${version.replaceAll('.', '-')}',
        },
    ],
    'series_without_reference': series
        .where((v) => !_verifiedSeries.contains(v))
        .toList(),
    'patch_references': patchReferences,
    'patches_without_reference': missingPatches,
    'limitations': [
      'References identify published notes checked on the indicated date.',
      'Release-note coverage, project applicability and compatibility need separate review.',
    ],
  };
}

final _revisionPattern = RegExp(r'^[a-f0-9]{40}$');
final _checksumPattern = RegExp(r'^[a-f0-9]{64}$');
final _channelPattern = RegExp(r'^[a-z][a-z0-9_-]*$');
final _architecturePattern = RegExp(r'^[a-z0-9_]+$');
final _datePattern = RegExp(
  r'^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(?:\.[0-9]{1,6})?Z$',
);
final _archiveNames = {
  'linux': RegExp(r'^flutter_linux_[A-Za-z0-9_.+-]+\.tar\.xz$'),
  'macos': RegExp(r'^flutter_macos_[A-Za-z0-9_.+-]+\.zip$'),
  'windows': RegExp(r'^flutter_windows_[A-Za-z0-9_.+-]+\.zip$'),
};
final _controlPattern = RegExp(r'[\x00-\x1f\x7f]');

Map<String, dynamic> _mapping(Object? value, String label) {
  if (value is! Map<String, dynamic>) {
    throw FormatException('$label must be a JSON object.');
  }
  return value;
}

String _formatString(Object? value, RegExp pattern, String label) {
  if (value is! String || !pattern.hasMatch(value)) {
    throw FormatException('Invalid $label.');
  }
  return value;
}

final class _Release {
  const _Release({
    required this.index,
    required this.channel,
    required this.publishedVersion,
    required this.version,
    required this.architecture,
    required this.revision,
    required this.releasedAt,
    required this.archive,
    required this.checksum,
    required this.dartVersion,
  });

  factory _Release.parse(Object? value, int index, String platform) {
    final label = 'release row $index';
    final row = _mapping(value, label);
    final channel = _formatString(
      row['channel'],
      _channelPattern,
      '$label channel',
    );
    final rawVersion = row['version'];
    if (rawVersion is! String ||
        rawVersion.trim().isEmpty ||
        _controlPattern.hasMatch(rawVersion)) {
      throw FormatException('Invalid $label version.');
    }
    final archive = row['archive'];
    final prefix = '$channel/$platform/';
    if (archive is! String || !archive.startsWith(prefix)) {
      throw FormatException('Invalid archive path in $label for $platform.');
    }
    final file = archive.substring(prefix.length);
    if (_archiveNames[platform]!.stringMatch(file) != file) {
      throw FormatException('Invalid archive path in $label for $platform.');
    }
    final date = _formatString(
      row['release_date'],
      _datePattern,
      '$label release_date',
    );
    final releasedAt = DateTime.tryParse(date);
    if (releasedAt == null ||
        releasedAt.toIso8601String().substring(0, 19) !=
            date.substring(0, 19)) {
      throw FormatException('Invalid $label release_date.');
    }
    final dartVersion = row['dart_sdk_version'];
    if (row.containsKey('dart_sdk_version') &&
        (dartVersion is! String ||
            dartVersion.trim().isEmpty ||
            _controlPattern.hasMatch(dartVersion))) {
      throw FormatException('Invalid $label dart_sdk_version.');
    }
    return _Release(
      index: index,
      channel: channel,
      publishedVersion: rawVersion,
      version: channel == 'stable'
          ? _Version.parse(rawVersion, '$label version')
          : null,
      architecture: row.containsKey('dart_sdk_arch')
          ? _formatString(
              row['dart_sdk_arch'],
              _architecturePattern,
              '$label dart_sdk_arch',
            )
          : null,
      revision: _formatString(row['hash'], _revisionPattern, '$label hash'),
      releasedAt: releasedAt,
      archive: archive,
      checksum: _formatString(row['sha256'], _checksumPattern, '$label sha256'),
      dartVersion: dartVersion as String?,
    );
  }

  final int index;
  final String channel;
  final String publishedVersion;
  final _Version? version;
  final String? architecture;
  final String revision;
  final DateTime releasedAt;
  final String archive;
  final String checksum;
  final String? dartVersion;

  Object get identity =>
      (architecture, revision, releasedAt, archive, checksum, dartVersion);

  Map<String, Object?> report(String role, String baseUrl) => {
    'version': version!.text,
    'published_version': publishedVersion,
    'role': role,
    'channel': channel,
    'architecture': architecture,
    'architecture_evidence': architecture == null
        ? 'missing_historical_field'
        : 'declared',
    'revision': revision,
    'release_date': releasedAt.toIso8601String(),
    'archive': archive,
    'archive_url': '$baseUrl/$archive',
    'sha256': checksum,
    'archive_verification': 'not_performed',
    'dart_sdk_version': dartVersion,
    'snapshot_row': index,
  };
}

final class _Version implements Comparable<_Version> {
  const _Version(this.text, this.core, this.preRelease, this.build);

  factory _Version.parse(String value, String label) {
    final match = _versionPattern.firstMatch(value);
    if (match == null) {
      throw FormatException('$label must be a version such as 3.50.1.');
    }
    final core = match[1]!.split('.');
    final preRelease = match[2]?.split('.') ?? const <String>[];
    if (preRelease.any(
      (part) =>
          part.length > 1 && part.startsWith('0') && _digits.hasMatch(part),
    )) {
      throw FormatException(
        '$label has an invalid numeric prerelease identifier.',
      );
    }
    return _Version(
      value.startsWith('v') ? value.substring(1) : value,
      core,
      preRelease,
      match[3]?.split('.') ?? const <String>[],
    );
  }

  static final _versionPattern = RegExp(
    r'^v?((?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*))'
    r'(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?'
    r'(?:\+([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?$',
  );
  static final _digits = RegExp(r'^[0-9]+$');

  final String text;
  final List<String> core;
  final List<String> preRelease;
  final List<String> build;

  @override
  int compareTo(_Version other) {
    final coreOrder = _compareIdentifiers(core, other.core);
    if (coreOrder != 0) return coreOrder;
    if (preRelease.isEmpty != other.preRelease.isEmpty) {
      return preRelease.isEmpty ? 1 : -1;
    }
    final prereleaseOrder = _compareIdentifiers(preRelease, other.preRelease);
    if (prereleaseOrder != 0) return prereleaseOrder;
    // SemVer ignores build metadata for precedence. Use it to break ties
    // among distinct stable Flutter labels such as historical hotfix tags.
    final buildOrder = _compareIdentifiers(build, other.build);
    return buildOrder == 0 ? text.compareTo(other.text) : buildOrder;
  }

  static int _compareIdentifiers(List<String> a, List<String> b) {
    for (var index = 0; index < a.length && index < b.length; index++) {
      final left = a[index];
      final right = b[index];
      final leftNumeric = _digits.hasMatch(left);
      final rightNumeric = _digits.hasMatch(right);
      final int order;
      if (leftNumeric && rightNumeric) {
        order = BigInt.parse(left).compareTo(BigInt.parse(right));
      } else if (leftNumeric != rightNumeric) {
        order = leftNumeric ? -1 : 1;
      } else {
        order = left.compareTo(right);
      }
      if (order != 0) return order;
    }
    return a.length.compareTo(b.length);
  }
}
