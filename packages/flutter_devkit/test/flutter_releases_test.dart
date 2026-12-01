import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/flutter_releases.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _baseUrl =
    'https://storage.googleapis.com/flutter_infra_release/releases';

Map<String, Object?> _row(
  String version,
  String marker, {
  String channel = 'stable',
  String platform = 'linux',
  String? architecture = 'x64',
  String date = '2026-02-01T03:04:05.123456Z',
  String? dart = '3.14.0',
}) => {
  'version': version,
  'channel': channel,
  if (architecture != null) 'dart_sdk_arch': architecture,
  'hash': marker * 40,
  'sha256': marker * 64,
  'archive':
      '$channel/$platform/flutter_${platform}_${architecture == 'arm64' ? 'arm64_' : ''}$version-$channel.${platform == 'linux' ? 'tar.xz' : 'zip'}',
  'release_date': date,
  if (dart != null) 'dart_sdk_version': dart,
};

Map<String, Object?> _snapshot(
  List<Map<String, Object?>> rows, {
  Map<String, Object?>? current,
}) => {
  'base_url': _baseUrl,
  'current_release': current ?? {'stable': rows.first['hash']},
  'releases': rows,
};

List<Map<String, Object?>> _releases(Map<String, Object?> result) =>
    result['releases'] as List<Map<String, Object?>>;

