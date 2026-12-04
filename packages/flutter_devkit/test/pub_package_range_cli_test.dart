import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _package = 'range_fixture';
const _baseline = '1.2.3-alpha.2';
const _retracted = '1.2.3-alpha.10';
const _build = '1.2.3+2';
const _target = '1.2.3+10';
const _targetWithoutDigest = '1.2.4';
const _retrievedAt = '2026-12-02T04:30:00.000Z';

void main() {
  late Directory root;
  late List<int> listing;
  late String archiveDigest;
  late String targetDigest;
  const classifiedText = 'Publisher fixture text';

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-pub-range-');
    addTearDown(() => root.deleteSync(recursive: true));
    final archive = _archive('## $_build\n- Breaking: $classifiedText\n');
    archiveDigest = sha256.convert(archive).toString();
    listing = _listing(_package, [
      _release(_package, _targetWithoutDigest),
      _release(_package, _target, digest: 'a' * 64),
      _release(_package, _retracted, digest: 'b' * 64, retracted: true),
      _release(_package, _build, digest: archiveDigest),
      _release(_package, _baseline),
      _release(_package, '1.2.3-alpha.1'),
    ]);
    _writeCache(root, 'listing.json', _package, _baseline, listing);
    _writeArchive(root, 'build.json', _package, _build, archive);
    final targetArchive = _archive(
      '## $_target\n- Deprecated: $classifiedText\n',
    );
    targetDigest = sha256.convert(targetArchive).toString();
    _writeArchive(root, 'target.json', _package, _target, targetArchive);
    _writeArchive(root, 'other.json', 'other_fixture', _build, archive);
  });

  List<String> interval({String from = _baseline, String to = _target}) => [
    '--from',
    from,
    '--to',
    to,
  ];

  Map<String, Object?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): switch (entry) {
        File() => base64Encode(entry.readAsBytesSync()),
        Link() => entry.targetSync(),
        _ => null,
      },
  };

  Future<Map<String, dynamic>> run(
    List<String> options,
    int expected, {
    List<String> command = const ['package-releases', 'listing.json'],
  }) async {
    final before = snapshot();
    final out = StringBuffer();
    final errors = StringBuffer();
    var httpRequested = false;
    final code = await HttpOverrides.runZoned(
      () => DevKitCli(stdout: out, stderr: errors).run([
        '--project',
        root.path,
        '--json',
        '--offline',
        'upgrade',
        ...command,
        ...options,
      ]),
      createHttpClient: (_) {
        httpRequested = true;
        throw StateError('Unexpected HTTP client');
      },
    );
    expect(httpRequested, isFalse);
    expect(snapshot(), before);
    expect(code, expected, reason: '$out\n$errors');
    expect(errors.toString(), isEmpty);
    expect(out.toString(), isNot(contains(classifiedText)));
    final report = jsonDecode(out.toString()) as Map<String, dynamic>;
    if (expected == 2) expect(report['status'], 'invalid_input');
    return report['data'] as Map<String, dynamic>;
  }

  test(
    'reports the inclusive cached interval and per-release archive gaps',
    () async {
      final report = await run([
        ...interval(),
        '--guidance',
        'target.json',
        '--guidance',
        'build.json',
      ], 4);
      expect(report, containsPair('path', 'listing.json'));
      expect(report, containsPair('status', 'partial'));
      expect(report, containsPair('registry', 'pub.dev'));
      expect(report, containsPair('package', _package));
      expect(report, containsPair('from', _baseline));
      expect(report, containsPair('to', _target));
      expect(report, containsPair('retrieved_at', _retrievedAt));
      expect(report['source'], {
        'url': _metadataUrl(_package),
        'sha256': sha256.convert(listing).toString(),
      });

      final releases = (report['releases'] as List).cast<Map>();
      expect(releases.map((row) => row['version']), [
        _baseline,
        _retracted,
        _build,
        _target,
      ]);
      expect(releases.map((row) => row['role']), [
        'baseline',
        'intervening',
        'intervening',
        'target',
      ]);
      expect(
        releases.map((row) => row['metadata_status']),
        everyElement('available'),
      );
      expect(releases.map((row) => row['retraction_status']), [
        'not_retracted',
        'retracted',
        'not_retracted',
        'not_retracted',
      ]);
      expect(releases.map((row) => row['archive_status']), [
        'metadata_unavailable',
        'missing',
        'verified_against_metadata',
        'metadata_mismatch',
      ]);
      expect(releases.last['changelog_status'], isNull);
      expect(releases.last['changelog'], isNull);
    },
  );

  test(
    'reports an exact singleton with classified changelog evidence',
    () async {
      final report = await run([
        ...interval(from: _build, to: _build),
        '--guidance',
        'build.json',
      ], 0);
      expect(report['status'], 'available');
      final row = (report['releases'] as List).single as Map;
      expect(row['version'], _build);
      expect(row['role'], 'target');
      expect(row['archive_status'], 'verified_against_metadata');
      expect(row['changelog_status'], 'available');
      expect((row['changelog'] as Map)['exact_section'], {
        'status': 'section_found',
        'section_line': 1,
        'explicit_findings': [
          {'line': 2, 'category': 'required_compatibility'},
        ],
        'unclassified_lines_observed': 0,
      });
    },
  );

  test('rejects missing, absent, and reversed exact endpoints', () async {
    await run(['--to', _target], 2);
    await run(['--from', _baseline], 2);
    await run(interval(from: '1.2.3-alpha.3'), 2);
    await run(interval(to: '1.2.3+9'), 2);
    await run(interval(from: _target, to: _baseline), 2);
  });

  test('rejects duplicate archives and archives for another package', () async {
    File(p.join(root.path, 'build.json'))
        .copySync(p.join(root.path, 'alias.json'));
    await run([
      ...interval(),
      '--guidance',
      'alias.json',
      '--guidance',
      'build.json',
    ], 2);
    await run([...interval(), '--guidance', 'other.json'], 2);
  });

  test('keeps duplicate and invalid registry rows visible', () async {
    final invalid = _release(_package, _build)
      ..['archive_url'] = 'https://example.invalid/hidden-origin';
    final bytes = _listing(_package, [
      _release(_package, _baseline),
      _release(_package, _retracted),
      _release(_package, _retracted),
      invalid,
      _release(_package, _target),
      _release(_package, '${'9' * 40}.0.0'),
    ]);
    _writeCache(root, 'listing.json', _package, _baseline, bytes);
    final report = await run(interval(), 4);
    expect(report['invalid_metadata_records'], 1);
    final releases = (report['releases'] as List).cast<Map>();
    expect(releases.map((row) => row['metadata_status']), [
      'available',
      'duplicate',
      'invalid',
      'available',
    ]);
    expect(jsonEncode(report), isNot(contains('hidden-origin')));
  });

  test('rejects an interval beyond the bounded version count', () async {
    final bytes = _listing(_package, [
      for (var patch = 0; patch <= 1024; patch++)
        _release(_package, '1.0.$patch'),
    ]);
    _writeCache(root, 'listing.json', _package, '1.0.0', bytes);
    await run(interval(from: '1.0.0', to: '1.0.1024'), 2);
  });

  group('offline Flutter upgrade plan', () {
    const flutter = ['flutter', '--to', '3.50.1'];
    const listingOption = ['--package-listing', 'listing.json'];
    const pubDev = 'https://pub.dev';
    const privateHost = 'packages.example.invalid/private-registry';

    File writeLockfile({
      String path = 'pubspec.lock',
      String version = _baseline,
      String url = pubDev,
      String? digest,
    }) {
      final digestField = digest == null ? '' : ', sha256: "$digest"';
      final file = File(p.joinAll([root.path, ...path.split('/')]));
      file.parent.createSync(recursive: true);
      return file..writeAsStringSync('''
packages:
  $_package:
    dependency: transitive
    description: {name: $_package, url: "$url"$digestField}
    source: hosted
    version: "$version"
''');
    }

    Future<Map> assessment({
      String from = _baseline,
      String to = _target,
      List<String> guidance = const [],
      String? candidate,
    }) async {
      final plan = await run(
        [
          ...listingOption,
          '--package-from',
          from,
          '--package-to',
          to,
          for (final file in guidance) ...['--package-guidance', file],
          if (candidate != null) ...['--candidate-lockfile', candidate],
        ],
        4,
        command: flutter,
      );
      expect(jsonEncode(plan), isNot(contains(privateHost)));
      return (plan['migration_assessments'] as List).cast<Map>().singleWhere(
        (row) => row['id'] == 'public_package_release_interval',
      );
    }

    test(
      'attaches the same partial interval and matches the locked baseline',
      () async {
        writeLockfile();
        final lockfile = File(p.join(root.path, 'pubspec.lock'))
            .readAsBytesSync();
        final range = await run([
          ...interval(),
          '--guidance',
          'build.json',
          '--guidance',
          'target.json',
        ], 4);
        final row = await assessment(guidance: ['build.json', 'target.json']);
        expect(row['classification'], 'dependency_evidence');
        expect(row['status'], 'partial');
        expect(row['lockfile'], {
          'path': 'pubspec.lock',
          'status': 'observed',
          'sha256': sha256.convert(lockfile).toString(),
        });
        expect(row['baseline'], {
          'status': 'matched',
          'locked_version': _baseline,
          'source': 'pub_dev',
          'match_basis': 'source_version',
        });
        expect(row['range'], range);
        expect(row['target_resolution'], 'pending');
        expect(row['compatibility_status'], 'pending');
        expect(row.containsKey('candidate'), isFalse);
      },
    );

    test(
      'requires an exact locked digest when the baseline listing has one',
      () async {
        for (final (digest, status) in [
          (archiveDigest, 'matched'),
          ('c' * 64, 'digest_mismatch'),
          (null, 'digest_unavailable'),
        ]) {
          writeLockfile(version: _build, digest: digest);
          final row = await assessment(
            from: _build,
            to: _build,
            guidance: ['build.json'],
          );
          expect(row['status'], status == 'matched' ? 'observed' : 'partial');
          expect(row['baseline'], {
            'status': status,
            'locked_version': _build,
            'source': 'pub_dev',
            if (status == 'matched') 'match_basis': 'source_version_digest',
          });
        }
      },
    );

    test('preserves alternate source and version conflicts', () async {
      writeLockfile(url: 'https://$privateHost');
      expect((await assessment())['baseline'], {
        'status': 'source_unmatched',
        'locked_version': _baseline,
        'source': 'alternate_hosted',
      });
      writeLockfile(version: _retracted);
      expect((await assessment())['baseline'], {
        'status': 'version_unmatched',
        'locked_version': _retracted,
        'source': 'pub_dev',
      });
    });

    test(
      'keeps the selected range when the locked package is unavailable',
      () async {
        final row = await assessment();
        expect(row['status'], 'partial');
        expect(row['lockfile'], {'path': 'pubspec.lock', 'status': 'absent'});
        expect(row['baseline'], {'status': 'lockfile_unavailable'});
        expect(row['range'], await run(interval(), 4));
        expect(row['target_resolution'], 'pending');

        File(p.join(root.path, 'pubspec.lock'))
            .writeAsStringSync('packages: {}\n');
        expect((await assessment())['baseline'], {'status': 'not_recorded'});
      },
    );

    test('requires a package listing and both explicit endpoints', () async {
      for (final options in [
        listingOption,
        ['--package-from', _baseline, '--package-to', _target],
        [...listingOption, '--package-from', _baseline],
        [...listingOption, '--package-to', _target],
        ['--package-guidance', 'build.json'],
      ]) {
        await run(options, 2, command: flutter);
      }
      expect(
        (await run([], 4, command: flutter))['migration_assessments'],
        isNull,
      );
    });

    group('explicit candidate lockfile', () {
      const candidatePath = 'review/candidate.lock';

      Map<String, Object?> observedLockfile(File file) => {
        'path': candidatePath,
        'status': 'observed',
        'sha256': sha256.convert(file.readAsBytesSync()).toString(),
      };

      group('with verified release evidence for both endpoints', () {
        setUp(() {
          final bytes = _listing(_package, [
            _release(_package, _build, digest: archiveDigest),
            _release(_package, _target, digest: targetDigest),
          ]);
          _writeCache(root, 'listing.json', _package, _build, bytes);
          writeLockfile(version: _build, digest: archiveDigest);
        });

        Future<Map> reviewedAssessment({String? candidate = candidatePath}) =>
            assessment(
              from: _build,
              guidance: ['build.json', 'target.json'],
              candidate: candidate,
            );

        test(
          'matches the exact target digest independently of the baseline',
          () async {
            final candidate = writeLockfile(
              path: candidatePath,
              version: _target,
              digest: targetDigest,
            );
            final defaultRow = await reviewedAssessment(candidate: null);
            expect(defaultRow['status'], 'observed');
            expect(defaultRow.containsKey('candidate'), isFalse);
            final row = await reviewedAssessment();
            expect(row.remove('candidate'), {
              'lockfile': observedLockfile(candidate),
              'status': 'matched',
              'locked_version': _target,
              'source': 'pub_dev',
              'match_basis': 'source_version_digest',
            });
            expect(row, defaultRow);
            expect(row['target_resolution'], 'pending');
            expect(row['compatibility_status'], 'pending');

            File(p.join(root.path, 'pubspec.lock')).deleteSync();
            final withoutBaseline = await reviewedAssessment();
            expect(withoutBaseline['status'], 'partial');
            expect(withoutBaseline['baseline'], {
              'status': 'lockfile_unavailable',
            });
            expect(
              withoutBaseline['candidate'],
              containsPair('status', 'matched'),
            );
          },
        );

        test('keeps source, version and digest conflicts partial', () async {
          for (final (version, url, digest, source, status) in [
            (
              _target,
              'https://$privateHost',
              targetDigest,
              'alternate_hosted',
              'source_unmatched',
            ),
            (_build, pubDev, targetDigest, 'pub_dev', 'version_unmatched'),
            (_target, pubDev, 'c' * 64, 'pub_dev', 'digest_mismatch'),
            (_target, pubDev, null, 'pub_dev', 'digest_unavailable'),
          ]) {
            final file = writeLockfile(
              path: candidatePath,
              version: version,
              url: url,
              digest: digest,
            );
            final row = await reviewedAssessment();
            expect(row['status'], 'partial');
            expect(row['baseline'], containsPair('status', 'matched'));
            expect(row['range'], containsPair('status', 'available'));
            expect(row['candidate'], {
              'lockfile': observedLockfile(file),
              'status': status,
              'locked_version': version,
              'source': source,
            });
          }
        });
      });

      test(
        'matches source and version when target metadata has no digest',
        () async {
          writeLockfile();
          final file = writeLockfile(
            path: candidatePath,
            version: _targetWithoutDigest,
          );
          final row = await assessment(
            to: _targetWithoutDigest,
            candidate: candidatePath,
          );
          expect(row['candidate'], {
            'lockfile': observedLockfile(file),
            'status': 'matched',
            'locked_version': _targetWithoutDigest,
            'source': 'pub_dev',
            'match_basis': 'source_version',
          });
        },
      );

      test('distinguishes absent, malformed and unavailable files', () async {
        writeLockfile();
        final folder = Directory(p.join(root.path, 'review'))..createSync();
        File(p.join(folder.path, 'malformed.lock'))
            .writeAsStringSync('packages: [\n');
        Directory(p.join(folder.path, 'directory.lock')).createSync();
        for (final (name, status) in [
          ('missing.lock', 'absent'),
          ('malformed.lock', 'invalid'),
          ('directory.lock', 'unavailable'),
        ]) {
          final path = 'review/$name';
          final row = await assessment(candidate: path);
          expect(row['candidate'], {
            'lockfile': {'path': path, 'status': status},
            'status': 'lockfile_unavailable',
          });
        }
      });

      test('rejects missing scope and unsafe candidate paths', () async {
        const from = ['--package-from', _baseline];
        const to = ['--package-to', _target];
        const candidate = ['--candidate-lockfile', candidatePath];
        for (final options in [
          candidate,
          [...from, ...to, ...candidate],
          [...listingOption, ...to, ...candidate],
          [...listingOption, ...from, ...candidate],
        ]) {
          await run(options, 2, command: flutter);
        }
        await run(
          [...listingOption, ...from, ...to, ...candidate],
          2,
          command: ['flutter'],
        );
        for (final path in [
          '../candidate.lock',
          p.join(root.path, 'candidate.lock'),
        ]) {
          await run(
            [...listingOption, ...from, ...to, '--candidate-lockfile', path],
            2,
            command: flutter,
          );
        }
      });

      test(
        'does not follow candidate lockfile links',
        () async {
          final file = writeLockfile(
            path: 'original.lock',
            version: _target,
            digest: 'a' * 64,
          );
          final link = Link(p.join(root.path, 'candidate.lock'))
            ..createSync(file.path);
          final row = await assessment(candidate: p.basename(link.path));
          expect(row['candidate'], {
            'lockfile': {'path': 'candidate.lock', 'status': 'unavailable'},
            'status': 'lockfile_unavailable',
          });
        },
        skip: Platform.isWindows
            ? 'Symlink creation can require elevation.'
            : false,
      );
    });
  });
}

