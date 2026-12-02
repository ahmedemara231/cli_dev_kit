import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:flutter_devkit/src/pub_package_archive.dart';
import 'package:flutter_devkit/src/sdk_guidance_capture.dart';
import 'package:flutter_devkit/src/sdk_release_guidance.dart';
import 'package:test/test.dart';

const _package = 'fixture_package';
const _version = '1.2.3+4';
const _sdk = 'pub-archive:$_package';
const _metadataUrl = 'https://pub.dev/api/packages/$_package';
const _archiveUrl = 'https://pub.dev/api/archives/$_package-1.2.3%2B4.tar.gz';

void main() {
  late Directory root;
  late Project project;

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-pub-archive-');
    project = Project.find(path: root.path);
  });
  tearDown(() => root.deleteSync(recursive: true));

  SdkGuidanceCapture load(
    List<int> archive, {
    String? digest,
    bool omit = false,
  }) {
    final metadata = utf8.encode(
      jsonEncode({
        'name': _package,
        'versions': [
          {
            'version': _version,
            'pubspec': {'name': _package, 'version': _version},
            'archive_url': _archiveUrl,
            if (digest != null) 'archive_sha256': digest,
          },
        ],
      }),
    );
    File(project.resolve('archive.json')).writeAsStringSync(
      jsonEncode({
        'schema_version': 1,
        'kind': 'sdk_release_guidance',
        'sdk': _sdk,
        'version': _version,
        'retrieved_at': '2026-12-02T04:30:00.000Z',
        'pub_version_metadata': _record(_metadataUrl, metadata),
        if (!omit) 'pub_package_archive': _record(_archiveUrl, archive),
      }),
    );
    return SdkGuidanceCapture.load(project, 'archive.json');
  }

  test(
    'offline preview selects official metadata and writes no files',
    () async {
      Future<int> run({required bool dryRun, required StringBuffer out}) =>
          DevKitCli(stdout: out, stderr: StringBuffer()).run([
            '--project',
            root.path,
            '--json',
            '--offline',
            'upgrade',
            'fetch-guidance',
            _sdk,
            _version,
            'archive.json',
            if (dryRun) '--dry-run',
          ]);
      await HttpOverrides.runZoned(() async {
        final preview = StringBuffer();
        expect(await run(dryRun: true, out: preview), 0);
        expect((jsonDecode(preview.toString()) as Map)['data'], {
          'sdk': _sdk,
          'version': _version,
          'official_url': _metadataUrl,
          'files': ['archive.json'],
          'dry_run': true,
        });
        expect(await run(dryRun: false, out: StringBuffer()), 5);
      }, createHttpClient: (_) => throw StateError('Unexpected HTTP client'));
      expect(root.listSync(), isEmpty);
    },
  );

  test(
    'replays exact archive independently of SDK and package applicability',
    () {
      final changelog = utf8.encode(
        '## 1.2.3+5\n- Breaking: Review only the requested version\n'
        '## 1.2.3+4\n- Breaking: Private fixture text\n- Unclassified fixture text\n',
      );
      final archive = _tar([
        _entry('nested/CHANGELOG.md', [65]),
        _entry('./ChangeLog.md', changelog),
      ]);
      final digest = sha256.convert(archive).toString();
      final capture = load(archive, digest: digest);
      final report = capture.report;
      expect(report['archive'], {
        'url': _archiveUrl,
        'sha256': digest,
        'bytes': archive.length,
        'status': 'verified_against_metadata',
      });
      expect(report['changelog_status'], 'available');
      expect(
        report['changelog'],
        containsPair('sha256', sha256.convert(changelog).toString()),
      );
      expect(report['changelog'], containsPair('bytes', changelog.length));
      expect((report['changelog'] as Map)['exact_section'], {
        'status': 'section_found',
        'section_line': 3,
        'explicit_findings': [
          {'line': 4, 'category': 'required_compatibility'},
        ],
        'unclassified_lines_observed': 1,
      });
      expect(report['compatibility_status'], 'pending');
      expect(report['project_applicability'], 'unverified');
      expect(jsonEncode(report), isNot(contains('Private fixture text')));
      expect(jsonEncode(report), isNot(contains('Unclassified fixture text')));
      final guidance = sdkReleaseGuidance(
        const [
          (
            version: '3.50.1',
            rangeRole: 'target',
            bundledDart: {'3.14.0'},
            revisions: <String>{},
          ),
        ],
        captures: [capture],
      );
      expect(guidance['selected_pub_package_archives'], [report]);
      expect(guidance['selected_pub_package_versions'], isNull);
      expect(guidance['unused_captures'], isNull);
    },
  );

  test('keeps changelog availability distinct from exact section evidence', () {
    for (final (headings, status) in [
      ('## 1.2.3+5\n## 1.2.3\n', 'section_unavailable'),
      ('## 1.2.3+4\n## [1.2.3+4]\n', 'ambiguous_section'),
    ]) {
      final archive = _tar([_entry('CHANGELOG.md', utf8.encode(headings))]);
      final report = load(
        archive,
        digest: sha256.convert(archive).toString(),
      ).report;
      expect(report['changelog_status'], 'available');
      expect((report['changelog'] as Map)['exact_section'], {'status': status});
    }
  });

  group('selected archives in an offline Flutter upgrade plan', () {
    const baseline = '3.47.8';
    const target = '3.47.9';
    const privateHost = 'packages.example.invalid/private-registry';
    final archive = _tar([_entry('CHANGELOG.md', utf8.encode('## $_version'))]);
    final digest = sha256.convert(archive).toString();

    setUp(() {
      load(archive, digest: digest);
      File(project.resolve('releases.json')).writeAsStringSync(
        jsonEncode({
          'base_url':
              'https://storage.googleapis.com/flutter_infra_release/releases',
          'current_release': {'stable': 'b' * 40},
          'releases': [
            for (final (version, marker) in [(baseline, 'a'), (target, 'b')])
              {
                'hash': marker * 40,
                'channel': 'stable',
                'version': version,
                'release_date': '2026-11-20T00:00:00.000Z',
                'archive': 'stable/linux/flutter_linux_$version-stable.tar.xz',
                'sha256': marker * 64,
                'dart_sdk_arch': 'x64',
              },
          ],
        }),
      );
    });

    Future<Map<String, Object?>> plan({bool selectArchive = true}) async {
      final out = StringBuffer();
      var requestedHttpClient = false;
      final code = await HttpOverrides.runZoned(
        () => DevKitCli(stdout: out, stderr: StringBuffer()).run([
          '--project',
          root.path,
          '--json',
          '--offline',
          'upgrade',
          'flutter',
          '--from',
          baseline,
          '--to',
          target,
          '--release-archive',
          'releases.json',
          if (selectArchive) ...['--guidance', 'archive.json'],
        ]),
        createHttpClient: (_) {
          requestedHttpClient = true;
          throw StateError('Unexpected HTTP client');
        },
      );
      expect(requestedHttpClient, isFalse);
      expect(code, 4, reason: out.toString());
      expect(out.toString(), isNot(contains(privateHost)));
      return (jsonDecode(out.toString()) as Map)['data']
          as Map<String, Object?>;
    }

    String lockfile({
      String? lockedDigest,
      String version = _version,
      String url = 'https://pub.dev',
    }) {
      final digestField = lockedDigest == null
          ? ''
          : ', sha256: "$lockedDigest"';
      return '''
packages:
  $_package:
    dependency: transitive
    description: {name: $_package, url: "$url"$digestField}
    source: hosted
    version: "$version"
''';
    }

    for (final (label, contents, lockfileStatus, expectedPackage) in [
      (
        'matches the exact pub.dev version and digest',
        lockfile(lockedDigest: digest),
        'observed',
        {
          'status': 'matched',
          'locked_version': _version,
          'source': 'pub_dev',
          'changelog_status': 'available',
        },
      ),
      (
        'reports a digest mismatch',
        lockfile(lockedDigest: 'c' * 64),
        'observed',
        {
          'status': 'digest_mismatch',
          'locked_version': _version,
          'source': 'pub_dev',
        },
      ),
      (
        'reports a missing digest',
        lockfile(),
        'observed',
        {
          'status': 'digest_unavailable',
          'locked_version': _version,
          'source': 'pub_dev',
        },
      ),
      (
        'reports an invalid digest',
        lockfile(lockedDigest: 'invalid-digest'),
        'observed',
        {
          'status': 'digest_invalid',
          'locked_version': _version,
          'source': 'pub_dev',
        },
      ),
      (
        'reports an alternate source even when version and digest match',
        lockfile(lockedDigest: digest, url: 'https://$privateHost'),
        'observed',
        {
          'status': 'source_unmatched',
          'locked_version': _version,
          'source': 'alternate_hosted',
        },
      ),
      (
        'requires the build suffix even when the digest matches',
        lockfile(lockedDigest: digest, version: '1.2.3'),
        'observed',
        {
          'status': 'version_unmatched',
          'locked_version': '1.2.3',
          'source': 'pub_dev',
        },
      ),
      (
        'reports an invalid package version',
        lockfile(lockedDigest: digest, version: '^1.2.3'),
        'observed',
        {'status': 'invalid_entry'},
      ),
      (
        'reports a package absent from the lockfile',
        'packages: {}\n',
        'observed',
        {'status': 'not_recorded'},
      ),
      (
        'reports an unreadable lockfile document',
        'packages: [\n',
        'invalid',
        {'status': 'lockfile_unavailable'},
      ),
      (
        'reports an absent lockfile',
        null,
        'absent',
        {'status': 'lockfile_unavailable'},
      ),
    ]) {
      test(label, () async {
        final file = File(project.resolve('pubspec.lock'));
        final bytes = contents == null ? null : utf8.encode(contents);
        if (bytes != null) file.writeAsBytesSync(bytes);

        final result = await plan();
        expect((result['migration_assessments'] as List).single, {
          'id': 'public_package_archives',
          'classification': 'dependency_evidence',
          'status': lockfileStatus == 'observed' ? 'observed' : 'partial',
          'lockfile': {
            'path': 'pubspec.lock',
            'status': lockfileStatus,
            if (lockfileStatus == 'observed')
              'sha256': sha256.convert(bytes!).toString(),
          },
          'packages': [
            {
              'name': _package,
              'captured_version': _version,
              ...expectedPackage,
            },
          ],
          'target_resolution': 'pending',
          'compatibility_status': 'pending',
        });
        expect(file.existsSync() ? file.readAsBytesSync() : null, bytes);
      });
    }

    test('requires explicit selection of the existing archive cache', () async {
      File(project.resolve('pubspec.lock'))
          .writeAsStringSync(lockfile(lockedDigest: digest));
      expect(
        (await plan(selectArchive: false))['migration_assessments'],
        isNull,
      );
    });

    test('preserves the matched archive changelog status', () async {
      final archiveWithoutChangelog = _tar([
        _entry('lib/example.dart', [65]),
      ]);
      final lockedDigest = sha256.convert(archiveWithoutChangelog).toString();
      load(archiveWithoutChangelog, digest: lockedDigest);
      File(project.resolve('pubspec.lock'))
          .writeAsStringSync(lockfile(lockedDigest: lockedDigest));

      final result = await plan();
      final assessment =
          (result['migration_assessments'] as List).single as Map;
      expect(assessment['packages'], [
        {
          'name': _package,
          'captured_version': _version,
          'locked_version': _version,
          'status': 'matched',
          'source': 'pub_dev',
          'changelog_status': 'missing',
        },
      ]);
    });
  });

  test(
    'refuses missing archive and publisher digest or self-consistent drift',
    () {
      final archive = _tar([
        _entry('CHANGELOG.md', [65]),
      ]);
      final digest = sha256.convert(archive).toString();
      expect(() => load(archive), throwsFormatException);
      expect(
        () => load(archive, digest: digest, omit: true),
        throwsFormatException,
      );
      expect(
        () => load(
          _tar([
            _entry('CHANGELOG.md', [66]),
          ]),
          digest: digest,
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('published SHA-256'),
          ),
        ),
      );
      final file = File(project.resolve('archive.json'));
      final cache = jsonDecode(file.readAsStringSync()) as Map;
      (cache['pub_package_archive'] as Map)['url'] = 'https://example.invalid/';
      file.writeAsStringSync(jsonEncode(cache));
      expect(
        () => SdkGuidanceCapture.load(project, 'archive.json'),
        throwsFormatException,
      );
    },
  );

  test(
    'keeps archive integrity distinct from missing or unreadable changelog',
    () {
      for (final (archive, status) in [
        (
          _tar([
            _entry('lib/CHANGELOG.md', [65]),
          ]),
          'missing',
        ),
        (
          _tar([
            _entry('CHANGELOG.md', [65]),
            _entry('./changelog.md', [66]),
          ]),
          'ambiguous',
        ),
        (_tar([_entry('CHANGELOG.md', [], type: '2')]), 'not_regular'),
        (
          _tar([
            _entry('PaxHeader', [], type: 'x'),
            _entry('CHANGELOG.md', [65]),
          ]),
          'unsupported_archive',
        ),
        (
          _tar([
            _entry('CHANGELOG.md', [255]),
          ]),
          'invalid_utf8',
        ),
        (
          _tar([_entry('CHANGELOG.md', List.filled(512 * 1024 + 1, 65))]),
          'too_large',
        ),
        (gzip.encode(List.filled(32 * 1024 * 1024 + 1, 0)), 'too_large'),
        (
          _tar([
            _entry('CHANGELOG.md', [65]),
          ]).sublist(0, 21),
          'invalid_archive',
        ),
        (
          _tar([
            _entry('CHANGELOG.md', [65])..[0] = 65,
          ]),
          'invalid_archive',
        ),
        (gzip.encode(_entry('CHANGELOG.md', [65])), 'invalid_archive'),
      ]) {
        final report = load(
          archive,
          digest: sha256.convert(archive).toString(),
        ).report;
        expect(
          report['archive'],
          containsPair('status', 'verified_against_metadata'),
        );
        expect(report['changelog_status'], status);
        expect(report['changelog'], isNull);
      }
    },
  );

  test('rejects CRC corruption and extra gzip members', () {
    final gzipBytes = _tar([
      _entry('CHANGELOG.md', [65]),
    ]);
    expect(
      inspectPubPackageChangelog([
        ...gzipBytes,
        ...List.filled(666, 0),
      ], version: _version)['status'],
      'available',
    );
    final badCrc = gzipBytes.toList()..[gzipBytes.length - 8] ^= 1;
    expect(
      inspectPubPackageChangelog(badCrc, version: _version)['status'],
      'invalid_archive',
    );
    expect(
      inspectPubPackageChangelog([
        ...gzipBytes,
        ...gzipBytes,
      ], version: _version)['status'],
      'invalid_archive',
    );
  });
}

Map<String, String> _record(String url, List<int> bytes) => {
  'url': url,
  'sha256': sha256.convert(bytes).toString(),
  'base64': base64.encode(bytes),
};

List<int> _tar(List<List<int>> entries) => gzip.encode([
  for (final entry in entries) ...entry,
  ...List.filled(1024, 0),
]);

List<int> _entry(String path, List<int> data, {String type = '0'}) {
  final header = List.filled(512, 0);
  void write(int start, String text) {
    header.setAll(start, ascii.encode(text));
  }

  write(0, path);
  write(100, '0000644\x00');
  write(108, '0000000\x00');
  write(116, '0000000\x00');
  write(124, '${data.length.toRadixString(8).padLeft(11, '0')}\x00');
  write(136, '00000000000\x00');
  write(148, '        ');
  write(156, type);
  write(257, 'ustar\x0000');
  final sum = header.fold(0, (total, byte) => total + byte);
  write(148, '${sum.toRadixString(8).padLeft(6, '0')}\x00 ');
  return [
    ...header,
    ...data,
    ...List.filled((512 - data.length % 512) % 512, 0),
  ];
}