void main() {
  late Directory root;
  late File snapshot;
  late FlutterReleaseCatalog catalog;

  void save(Map<String, Object?> document) =>
      snapshot.writeAsStringSync(jsonEncode(document));

  Map<String, Object?> inspect(
    String from,
    String to, {
    String architecture = 'x64',
    String path = 'releases.json',
    String platform = 'linux',
  }) => catalog.inspect(
    path,
    from: from,
    to: to,
    architecture: architecture,
    platform: platform,
  );

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit_releases_');
    snapshot = File(p.join(root.path, 'releases.json'));
    catalog = FlutterReleaseCatalog(Project.find(path: root.path));
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('classifies reviewed Flutter and independent Dart range findings', () {
    save(
      _snapshot([
        _row('3.50.1', 'a', dart: '3.14.0'),
        _row('3.50.0', 'b', dart: '3.14.0'),
        _row('3.47.9', 'c', dart: '3.13.7'),
        _row('3.47.8', 'd', dart: '3.13.7'),
        _row('3.47.7', 'e', dart: '3.13.5'),
      ]),
    );
    final guidance = inspect('3.47.7', '3.50.1')['release_guidance'] as Map;
    expect(guidance['status'], 'partial');
    expect(guidance['flutter_without_reviewed_findings'], isEmpty);
    final flutter = (guidance['flutter'] as List).cast<Map>();
    expect(flutter.map((entry) => entry['version']), [
      '3.47.7',
      '3.47.8',
      '3.47.9',
      '3.50.0',
      '3.50.1',
    ]);
    expect(flutter.first['role'], 'baseline');
    expect(flutter.last['role'], 'target');
    expect(
      (flutter[3]['findings'] as List).map((entry) => entry['category']),
      containsAll(['deprecation', 'required_compatibility']),
    );
    final dart = guidance['dart_range'] as Map;
    expect(dart['status'], 'reviewed_entries_only');
    expect(dart['from'], '3.13.5');
    expect(dart['to'], '3.14.0');
    final versions = (dart['versions'] as List).cast<Map>();
    expect(versions.map((entry) => entry['version']), [
      '3.13.5',
      '3.13.6',
      '3.13.7',
      '3.14.0',
    ]);
    expect(versions[1]['reported_in_flutter_archives'], isFalse);
    final finding = (versions[1]['findings'] as List).single as Map;
    expect(finding['id'], 'dart-64410');
    expect(finding['category'], 'compatibility_fix');
    expect(finding['project_applicability'], 'unverified');
    final source = finding['source'] as Map;
    expect(source['section'], '3.13.6');
    expect(source['retrieved_on'], '2026-12-01');
    expect(
      source['url'],
      'https://raw.githubusercontent.com/dart-lang/sdk/'
      '0edc81df4fa2060ca4ca80bf2f91c4b5a2616004/CHANGELOG.md',
    );
    expect(
      source['sha256'],
      '0e521d64d901d3dedce8f77b1ec7bdf15073e36c492b715918251cc22ed789af',
    );
  });

  test('distinguishes unknown guidance from unresolved Dart endpoints', () {
    save(
      _snapshot([
        _row('3.50.2', 'a', dart: '3.14.1'),
        _row('3.50.1', 'b', dart: '3.14.0', architecture: 'arm64'),
        _row('3.47.9', 'c', dart: '3.13.7'),
        _row('3.47.9', 'd', dart: null),
      ]),
    );
    final guidance = inspect('3.47.9', '3.50.2')['release_guidance'] as Map;
    expect(guidance['flutter_without_reviewed_findings'], ['3.50.2']);
    final flutter = (guidance['flutter'] as List).cast<Map>();
    expect(flutter[0]['bundled_dart_status'], 'incomplete');
    expect(flutter[1]['bundled_dart_status'], 'unavailable');
    expect(flutter[1]['status'], 'reviewed_findings');
    expect(flutter[2]['status'], 'review_unavailable');
    final dart = guidance['dart_range'] as Map;
    expect(dart['status'], 'endpoints_unresolved');
    expect(dart['from'], isNull);
    expect(dart['to'], '3.14.1');
    expect(dart['bundled_versions_without_reviewed_findings'], ['3.14.1']);
    expect((dart['versions'] as List).map((row) => row['version']), [
      '3.13.7',
      '3.14.1',
    ]);
  });

  test('replays captured bytes with a source, timestamp and checked hash', () {
    final original = utf8.encode(
      '${jsonEncode(_snapshot([_row('3.50.1', 'a', platform: 'macos')]))}\n',
    );
    final cache = FlutterReleaseCatalog.captureCache(
      original,
      platform: 'macos',
      retrievedAt: DateTime.utc(2026, 12, 1, 3, 4, 5),
    );
    snapshot.writeAsStringSync(cache.content);
    final report = inspect('3.50.1', '3.50.1', platform: 'macos');
    final source = report['source'] as Map;
    expect(source['authenticity'], 'recorded_local_cache');
    expect(source['retrieved_at'], '2026-12-01T03:04:05.000Z');
    expect(source['official_url'], '$_baseUrl/releases_macos.json');
    expect(source['snapshot_sha256'], sha256.convert(original).toString());
    expect(source['snapshot_sha256'], cache.sha256);
    expect(snapshot.readAsStringSync(), cache.content);
    expect(() => inspect('3.50.1', '3.50.1'), throwsFormatException);

    final envelope = jsonDecode(cache.content) as Map<String, dynamic>;
    for (final change in {
      'schema_version': 2,
      'snapshot_base64': base64.encode([0]),
      'snapshot_sha256': '0' * 64,
      'source_url': 'https://example.invalid/releases_macos.json',
      'retrieved_at': '2026-02-30T00:00:00.000Z',
    }.entries) {
      save({...envelope, change.key: change.value});
      expect(
        () => inspect('3.50.1', '3.50.1', platform: 'macos'),
        throwsFormatException,
        reason: change.key,
      );
    }
    expect(
      () => FlutterReleaseCatalog.captureCache(
        utf8.encode('{}'),
        platform: 'macos',
        retrievedAt: DateTime.utc(2026, 12, 1),
      ),
      throwsFormatException,
    );
  });

  test('sorts stable releases numerically and reports snapshot provenance', () {
    save(
      _snapshot(
        [
          _row('3.10.2', 'c'),
          _row('3.9.9', 'a'),
          _row('3.10.1', 'b'),
          _row('3.10.3', 'd', channel: 'beta'),
        ],
        current: {'stable': 'c' * 40, 'beta': 'd' * 40},
      ),
    );
    final originalBytes = snapshot.readAsBytesSync();
    final result = inspect('3.9.9', '3.10.2');
    expect(result['status'], 'available');
    expect(_releases(result).map((row) => row['version']), [
      '3.9.9',
      '3.10.1',
      '3.10.2',
    ]);
    expect(_releases(result).map((row) => row['role']), [
      'baseline',
      'intervening',
      'target',
    ]);
    final target = _releases(result).last;
    expect(target['revision'], 'c' * 40);
    expect(target['sha256'], 'c' * 64);
    expect(target['release_date'], '2026-02-01T03:04:05.123456Z');
    expect(target['dart_sdk_version'], '3.14.0');
    expect(target['snapshot_row'], 0);
    expect(target['archive_verification'], 'not_performed');
    expect(
      target['archive_url'],
      '$_baseUrl/stable/linux/flutter_linux_3.10.2-stable.tar.xz',
    );

    final source = result['source'] as Map;
    expect(source['current_stable_revision'], 'c' * 40);
    expect(source['official_url'], '$_baseUrl/releases_linux.json');
    expect(source['snapshot_sha256'], sha256.convert(originalBytes).toString());
    expect(source['authenticity'], 'unverified_local_snapshot');
    expect(source['retrieved_at'], isNull);
    expect((result['release_notes'] as Map)['status'], 'unknown');
    expect((result['project_compatibility'] as Map)['status'], 'unknown');
    expect(snapshot.readAsBytesSync(), originalBytes);
  });

  test(
    'validates exact archive host, package type and architecture coverage',
    () {
      for (final host in ['macos', 'windows']) {
        save(
          _snapshot(
            [
              _row('3.50.1', 'a', platform: host, architecture: 'arm64'),
              _row('3.50.0', 'b', platform: host),
              _row('3.51.0', 'c', platform: host, channel: 'beta'),
            ],
            current: {'stable': 'a' * 40, 'beta': 'c' * 40},
          ),
        );
        final report = inspect(
          '3.50.0',
          '3.50.1',
          platform: host,
          architecture: 'arm64',
        );
        expect(report['archive_platform'], host);
        expect(report['status'], 'partial');
        expect(report['architecture_gaps'], ['3.50.0']);
        expect(
          (report['source'] as Map)['official_url'],
          '$_baseUrl/releases_$host.json',
        );
        expect(
          _releases(report).single['archive_url'],
          '$_baseUrl/stable/$host/flutter_${host}_arm64_3.50.1-stable.zip',
        );
        expect(() => inspect('3.50.0', '3.50.1'), throwsFormatException);
        final version = _row('3.50.1', 'a', platform: host);
        version['archive'] =
            'stable/$host/flutter_${host}_3.50.1-stable.tar.xz';
        save(_snapshot([version]));
        expect(
          () => inspect('3.50.1', '3.50.1', platform: host),
          throwsFormatException,
        );
      }
      expect(
        () => inspect('3.50.1', '3.50.1', platform: 'android'),
        throwsFormatException,
      );
    },
  );

  test('links verified series and patches without filling guidance gaps', () {
    save(
      _snapshot([
        _row('3.44.0', 'a'),
        _row('3.44.1', 'b'),
        _row('3.47.8', 'c'),
        _row('3.47.9', 'd'),
        _row('3.47.10', 'e'),
        _row('3.50.1', 'f'),
      ]),
    );
    final result = inspect('3.44.0', '3.50.1');
    final notes = result['release_notes'] as Map;
    final series = (notes['series_references'] as List).cast<Map>();
    final patches = (notes['patch_references'] as List).cast<Map>();
    expect(notes['status'], 'references_available');
    expect(series.map((entry) => entry['series']), ['3.44', '3.47', '3.50']);
    expect(
      series.last['migration_guide_url'],
      endsWith('#released-in-flutter-3-50'),
    );
    expect(patches.map((entry) => entry['version']), [
      '3.44.1',
      '3.47.8',
      '3.47.9',
      '3.50.1',
    ]);
    expect(
      patches[1]['changelog_url'],
      contains('c197ca5199e9ee5661e865596c9c07294dfab51c'),
    );
    expect(notes['patches_without_reference'], ['3.47.10']);
    expect((result['project_compatibility'] as Map)['status'], 'unknown');
  });

  test('reports absence of architecture separately from mismatched rows', () {
    save(
      _snapshot([
        _row('3.2.0', 'a', architecture: 'arm64'),
        _row('3.2.0', 'b'),
        _row('3.1.0', 'c'),
        _row('3.0.0', 'd', architecture: null, dart: null),
      ]),
    );
    final result = inspect('3.0.0', '3.2.0', architecture: 'arm64');
    expect(result['status'], 'partial');
    expect(result['architecture_gaps'], ['3.1.0']);
    expect(result['architecture_unspecified'], ['3.0.0']);
    expect(_releases(result).map((row) => row['architecture']), [
      null,
      'arm64',
    ]);
    expect(_releases(result).first['dart_sdk_version'], isNull);
    expect(
      _releases(result).first['architecture_evidence'],
      'missing_historical_field',
    );
    expect(_releases(result).last['architecture_evidence'], 'declared');
  });

  test(
    'keeps distinct conflicting rows and deduplicates identical records',
    () {
      final earlier = _row('3.13.3', 'b', date: '2023-09-07T17:19:53Z');
      save(
        _snapshot([
          _row('3.13.3', 'a', date: '2023-09-13T19:53:41Z'),
          earlier,
          earlier,
        ]),
      );
      final result = inspect('3.13.3', '3.13.3');
      expect(result['status'], 'partial');
      expect(result['ambiguous_versions'], ['3.13.3']);
      expect(_releases(result).map((row) => row['revision']), [
        'a' * 40,
        'b' * 40,
      ]);
      expect(_releases(result).map((row) => row['role']).toSet(), [
        'baseline_and_target',
      ]);
    },
  );

  test(
    'includes stable historical hotfixes and sorts numeric build identifiers',
    () {
      save(
        _snapshot([
          _row('v1.12.13+hotfix.10', 'a', architecture: null, dart: null),
          _row('v1.12.13+hotfix.2', 'b', architecture: null, dart: null),
          _row('v1.12.13+hotfix.9', 'c', architecture: null, dart: null),
          _row('v1.12.13+hotfix.1', 'd', architecture: null, dart: null),
        ]),
      );
      final result = inspect('v1.12.13+hotfix.2', '1.12.13+hotfix.10');
      expect(_releases(result).map((row) => row['version']), [
        '1.12.13+hotfix.2',
        '1.12.13+hotfix.9',
        '1.12.13+hotfix.10',
      ]);
      expect(_releases(result).first['published_version'], 'v1.12.13+hotfix.2');
    },
  );

  test('requires exact stable versions and a forward range', () {
    save(
      _snapshot([
        _row('3.2.0', 'a'),
        _row('3.1.0', 'b'),
        _row('3.3.0-1.0.pre', 'c', channel: 'beta'),
      ]),
    );
    expect(() => inspect('3.2.0', '3.1.0'), throwsFormatException);
    expect(() => inspect('3.1', '3.2.0'), throwsFormatException);
    expect(() => inspect('3.1.0', '3.3.0-1.0.pre'), throwsFormatException);
    expect(
      () => inspect('3.1.0', '3.2.0', architecture: 'mips'),
      throwsFormatException,
    );
  });

  test('rejects malformed or inconsistent archive snapshot data', () {
    final row = _row('3.2.0', 'a');
    final document = _snapshot([row]);
    final fixtures = <Map<String, Object?>>[
      {...document, 'base_url': 'https://unofficial.invalid/releases'},
      {...document, 'current_release': []},
      {
        ...document,
        'current_release': {'stable': '9' * 40},
      },
      {...document, 'releases': []},
      _snapshot([
        {...row, 'release_date': '2026-02-30T03:04:05Z'},
      ]),
      _snapshot([
        {...row, 'sha256': 'bad'},
      ]),
      _snapshot([
        {
          ...row,
          'archive': 'stable/linux/../flutter_linux_3.2.0-stable.tar.xz',
        },
      ]),
      _snapshot([
        {...row, 'archive': 'stable/macos/flutter_macos_3.2.0-stable.zip'},
      ]),
      _snapshot([
        {...row, 'dart_sdk_arch': ''},
      ]),
    ];
    for (final fixture in fixtures) {
      save(fixture);
      expect(() => inspect('3.2.0', '3.2.0'), throwsFormatException);
    }
    snapshot.writeAsStringSync('{ invalid }');
    expect(() => inspect('3.2.0', '3.2.0'), throwsFormatException);
  });

  test('rejects missing and escaping snapshot paths', () {
    expect(() => inspect('3.2.0', '3.2.0'), throwsFormatException);
    expect(
      () => inspect('3.2.0', '3.2.0', path: '../release.json'),
      throwsFormatException,
    );
    expect(
      () => inspect('3.2.0', '3.2.0', path: root.path),
      throwsFormatException,
    );
  });

  test('rejects oversized snapshots before decoding them', () {
    final out = snapshot.openSync(mode: FileMode.write);
    try {
      out.truncateSync(16 * 1024 * 1024 + 1);
    } finally {
      out.closeSync();
    }
    expect(
      () => inspect('3.2.0', '3.2.0'),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('exceeds 16 MiB'),
        ),
      ),
    );
  });

  test('rejects symlinks to an existing snapshot', () {
    save(_snapshot([_row('3.2.0', 'a')]));
    Link(p.join(root.path, 'linked.json')).createSync(snapshot.path);
    expect(
      () => inspect('3.2.0', '3.2.0', path: 'linked.json'),
      throwsFormatException,
    );
  }, skip: Platform.isWindows);
}