String _metadataUrl(String package) => 'https://pub.dev/api/packages/$package';

String _archiveUrl(String package, String version) =>
    'https://pub.dev/api/archives/$package-${Uri.encodeComponent(version)}.tar.gz';

Map<String, Object?> _release(
  String package,
  String version, {
  String? digest,
  bool retracted = false,
}) => {
  'version': version,
  'pubspec': {'name': package, 'version': version},
  'archive_url': _archiveUrl(package, version),
  if (digest != null) 'archive_sha256': digest,
  if (retracted) 'retracted': true,
};

List<int> _listing(String package, List<Map<String, Object?>> versions) =>
    utf8.encode(jsonEncode({'name': package, 'versions': versions}));

Map<String, String> _source(String url, List<int> bytes) => {
  'url': url,
  'sha256': sha256.convert(bytes).toString(),
  'base64': base64.encode(bytes),
};

void _writeCache(
  Directory root,
  String path,
  String package,
  String version,
  List<int> listing, {
  List<int>? archive,
}) {
  File(p.join(root.path, path)).writeAsStringSync(
    jsonEncode({
      'schema_version': 1,
      'kind': 'sdk_release_guidance',
      'sdk': '${archive == null ? 'pub-package' : 'pub-archive'}:$package',
      'version': version,
      'retrieved_at': _retrievedAt,
      'pub_version_metadata': _source(_metadataUrl(package), listing),
      if (archive != null)
        'pub_package_archive': _source(_archiveUrl(package, version), archive),
    }),
  );
}

void _writeArchive(
  Directory root,
  String path,
  String package,
  String version,
  List<int> archive,
) {
  final listing = _listing(package, [
    _release(package, version, digest: sha256.convert(archive).toString()),
  ]);
  _writeCache(root, path, package, version, listing, archive: archive);
}

List<int> _archive(String changelog) {
  final bytes = utf8.encode(changelog);
  final header = List.filled(512, 0);
  void write(int start, String text) =>
      header.setAll(start, ascii.encode(text));

  write(0, 'CHANGELOG.md');
  write(100, '0000644\x00');
  write(108, '0000000\x00');
  write(116, '0000000\x00');
  write(124, '${bytes.length.toRadixString(8).padLeft(11, '0')}\x00');
  write(136, '00000000000\x00');
  write(148, '        ');
  write(156, '0');
  write(257, 'ustar\x0000');
  final checksum = header.fold(0, (total, byte) => total + byte);
  write(148, '${checksum.toRadixString(8).padLeft(6, '0')}\x00 ');
  final padding = (512 - bytes.length % 512) % 512;
  return gzip.encode([...header, ...bytes, ...List.filled(padding + 1024, 0)]);
}
