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
const _pubDev = 'https://pub.dev';

void main() {
  late Directory root;
  late List<int> listing;
  late List<int> targetArchive;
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
    targetArchive = _archive('## $_target\n- Deprecated: $classifiedText\n');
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

  File write(String path, String contents) {
    final file = File(p.joinAll([root.path, ...path.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(contents);
  }

  Future<Map<String, dynamic>> run(
    List<String> options,
    int expected, {
    List<String> command = const ['package-releases', 'listing.json'],
    bool offline = true,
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
        if (offline) '--offline',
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
      expect(report.containsKey('direction'), isFalse);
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
    const flutterTarget = '3.50.1';
    const flutter = ['flutter', '--to', flutterTarget];
    const flutterArchive = [
      '--release-archive',
      'flutter-releases.json',
      '--from',
      '3.50.0',
      '--arch',
      'x64',
      '--archive-platform',
      'linux',
    ];
    const listingOption = ['--package-listing', 'listing.json'];
    const privateHost = 'packages.example.invalid/private-registry';
    const invalidConstraint = 'withheld_package_constraint_fixture';
    const flutterConstraintPolicy =
        'https://github.com/dart-lang/pub/blob/eca8f8ada939be70f0be3189db31e421dd0be7fd/lib/src/pubspec.dart#L809-L832';

    Map<String, Object?> flutterConstraintCheck(
      String packageVersion,
      String status, {
      String? effective,
      bool upperBoundIgnored = false,
    }) => {
      'field': 'flutter',
      'package_version': packageVersion,
      'target_version': flutterTarget,
      'version_source': 'explicit_target',
      'status': status,
      if (effective != null) ...{
        'effective_constraint': effective,
        'policy_source': flutterConstraintPolicy,
      },
      if (upperBoundIgnored) 'declared_upper_bound_ignored': true,
    };

    void writeFlutterArchive(String? targetDartVersion) => write(
      'flutter-releases.json',
      jsonEncode({
        'base_url':
            'https://storage.googleapis.com/flutter_infra_release/releases',
        'current_release': {'stable': 'b' * 40},
        'releases': [
          for (final (version, hash, dart) in [
            ('3.50.0', 'a', '3.13.7'),
            (flutterTarget, 'b', targetDartVersion),
          ])
            {
              'hash': hash * 40,
              'channel': 'stable',
              'version': version,
              'release_date': _retrievedAt,
              'archive': 'stable/linux/flutter_linux_$version-stable.tar.xz',
              'sha256': hash * 64,
              'dart_sdk_arch': 'x64',
              if (dart != null) 'dart_sdk_version': dart,
            },
        ],
      }),
    );

    List<int> writeTargetConstraint(
      String? constraint, {
      String? digest,
      bool duplicateTarget = false,
      Map<String, Object?> environment = const {},
    }) {
      final target = _release(
        _package,
        _target,
        digest: digest,
        dartConstraint: constraint,
        environment: environment,
      );
      final bytes = _listing(_package, [
        _release(_package, _baseline, dartConstraint: '^9.0.0'),
        target,
        if (duplicateTarget) target,
      ]);
      _writeCache(root, 'listing.json', _package, _baseline, bytes);
      return bytes;
    }

    File writeLockfile({
      String path = 'pubspec.lock',
      String version = _baseline,
      String url = _pubDev,
      String? digest,
      List<String> otherPackages = const [],
      String sdkFields = '',
    }) => write(
      path,
      'packages:\n'
      '${_hostedPackage(_package, version, url: url, digest: digest)}'
      '${otherPackages.join()}'
      '$sdkFields',
    );

    Future<Map> assessment({
      String from = _baseline,
      String to = _target,
      List<String> guidance = const [],
      String? candidate,
      List<String> flutterOptions = const [],
    }) async {
      final plan = await run(
        [
          ...flutterOptions,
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
      expect(jsonEncode(plan), isNot(contains(invalidConstraint)));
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
        expect(row['range'], {
          ...range,
          'target_dart_constraint': {'status': 'not_declared'},
          'target_flutter_constraint': {'status': 'not_declared'},
        });
        expect(row['target_resolution'], 'pending');
        expect(row['compatibility_status'], 'pending');
        expect(row.containsKey('candidate'), isFalse);
        expect(row.containsKey('lockfile_changes'), isFalse);
      },
    );

    test('applies Pub Flutter bounds to the explicit Flutter target', () async {
      writeLockfile();
      for (final (declaration, effective, upperBoundIgnored, allows) in [
        ('>=3.50.1 <4.0.0', '>=3.50.1', true, true),
        ('>3.50.1 <4.0.0', '>3.50.1', true, false),
        ('3.50.0', '>=3.50.0', true, true),
        ('<3.50.0', 'any', true, true),
        ('>=3.50.2 <3.50.1', '<empty>', false, false),
      ]) {
        writeTargetConstraint('^3.4.0', environment: {'flutter': declaration});
        final row = await assessment();
        expect((row['range'] as Map)['target_flutter_constraint'], {
          'status': 'declared',
          'constraint': declaration,
        });
        expect(
          row['target_flutter_constraint_check'],
          flutterConstraintCheck(
            _target,
            allows
                ? 'allows_effective_constraint'
                : 'outside_effective_constraint',
            effective: effective,
            upperBoundIgnored: upperBoundIgnored,
          ),
        );
        expect(row['target_resolution'], 'pending');
        expect(row['compatibility_status'], 'pending');
      }

      final standalone = await run(interval(), 4);
      expect(standalone.containsKey('target_flutter_constraint'), isFalse);
      expect(jsonEncode(standalone), isNot(contains('>=3.50.2 <3.50.1')));
    });

    test(
      'distinguishes missing, null and invalid Flutter declarations',
      () async {
        for (final (environment, duplicateTarget, declarationStatus, effective)
            in [
              (const <String, Object?>{}, false, 'not_declared', null),
              (const {'flutter': null}, false, 'declared', 'any'),
              (
                const {'flutter': invalidConstraint},
                false,
                'invalid_constraint',
                null,
              ),
              (
                const {'flutter': '^3.50.0'},
                true,
                'metadata_unavailable',
                null,
              ),
            ]) {
          writeTargetConstraint(
            '^3.4.0',
            duplicateTarget: duplicateTarget,
            environment: environment,
          );
          final row = await assessment();
          expect((row['range'] as Map)['target_flutter_constraint'], {
            'status': declarationStatus,
            if (effective != null) 'constraint': effective,
          });
          expect(
            row['target_flutter_constraint_check'],
            flutterConstraintCheck(
              _target,
              effective == null
                  ? declarationStatus
                  : 'allows_effective_constraint',
              effective: effective,
            ),
          );
        }
      },
    );

    test(
      'compares the package target constraint with exact bundled Dart',
      () async {
        writeLockfile();
        for (final (constraint, bundledDart, status) in [
          ('^3.4.0', '3.14.0', 'allows_declared_constraint'),
          ('^4.0.0', '3.14.0', 'outside_declared_constraint'),
          ('^3.4.0', null, 'target_version_unavailable'),
        ]) {
          writeTargetConstraint(constraint);
          writeFlutterArchive(bundledDart);
          final row = await assessment(flutterOptions: flutterArchive);
          expect((row['range'] as Map)['target_dart_constraint'], {
            'status': 'declared',
            'constraint': constraint,
          });
          expect(row['target_dart_constraint_check'], {
            'field': 'sdk',
            'status': status,
            'package_version': _target,
            if (bundledDart != null) ...{
              'target_version': bundledDart,
              'version_source': 'local_release_archive',
            },
          });
          expect(row['target_resolution'], 'pending');
          expect(row['compatibility_status'], 'pending');
        }

        final standalone = await run(interval(), 4);
        expect(standalone.containsKey('target_dart_constraint'), isFalse);
        expect(jsonEncode(standalone), isNot(contains('^3.4.0')));
      },
    );

    test(
      'preserves missing, invalid and ambiguous Dart constraint evidence',
      () async {
        writeFlutterArchive('3.14.0');
        for (final (constraint, duplicateTarget, status) in [
          (null, false, 'not_declared'),
          (invalidConstraint, false, 'invalid_constraint'),
          ('^3.4.0', true, 'metadata_unavailable'),
        ]) {
          writeTargetConstraint(constraint, duplicateTarget: duplicateTarget);
          final row = await assessment(flutterOptions: flutterArchive);
          expect((row['range'] as Map)['target_dart_constraint'], {
            'status': status,
          });
          expect(row['target_dart_constraint_check'], {
            'field': 'sdk',
            'status': status,
            'package_version': _target,
            'target_version': '3.14.0',
            'version_source': 'local_release_archive',
          });
        }
      },
    );

    test(
      'preserves conflicting verified metadata for one exact package target',
      () async {
        final archiveMetadata = _writeArchive(
          root,
          'target.json',
          _package,
          _target,
          targetArchive,
          dartConstraint: '^4.0.0',
          environment: {'flutter': '>3.50.1'},
        );
        final listing = writeTargetConstraint(
          '^3.4.0',
          digest: targetDigest,
          environment: {'flutter': '3.50.0'},
        );
        final row = await assessment(guidance: ['target.json']);
        final conflict = {
          'status': 'conflicting_metadata',
          'listing_sha256': sha256.convert(listing).toString(),
          'archive_listing_sha256': sha256.convert(archiveMetadata).toString(),
        };
        expect((row['range'] as Map)['target_dart_constraint'], conflict);
        expect((row['range'] as Map)['target_flutter_constraint'], conflict);
        expect(
          row['target_flutter_constraint_check'],
          flutterConstraintCheck(_target, 'conflicting_metadata'),
        );
        expect(
          row['target_dart_constraint_check'],
          allOf(
            containsPair('field', 'sdk'),
            containsPair('status', 'conflicting_metadata'),
            containsPair('package_version', _target),
          ),
        );

        writeTargetConstraint('^3.4.0', digest: 'a' * 64);
        final mismatched = await assessment(guidance: ['target.json']);
        expect((mismatched['range'] as Map)['target_dart_constraint'], {
          'status': 'declared',
          'constraint': '^3.4.0',
        });
      },
    );

    group('recorded lockfile SDK constraints', () {
      const candidatePath = 'review/sdk-candidate.lock';

      Map<String, Object?> sdkCheck(
        String field,
        String status, {
        String? source,
        String? constraint,
        String? bundledDart = '3.14.0',
      }) => {
        'field': field,
        'status': status,
        if (source != null) 'source': source,
        if (constraint != null) 'constraint': constraint,
        if (field == 'flutter') ...{
          'target_version': flutterTarget,
          'version_source': 'explicit_target',
        } else if (bundledDart != null) ...{
          'target_version': bundledDart,
          'version_source': 'local_release_archive',
        },
      };

      test('compares both observed locks against the selected SDKs', () async {
        writeFlutterArchive('3.14.0');
        writeLockfile(
          sdkFields:
              'sdks:\n  dart: ">=3.13.0 <4.0.0"\n  flutter: ">=3.35.0"\n',
        );
        writeLockfile(
          path: candidatePath,
          version: _target,
          sdkFields:
              'sdks:\n  dart: ">=3.15.0"\n  flutter: ">=3.35.0 <3.50.1"\n',
        );
        final row = await assessment(
          candidate: candidatePath,
          flutterOptions: flutterArchive,
        );
        expect(row['lockfile_sdk_constraints'], {
          'baseline': {
            'lockfile': row['lockfile'],
            'checks': [
              sdkCheck(
                'dart',
                'allows_declared_constraint',
                source: 'sdks',
                constraint: '>=3.13.0 <4.0.0',
              ),
              sdkCheck(
                'flutter',
                'allows_declared_constraint',
                source: 'sdks',
                constraint: '>=3.35.0',
              ),
            ],
          },
          'candidate': {
            'lockfile': (row['candidate'] as Map)['lockfile'],
            'checks': [
              sdkCheck(
                'dart',
                'outside_declared_constraint',
                source: 'sdks',
                constraint: '>=3.15.0',
              ),
              sdkCheck(
                'flutter',
                'outside_declared_constraint',
                source: 'sdks',
                constraint: '>=3.35.0 <3.50.1',
              ),
            ],
          },
          'sdk_origin_status': 'unverified',
        });
        expect(row['target_resolution'], 'pending');
        expect(row['compatibility_status'], 'pending');

        final standalone = await run(interval(), 4);
        expect(standalone.containsKey('lockfile_sdk_constraints'), isFalse);
        expect(jsonEncode(standalone), isNot(contains('>=3.13.0 <4.0.0')));
      });

      test('handles missing, legacy and malformed SDK fields', () async {
        writeFlutterArchive('3.14.0');
        final missing = await assessment(
          candidate: candidatePath,
          flutterOptions: flutterArchive,
        );
        expect(missing['lockfile_sdk_constraints'], {
          'baseline': {
            'lockfile': missing['lockfile'],
            'checks': [
              sdkCheck('dart', 'lockfile_unavailable'),
              sdkCheck('flutter', 'lockfile_unavailable'),
            ],
          },
          'candidate': {
            'lockfile': (missing['candidate'] as Map)['lockfile'],
            'checks': [
              sdkCheck('dart', 'lockfile_unavailable'),
              sdkCheck('flutter', 'lockfile_unavailable'),
            ],
          },
          'sdk_origin_status': 'unverified',
        });

        final notRecorded = sdkCheck('flutter', 'not_recorded');
        final invalidDart = sdkCheck(
          'dart',
          'invalid_constraint',
          source: 'sdks',
        );
        final invalidFlutter = sdkCheck(
          'flutter',
          'invalid_constraint',
          source: 'sdks',
        );
        final legacyDart = sdkCheck(
          'dart',
          'allows_declared_constraint',
          source: 'legacy_sdk',
          constraint: '^3.13.0',
        );
        for (final (fields, dart, flutter) in [
          ('', sdkCheck('dart', 'not_recorded'), notRecorded),
          ('sdk: "^3.13.0"\n', legacyDart, notRecorded),
          (
            'sdk: "^3.13.0"\nsdks:\n  flutter: "$invalidConstraint"\n',
            legacyDart,
            invalidFlutter,
          ),
          ('sdk: "^3.13.0"\nsdks:\n  dart: null\n', invalidDart, notRecorded),
          (
            'sdk: "^3.13.0"\nsdks: "$invalidConstraint"\n',
            invalidDart,
            invalidFlutter,
          ),
        ]) {
          writeLockfile(sdkFields: fields);
          final row = await assessment(flutterOptions: flutterArchive);
          expect(row['lockfile_sdk_constraints'], {
            'baseline': {
              'lockfile': row['lockfile'],
              'checks': [dart, flutter],
            },
            'sdk_origin_status': 'unverified',
          });
        }
      });

      test('preserves a recorded Dart range without target evidence', () async {
        writeFlutterArchive(null);
        writeLockfile(sdkFields: 'sdks:\n  dart: "^3.13.0"\n');
        final row = await assessment(flutterOptions: flutterArchive);
        expect(row['lockfile_sdk_constraints'], {
          'baseline': {
            'lockfile': row['lockfile'],
            'checks': [
              sdkCheck(
                'dart',
                'target_version_unavailable',
                source: 'sdks',
                constraint: '^3.13.0',
                bundledDart: null,
              ),
              sdkCheck('flutter', 'not_recorded'),
            ],
          },
          'sdk_origin_status': 'unverified',
        });
      });
    });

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
        expect(row['range'], {
          ...await run(interval(), 4),
          'target_dart_constraint': {'status': 'not_declared'},
          'target_flutter_constraint': {'status': 'not_declared'},
        });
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

      Future<Map<String, dynamic>> compare(
        int expected, {
        String path = candidatePath,
      }) => run([path], expected, command: ['package-locks']);

      Map<String, Object?> observedLockfile(
        File file, {
        String path = candidatePath,
      }) => {
        'path': path,
        'status': 'observed',
        'sha256': sha256.convert(file.readAsBytesSync()).toString(),
      };

      Future<Map> standaloneAssessment({
        String path = candidatePath,
        List<String> flutterOptions = const [],
      }) async {
        final plan = await run(
          [...flutterOptions, '--candidate-lockfile', path],
          4,
          command: flutter,
        );
        final assessments = (plan['migration_assessments'] as List).cast<Map>();
        expect(
          assessments.map((row) => row['id']),
          isNot(
            anyOf(
              contains('public_package_release_interval'),
              contains('public_package_release_intervals'),
            ),
          ),
        );
        final row = assessments.singleWhere(
          (row) => row['id'] == 'candidate_package_lockfile_comparison',
        );
        expect(row['classification'], 'dependency_evidence');
        expect(row['target_resolution'], 'pending');
        expect(row['compatibility_status'], 'pending');
        return row;
      }

      test(
        'compares candidate locks before selecting package release intervals',
        () async {
          final baseline = writeLockfile(
            version: _build,
            digest: archiveDigest,
            sdkFields:
                'sdks:\n  dart: ">=3.13.0 <4.0.0"\n  flutter: ">=3.50.0"\n',
          );
          final candidate = writeLockfile(
            path: candidatePath,
            version: _target,
            digest: targetDigest,
            sdkFields: 'sdks:\n  dart: ">=3.15.0"\n  flutter: ">3.50.1"\n',
          );
          final baselineEvidence = observedLockfile(
            baseline,
            path: 'pubspec.lock',
          );
          final candidateEvidence = observedLockfile(candidate);

          final row = await standaloneAssessment();

          expect(row['status'], 'observed');
          final changes = row['lockfile_changes'] as Map;
          expect(changes, await compare(0));
          expect(changes['baseline'], baselineEvidence);
          expect(changes['candidate'], candidateEvidence);
          expect((changes['packages'] as List).single, {
            'name': _package,
            'baseline': {
              'status': 'recorded',
              'version': _build,
              'source': 'pub_dev',
              'archive_digest_status': 'recorded',
            },
            'candidate': {
              'status': 'recorded',
              'version': _target,
              'source': 'pub_dev',
              'archive_digest_status': 'recorded',
            },
            'changes': ['version_changed'],
            'evidence_status': 'interval_review_required',
          });

          writeFlutterArchive('3.14.0');
          final withArchive = await standaloneAssessment(
            flutterOptions: flutterArchive,
          );
          expect(withArchive['lockfile_changes'], changes);
          final constraints = withArchive['lockfile_sdk_constraints'] as Map;
          expect(constraints['sdk_origin_status'], 'unverified');
          for (final (
                key,
                evidence,
                dartConstraint,
                flutterConstraint,
                checkStatus,
              )
              in [
                (
                  'baseline',
                  baselineEvidence,
                  '>=3.13.0 <4.0.0',
                  '>=3.50.0',
                  'allows_declared_constraint',
                ),
                (
                  'candidate',
                  candidateEvidence,
                  '>=3.15.0',
                  '>3.50.1',
                  'outside_declared_constraint',
                ),
              ]) {
            expect(constraints[key], {
              'lockfile': evidence,
              'checks': [
                {
                  'field': 'dart',
                  'status': checkStatus,
                  'source': 'sdks',
                  'constraint': dartConstraint,
                  'target_version': '3.14.0',
                  'version_source': 'local_release_archive',
                },
                {
                  'field': 'flutter',
                  'status': checkStatus,
                  'source': 'sdks',
                  'constraint': flutterConstraint,
                  'target_version': flutterTarget,
                  'version_source': 'explicit_target',
                },
              ],
            });
          }
        },
      );

      test(
        'preserves candidate-only gaps for missing or unreadable locks',
        () async {
          final baseline = writeLockfile();
          write('review/malformed.lock', 'packages: [\n');
          Directory(p.join(root.path, 'review', 'directory.lock')).createSync();
          for (final (path, status) in [
            ('review/missing.lock', 'absent'),
            ('review/malformed.lock', 'invalid'),
            ('review/directory.lock', 'unavailable'),
          ]) {
            final row = await standaloneAssessment(path: path);
            final changes = row['lockfile_changes'] as Map;
            expect(row['status'], 'partial');
            expect(changes['reason'], 'lockfile_unavailable');
            expect(changes['packages'], isEmpty);
            expect(
              changes['baseline'],
              observedLockfile(baseline, path: 'pubspec.lock'),
            );
            expect(changes['candidate'], {'path': path, 'status': status});
            final sdk = row['lockfile_sdk_constraints'] as Map;
            final candidateSdk = sdk['candidate'] as Map;
            expect(candidateSdk['lockfile'], changes['candidate']);
            expect(
              (candidateSdk['checks'] as List).cast<Map>().map(
                (check) => check['status'],
              ),
              everyElement('lockfile_unavailable'),
            );
          }
        },
      );

      group('local package guidance directory', () {
        const directory = 'review/guidance';
        const listingPath = '$directory/pub-package-$_package.json';
        const baselineArchive =
            '$directory/pub-archive-$_package-$_target.json';
        const candidateArchive =
            '$directory/pub-archive-$_package-$_build.json';
        const directoryOptions = ['--package-guidance-directory', directory];

        void writeListing() {
          _writeCache(
            root,
            listingPath,
            _package,
            _target,
            _listing(_package, [
              _release(_package, _build, digest: archiveDigest),
              _release(_package, _target, digest: targetDigest),
            ]),
          );
        }

        void writeBothArchives() {
          _writeArchive(
            root,
            baselineArchive,
            _package,
            _target,
            targetArchive,
          );
          File(p.join(root.path, 'build.json'))
              .copySync(p.join(root.path, candidateArchive));
        }

        void writeTransition({String? candidateDigest}) {
          writeLockfile(
            version: _target,
            digest: targetDigest,
            otherPackages: [
              _hostedPackage(
                'alternate_fixture',
                '1.0.0',
                url: 'https://$privateHost',
              ),
              _hostedPackage('removed_fixture', '1.0.0'),
            ],
          );
          writeLockfile(
            path: candidatePath,
            version: _build,
            digest: candidateDigest ?? archiveDigest,
            otherPackages: [
              _hostedPackage(
                'alternate_fixture',
                '2.0.0',
                url: 'https://$privateHost',
              ),
              _hostedPackage('added_fixture', '1.0.0'),
            ],
          );
        }

        Future<Map> select() =>
            standaloneAssessment(flutterOptions: directoryOptions);

        const acquisition = ['fetch-package-guidance-range', candidatePath];

        Future<Map> acquire(
          int expected, {
          bool dryRun = false,
          bool offline = true,
        }) => run(
          [...directoryOptions, if (dryRun) '--dry-run'],
          expected,
          command: acquisition,
          offline: offline,
        );

        Map<String, String> acquisitionSource(String path, String status) {
          final (sdk, version) = switch (path) {
            listingPath => ('pub-package:$_package', _build),
            baselineArchive => ('pub-archive:$_package', _target),
            candidateArchive => ('pub-archive:$_package', _build),
            _ => throw ArgumentError.value(path, 'path'),
          };
          return {
            'sdk': sdk,
            'version': version,
            'path': path,
            'status': status,
          };
        }

        List<Map> acquisitionSources(Map result) => [
          for (final row in (result['sources'] as List).cast<Map>())
            Map.of(row)..remove('reason'),
        ];

        Map selection(Map row) {
          final selected = row['package_guidance_selection'] as Map;
          expect(selected['path'], directory);
          expect(jsonEncode(row), isNot(contains(privateHost)));
          return selected;
        }

        Map selectedPackage(Map row) =>
            (selection(row)['packages'] as List).single as Map;

        Map packageChange(Map row, String name) =>
            (row['lockfile_changes']['packages'] as List)
                .cast<Map>()
                .singleWhere((item) => item['name'] == name);

        setUp(() {
          Directory(p.join(root.path, directory)).createSync(recursive: true);
          writeTransition();
        });

        test('previews the listing and then known archive paths before offline refusal', () async {
          final first = await acquire(0, dryRun: true, offline: false);
          expect(first['dry_run'], isTrue);
          expect(first['guidance_directory'], directory);
          expect(first['files'], [listingPath]);
          expect(first['sources'], [acquisitionSource(listingPath, 'planned')]);
          expect(first['lockfile_changes'], await compare(4));
          expect(selection(first)['candidates'], 1);
          expect(selectedPackage(first)['status'], 'listing_unavailable');

          final offlineListing = await acquire(5);
          expect(offlineListing['dry_run'], isFalse);
          expect(offlineListing['files'], isEmpty);
          expect(acquisitionSources(offlineListing), [
            acquisitionSource(listingPath, 'offline'),
          ]);

          writeListing();
          final known = await acquire(0, dryRun: true);
          expect(known['dry_run'], isTrue);
          expect(
            known['files'],
            unorderedEquals([baselineArchive, candidateArchive]),
          );
          expect(
            known['sources'],
            unorderedEquals([
              acquisitionSource(listingPath, 'loaded'),
              acquisitionSource(baselineArchive, 'planned'),
              acquisitionSource(candidateArchive, 'planned'),
            ]),
          );

          final offlineArchives = await acquire(5);
          expect(offlineArchives['files'], isEmpty);
          expect(
            acquisitionSources(offlineArchives),
            unorderedEquals([
              acquisitionSource(listingPath, 'loaded'),
              acquisitionSource(baselineArchive, 'offline'),
              acquisitionSource(candidateArchive, 'offline'),
            ]),
          );
        });

        test(
          'preserves invalid captures and honors an active profile protection',
          () async {
            writeListing();
            write(baselineArchive, '{retained invalid cache');
            write(
              '.devkit/profiles/evidence/1.0.0.json',
              jsonEncode({
                'schema_version': 1,
                'id': 'evidence',
                'version': '1.0.0',
                'protected_paths': [candidateArchive],
              }),
            );
            write(
              'devkit.yaml',
              'schema_version: 1\nprofile: evidence\nprofile_version: 1.0.0\n',
            );

            for (final dryRun in [true, false]) {
              final report = await acquire(4, dryRun: dryRun, offline: false);
              expect(report['dry_run'], dryRun);
              expect(report['files'], isEmpty);
              expect(selection(report)['status'], 'partial');
              expect(
                report['sources'],
                unorderedEquals([
                  acquisitionSource(listingPath, 'loaded'),
                  acquisitionSource(baselineArchive, 'invalid_capture'),
                  acquisitionSource(
                    candidateArchive,
                    'destination_unavailable',
                  ),
                ]),
              );
            }
          },
        );

        test(
          'retries fully cached guidance online without requests or writes',
          () async {
            writeListing();
            writeBothArchives();

            final report = await acquire(0, offline: false);

            expect(report['dry_run'], isFalse);
            expect(report['files'], isEmpty);
            expect(selection(report)['status'], 'observed');
            expect(
              report['sources'],
              unorderedEquals([
                acquisitionSource(listingPath, 'loaded'),
                acquisitionSource(baselineArchive, 'loaded'),
                acquisitionSource(candidateArchive, 'loaded'),
              ]),
            );
            expect(report['lockfile_changes'], await compare(4));
          },
        );

        test(
          'requires a candidate path and a project-local destination directory',
          () async {
            await run([], 2, command: acquisition);
            await run(
              directoryOptions,
              2,
              command: ['fetch-package-guidance-range'],
            );
            await run(
              directoryOptions,
              2,
              command: ['fetch-package-guidance-range', '../candidate.lock'],
            );
            await run(
              ['--package-guidance-directory', '../guidance'],
              2,
              command: acquisition,
            );
          },
        );

        test(
          'associates only the selected hosted transition in descending order',
          () async {
            writeListing();
            writeBothArchives();
            write(
              '$directory/pub-package-alternate_fixture.json',
              'ignored private fixture',
            );
            write(
              '$directory/pub-package-removed_fixture.json',
              'ignored removed fixture',
            );
            write(
              '$directory/pub-package-added_fixture.json',
              'ignored added fixture',
            );

            final row = await select();

            final selected = selection(row);
            expect(selected['status'], 'observed');
            expect(selected['candidates'], 1);
            expect(selected['omitted_count'], 0);
            final package = selectedPackage(row);
            expect(package['name'], _package);
            expect(package['from'], _target);
            expect(package['to'], _build);
            expect(package['status'], 'observed');
            expect(package['listing'], {
              'path': listingPath,
              'status': 'loaded',
            });
            expect(
              package['archives'],
              unorderedEquals([
                {
                  'version': _target,
                  'path': baselineArchive,
                  'status': 'loaded',
                },
                {
                  'version': _build,
                  'path': candidateArchive,
                  'status': 'loaded',
                },
              ]),
            );
            final interval = (row['intervals'] as List).single as Map;
            expect(interval['status'], 'observed');
            expect(interval['association_status'], 'verified');
            expect(interval['baseline'], containsPair('status', 'matched'));
            expect(interval['candidate'], containsPair('status', 'matched'));
            expect(
              interval['range'],
              allOf(
                containsPair('direction', 'descending'),
                containsPair('from', _target),
                containsPair('to', _build),
                containsPair('status', 'available'),
              ),
            );
            expect(packageChange(row, _package)['interval_evidence'], {
              'status': 'available',
              'from': _target,
              'to': _build,
              'direction': 'descending',
            });
            expect(
              packageChange(row, 'alternate_fixture')['evidence_status'],
              'source_unverified',
            );
            expect(
              packageChange(row, 'removed_fixture')['evidence_status'],
              'package_removed',
            );
            expect(
              packageChange(row, 'added_fixture')['evidence_status'],
              'package_added',
            );
            expect(
              packageChange(row, _package)['evidence_status'],
              'interval_evidence_available',
            );
          },
        );

        test(
          'preserves missing, invalid and unrelated listing evidence',
          () async {
            Future<void> unavailable(String status) async {
              final row = await select();
              expect(selection(row)['status'], 'partial');
              final package = selectedPackage(row);
              expect(package['status'], 'listing_unavailable');
              expect(package['listing'], {
                'path': listingPath,
                'status': status,
              });
              expect(package, isNot(contains('archives')));
              expect(row['intervals'], isEmpty);
              expect(
                packageChange(row, _package)['evidence_status'],
                'interval_review_required',
              );
            }

            await unavailable('missing');
            write(listingPath, '{invalid');
            await unavailable('invalid_capture');
            _writeCache(
              root,
              listingPath,
              'other_fixture',
              _build,
              _listing('other_fixture', [
                _release('other_fixture', _build, digest: archiveDigest),
              ]),
            );
            await unavailable('identity_mismatch');
          },
        );

        test('retains partial intervals for unavailable or conflicting archive evidence', () async {
          writeListing();
          _writeArchive(
            root,
            baselineArchive,
            _package,
            _target,
            targetArchive,
          );
          Future<void> partial(
            String selectionStatus,
            String digestStatus,
          ) async {
            final row = await select();
            expect(selection(row)['status'], 'partial');
            final package = selectedPackage(row);
            expect(package['status'], 'partial');
            expect(
              package['archives'],
              unorderedEquals([
                {
                  'version': _target,
                  'path': baselineArchive,
                  'status': 'loaded',
                },
                {
                  'version': _build,
                  'path': candidateArchive,
                  'status': selectionStatus,
                },
              ]),
            );
            final interval = (row['intervals'] as List).single as Map;
            expect(interval['status'], 'partial');
            expect(interval['association_status'], 'verified');
            expect(interval['baseline'], containsPair('status', 'matched'));
            expect(interval['candidate'], containsPair('status', 'matched'));
            final releases = (interval['range']['releases'] as List)
                .cast<Map>();
            expect(
              releases.singleWhere(
                (release) => release['version'] == _build,
              )['archive_status'],
              digestStatus,
            );
            expect(
              packageChange(row, _package)['evidence_status'],
              'interval_evidence_partial',
            );
          }

          await partial('missing', 'missing');
          File(p.join(root.path, 'other.json'))
              .copySync(p.join(root.path, candidateArchive));
          await partial('identity_mismatch', 'missing');
          _writeArchive(
            root,
            candidateArchive,
            _package,
            _build,
            _archive('## $_build\n- Different archive bytes.\n'),
          );
          await partial('loaded', 'metadata_mismatch');
        });

        test(
          'leaves changes unassociated without both matching published digests',
          () async {
            writeListing();
            writeBothArchives();
            writeTransition(candidateDigest: 'f' * 64);

            final row = await select();

            final interval = (row['intervals'] as List).single as Map;
            expect(interval['association_status'], 'unverified');
            expect(interval['baseline'], containsPair('status', 'matched'));
            expect(
              interval['candidate'],
              containsPair('status', 'digest_mismatch'),
            );
            expect(
              packageChange(row, _package)['evidence_status'],
              'interval_review_required',
            );
            expect(
              packageChange(row, _package),
              isNot(contains('interval_evidence')),
            );

            writeTransition();
            _writeCache(
              root,
              listingPath,
              _package,
              _target,
              _listing(_package, [
                _release(_package, _build),
                _release(_package, _target, digest: targetDigest),
              ]),
            );
            final missingDigest = await select();
            final unverified =
                (missingDigest['intervals'] as List).single as Map;
            expect(
              unverified['candidate'],
              allOf(
                containsPair('status', 'matched'),
                containsPair('match_basis', 'source_version'),
              ),
            );
            expect(unverified['association_status'], 'unverified');
            expect(
              packageChange(missingDigest, _package)['evidence_status'],
              'interval_review_required',
            );
          },
        );

        test(
          'bounds automatic selection and keeps omitted changes unreviewed',
          () async {
            const count = 16;
            String name(int index) =>
                'transition_${index.toString().padLeft(2, '0')}';
            writeLockfile(
              version: _target,
              digest: targetDigest,
              otherPackages: [
                for (var index = 0; index < count; index++)
                  _hostedPackage(name(index), '1.0.0'),
              ],
            );
            writeLockfile(
              path: candidatePath,
              version: _build,
              digest: archiveDigest,
              otherPackages: [
                for (var index = 0; index < count; index++)
                  _hostedPackage(name(index), '2.0.0'),
              ],
            );

            final row = await select();

            final selected = selection(row);
            expect(selected['status'], 'partial');
            expect(selected['candidates'], count + 1);
            expect(selected['omitted_count'], 1);
            expect(
              (selected['packages'] as List).cast<Map>().map(
                (package) => package['name'],
              ),
              [
                _package,
                for (var index = 0; index < count - 1; index++) name(index),
              ],
            );
            expect(
              packageChange(row, name(count - 1))['evidence_status'],
              'interval_review_required',
            );
          },
        );

        test('requires a target and candidate and refuses manual intervals or unsafe paths', () async {
          await run(directoryOptions, 2, command: flutter);
          const candidate = ['--candidate-lockfile', candidatePath];
          await run(
            [...directoryOptions, ...candidate],
            2,
            command: ['flutter'],
          );
          const manifest = 'review/manual-intervals.yaml';
          write(
            manifest,
            'schema_version: 1\nintervals:\n'
            '  - {listing: listing.json, from: "$_build", to: "$_target"}\n',
          );
          for (final options in [
            [
              ...listingOption,
              '--package-from',
              _target,
              '--package-to',
              _build,
            ],
            ['--package-intervals', manifest],
          ]) {
            await run(
              [...directoryOptions, ...candidate, ...options],
              2,
              command: flutter,
            );
          }
          const fileDirectory = 'review/not-a-directory';
          write(fileDirectory, 'fixture file');
          for (final path in [
            '../guidance',
            p.join(root.path, directory),
            fileDirectory,
          ]) {
            await run(
              ['--package-guidance-directory', path, ...candidate],
              2,
              command: flutter,
            );
          }
        });
      });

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
          'associates the reviewed interval with only its matching change',
          () async {
            const other = 'other_fixture';
            const alternate = 'alternate_fixture';
            writeLockfile(
              version: _build,
              digest: archiveDigest,
              otherPackages: [
                _hostedPackage(other, '1.0.0'),
                _hostedPackage(alternate, '1.0.0'),
              ],
            );
            final candidate = writeLockfile(
              path: candidatePath,
              version: _target,
              digest: targetDigest,
              otherPackages: [
                _hostedPackage(other, '2.0.0'),
                _hostedPackage(alternate, '2.0.0', url: 'https://$privateHost'),
              ],
            );
            final defaultRow = await reviewedAssessment(candidate: null);
            expect(defaultRow['status'], 'observed');
            expect(defaultRow.containsKey('candidate'), isFalse);
            expect(defaultRow.containsKey('lockfile_changes'), isFalse);
            final row = await reviewedAssessment();
            expect(row.remove('candidate'), {
              'lockfile': observedLockfile(candidate),
              'status': 'matched',
              'locked_version': _target,
              'source': 'pub_dev',
              'match_basis': 'source_version_digest',
            });
            final comparison = await compare(4);
            final packages = (comparison['packages'] as List).cast<Map>();
            expect(
              packages.map(
                (package) => [package['name'], package['evidence_status']],
              ),
              [
                [alternate, 'source_unverified'],
                [other, 'interval_review_required'],
                [_package, 'interval_review_required'],
              ],
            );
            expect(row.remove('lockfile_changes'), {
              ...comparison,
              'packages': [
                for (final package in packages)
                  if (package['name'] == _package)
                    {
                      ...package,
                      'evidence_status': 'interval_evidence_available',
                      'interval_evidence': {
                        'status': 'available',
                        'from': _build,
                        'to': _target,
                      },
                    }
                  else
                    package,
              ],
            });
            final sdkConstraints = Map.of(
              row['lockfile_sdk_constraints'] as Map,
            );
            expect(
              sdkConstraints.remove('candidate'),
              containsPair('lockfile', observedLockfile(candidate)),
            );
            expect({
              ...row,
              'lockfile_sdk_constraints': sdkConstraints,
            }, defaultRow);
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
            expect(withoutBaseline['lockfile_changes'], await compare(4));
          },
        );

        test(
          'retains partial interval evidence for matching endpoints',
          () async {
            writeLockfile(
              path: candidatePath,
              version: _target,
              digest: targetDigest,
            );
            final row = await assessment(
              from: _build,
              guidance: ['build.json'],
              candidate: candidatePath,
            );
            expect(row['status'], 'partial');
            expect(row['range'], containsPair('status', 'partial'));
            final comparison = row['lockfile_changes'] as Map;
            final package = (comparison['packages'] as List).single as Map;
            expect(package['name'], _package);
            expect(package['evidence_status'], 'interval_evidence_partial');
            expect(package['interval_evidence'], {
              'status': 'partial',
              'from': _build,
              'to': _target,
            });
            expect(row['target_resolution'], 'pending');
            expect(row['compatibility_status'], 'pending');

            writeLockfile(version: _build, digest: 'c' * 64);
            final mismatchedBaseline = await reviewedAssessment();
            expect(
              mismatchedBaseline['baseline'],
              containsPair('status', 'digest_mismatch'),
            );
            expect(mismatchedBaseline['lockfile_changes'], await compare(0));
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
            (_build, _pubDev, targetDigest, 'pub_dev', 'version_unmatched'),
            (_target, _pubDev, 'c' * 64, 'pub_dev', 'digest_mismatch'),
            (_target, _pubDev, null, 'pub_dev', 'digest_unavailable'),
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
            expect(
              row['lockfile_changes'],
              await compare(source == 'pub_dev' ? 0 : 4),
            );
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
          expect(row['lockfile_changes'], await compare(4, path: path));
        }
      });

      test(
        'requires a target, complete supplied interval flags and safe paths',
        () async {
          const from = ['--package-from', _baseline];
          const to = ['--package-to', _target];
          const candidate = ['--candidate-lockfile', candidatePath];
          for (final options in [
            [...from, ...to, ...candidate],
            [...listingOption, ...to, ...candidate],
            [...listingOption, ...from, ...candidate],
          ]) {
            await run(options, 2, command: flutter);
          }
          await run(candidate, 4, command: flutter);
          await run(candidate, 2, command: ['flutter']);
          await run(
            [...listingOption, ...from, ...to, ...candidate],
            2,
            command: ['flutter'],
          );
          for (final path in [
            '../candidate.lock',
            p.join(root.path, 'candidate.lock'),
          ]) {
            await run(['--candidate-lockfile', path], 2, command: flutter);
            await run(
              [...listingOption, ...from, ...to, '--candidate-lockfile', path],
              2,
              command: flutter,
            );
          }
        },
      );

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
          final standalone = await standaloneAssessment(
            path: p.basename(link.path),
          );
          expect(
            standalone['lockfile_changes'],
            await compare(4, path: 'candidate.lock'),
          );
        },
        skip: Platform.isWindows
            ? 'Symlink creation can require elevation.'
            : false,
      );
    });

    group('explicit package interval manifest', () {
      const manifestPath = 'review/intervals.yaml';
      const manifestOption = ['--package-intervals', manifestPath];
      const candidatePath = 'review/candidate.lock';

      Map<String, Object> selection({
        String listing = 'listing.json',
        String from = _build,
        String to = _target,
        List<String>? guidance,
      }) => {
        'listing': listing,
        'from': from,
        'to': to,
        if (guidance != null) 'guidance': guidance,
      };

      File writeManifest(
        Iterable<Map<String, Object>> rows, {
        int schemaVersion = 1,
      }) => write(
        manifestPath,
        'schema_version: $schemaVersion\nintervals:\n'
        '${rows.map((row) => '  - ${jsonEncode(row)}\n').join()}',
      );

      Future<Map> manifestAssessment({
        bool withCandidate = false,
        List<String> flutterOptions = const [],
      }) async {
        final plan = await run(
          [
            ...flutterOptions,
            ...manifestOption,
            if (withCandidate) ...['--candidate-lockfile', candidatePath],
          ],
          4,
          command: flutter,
        );
        final assessments = (plan['migration_assessments'] as List).cast<Map>();
        expect(
          assessments.map((row) => row['id']),
          isNot(contains('public_package_release_interval')),
        );
        return assessments.singleWhere(
          (row) => row['id'] == 'public_package_release_intervals',
        );
      }

      Map<Object?, Map> packageChanges(Map assessment) {
        final changes = assessment['lockfile_changes'] as Map;
        return {
          for (final row in (changes['packages'] as List).cast<Map>())
            row['name']: row,
        };
      }

      test('matches each reviewed interval in manifest order', () async {
        const other = 'another_fixture';
        const unrelated = 'unrelated_fixture';
        const otherListing = 'another.json';
        const otherFrom = '1.0.0';
        const otherTo = '2.0.0';
        final otherFromDigest = 'c' * 64;
        final otherToDigest = 'd' * 64;
        writeFlutterArchive('3.14.0');
        _writeArchive(
          root,
          'target.json',
          _package,
          _target,
          targetArchive,
          dartConstraint: '^3.4.0',
          environment: {'flutter': '3.50.0'},
        );
        _writeCache(
          root,
          'listing.json',
          _package,
          _build,
          _listing(_package, [
            _release(_package, _build, digest: archiveDigest),
            _release(
              _package,
              _target,
              digest: targetDigest,
              dartConstraint: '^3.4.0',
              environment: {'flutter': '3.50.0'},
            ),
          ]),
        );
        _writeCache(
          root,
          otherListing,
          other,
          otherFrom,
          _listing(other, [
            _release(other, otherFrom, digest: otherFromDigest),
            _release(
              other,
              otherTo,
              digest: otherToDigest,
              dartConstraint: '^4.0.0',
              environment: {'flutter': '>3.50.1'},
            ),
          ]),
        );
        final manifest = writeManifest([
          selection(guidance: ['build.json', 'target.json']),
          selection(listing: otherListing, from: otherFrom, to: otherTo),
        ]);
        final baseline = writeLockfile(
          version: _build,
          digest: archiveDigest,
          otherPackages: [
            _hostedPackage(other, otherFrom, digest: otherFromDigest),
            _hostedPackage(unrelated, otherFrom),
          ],
        );
        File writeCandidate(String otherDigest) => writeLockfile(
          path: candidatePath,
          version: _target,
          digest: targetDigest,
          otherPackages: [
            _hostedPackage(other, otherTo, digest: otherDigest),
            _hostedPackage(unrelated, otherTo),
          ],
        );
        final candidate = writeCandidate(otherToDigest);
        final withoutCandidate = await manifestAssessment();
        expect(withoutCandidate.containsKey('candidate_lockfile'), isFalse);
        expect(withoutCandidate.containsKey('lockfile_changes'), isFalse);
        for (final row in (withoutCandidate['intervals'] as List).cast<Map>()) {
          expect(row.containsKey('candidate'), isFalse);
        }

        final assessment = await manifestAssessment(
          withCandidate: true,
          flutterOptions: flutterArchive,
        );
        expect(assessment['classification'], 'dependency_evidence');
        expect(assessment['status'], 'partial');
        expect(assessment['manifest'], {
          'path': manifestPath,
          'sha256': sha256.convert(manifest.readAsBytesSync()).toString(),
        });
        for (final (key, path, file) in [
          ('lockfile', 'pubspec.lock', baseline),
          ('candidate_lockfile', candidatePath, candidate),
        ]) {
          expect(assessment[key], {
            'path': path,
            'status': 'observed',
            'sha256': sha256.convert(file.readAsBytesSync()).toString(),
          });
        }
        expect(assessment['target_resolution'], 'pending');
        expect(assessment['compatibility_status'], 'pending');

        final intervals = (assessment['intervals'] as List).cast<Map>();
        final evidence = [
          (
            _package,
            _build,
            _target,
            'available',
            'observed',
            'allows_declared_constraint',
          ),
          (
            other,
            otherFrom,
            otherTo,
            'partial',
            'partial',
            'outside_declared_constraint',
          ),
        ];
        expect(intervals, hasLength(evidence.length));
        expect(intervals.map((row) => row['target_flutter_constraint_check']), [
          flutterConstraintCheck(
            _target,
            'allows_effective_constraint',
            effective: '>=3.50.0',
            upperBoundIgnored: true,
          ),
          flutterConstraintCheck(
            otherTo,
            'outside_effective_constraint',
            effective: '>3.50.1',
          ),
        ]);
        final changes = packageChanges(assessment);
        expect(changes.keys, [other, _package, unrelated]);
        expect(
          changes[unrelated],
          containsPair('evidence_status', 'interval_review_required'),
        );
        expect(changes[unrelated]!.containsKey('interval_evidence'), isFalse);
        for (final (
              index,
              (package, from, to, status, rowStatus, constraintStatus),
            )
            in evidence.indexed) {
          final row = intervals[index];
          expect(row['status'], rowStatus);
          expect(row['target_dart_constraint_check'], {
            'field': 'sdk',
            'status': constraintStatus,
            'package_version': to,
            'target_version': '3.14.0',
            'version_source': 'local_release_archive',
          });
          expect(
            row['range'],
            allOf(
              containsPair('package', package),
              containsPair('status', status),
            ),
          );
          for (final (endpoint, version) in [
            ('baseline', from),
            ('candidate', to),
          ]) {
            expect(row[endpoint], {
              'status': 'matched',
              'locked_version': version,
              'source': 'pub_dev',
              'match_basis': 'source_version_digest',
            });
          }
          expect(
            changes[package]!['evidence_status'],
            'interval_evidence_$status',
          );
          expect(changes[package]!['interval_evidence'], {
            'status': status,
            'from': from,
            'to': to,
          });
        }

        writeCandidate('e' * 64);
        final mismatched = await manifestAssessment(
          withCandidate: true,
          flutterOptions: flutterArchive,
        );
        final mismatchedIntervals = (mismatched['intervals'] as List)
            .cast<Map>();
        expect(mismatchedIntervals[0], intervals[0]);
        expect(
          mismatchedIntervals[1]['candidate'],
          containsPair('status', 'digest_mismatch'),
        );
        final rows = packageChanges(mismatched);
        expect(rows[_package], changes[_package]);
        expect(
          rows[other],
          containsPair('evidence_status', 'interval_review_required'),
        );
        expect(rows[other]!.containsKey('interval_evidence'), isFalse);
      });

      test('reviews a descending lock transition in both plan forms', () async {
        const previousVersion = '1.2.4';
        const previousArchive = 'previous.json';
        const guidance = [previousArchive, 'target.json', 'build.json'];
        final archive = _archive(
          '## $previousVersion\n- Breaking: $classifiedText\n',
        );
        final previousDigest = sha256.convert(archive).toString();
        _writeArchive(
          root,
          previousArchive,
          _package,
          previousVersion,
          archive,
        );
        final bytes = _listing(_package, [
          _release(_package, _build, digest: archiveDigest),
          _release(_package, previousVersion, digest: previousDigest),
          _release(_package, _target, digest: targetDigest),
        ]);
        _writeCache(root, 'listing.json', _package, previousVersion, bytes);
        writeLockfile(
          version: previousVersion,
          digest: previousDigest,
          sdkFields: 'sdks:\n  flutter: ">=3.50.0"\n',
        );
        writeLockfile(
          path: candidatePath,
          version: _build,
          digest: archiveDigest,
          sdkFields: 'sdks:\n  flutter: "<3.50.1"\n',
        );

        final row = await assessment(
          from: previousVersion,
          to: _build,
          guidance: guidance,
          candidate: candidatePath,
        );
        expect(row['status'], 'observed');
        final candidate = Map.of(row['candidate'] as Map)..remove('lockfile');
        for (final (endpoint, version) in [
          (row['baseline'], previousVersion),
          (candidate, _build),
        ]) {
          expect(endpoint, {
            'status': 'matched',
            'locked_version': version,
            'source': 'pub_dev',
            'match_basis': 'source_version_digest',
          });
        }
        final range = row['range'] as Map;
        expect(range['direction'], 'descending');
        expect(range['from'], previousVersion);
        expect(range['to'], _build);
        expect(range['status'], 'available');
        final releases = (range['releases'] as List).cast<Map>();
        expect(
          releases.map((release) => [release['version'], release['role']]),
          [
            [previousVersion, 'baseline'],
            [_target, 'intervening'],
            [_build, 'target'],
          ],
        );
        final change = packageChanges(row)[_package]!;
        expect(change['evidence_status'], 'interval_evidence_available');
        expect(change['interval_evidence'], {
          'status': 'available',
          'from': previousVersion,
          'to': _build,
          'direction': 'descending',
        });
        expect(row['target_resolution'], 'pending');
        expect(row['compatibility_status'], 'pending');

        writeManifest([
          selection(from: previousVersion, to: _build, guidance: guidance),
        ]);
        final manifest = await manifestAssessment(withCandidate: true);
        expect(manifest['intervals'], [
          {
            'status': 'observed',
            'baseline': row['baseline'],
            'candidate': candidate,
            'range': range,
            'target_dart_constraint_check': row['target_dart_constraint_check'],
            'target_flutter_constraint_check':
                row['target_flutter_constraint_check'],
          },
        ]);
        expect(manifest['lockfile_changes'], row['lockfile_changes']);
        expect(
          manifest['lockfile_sdk_constraints'],
          row['lockfile_sdk_constraints'],
        );
        final sdkConstraints = manifest['lockfile_sdk_constraints'] as Map;
        for (final (lock, status) in [
          ('baseline', 'allows_declared_constraint'),
          ('candidate', 'outside_declared_constraint'),
        ]) {
          final checks = (sdkConstraints[lock] as Map)['checks'] as List;
          expect(
            checks.cast<Map>().singleWhere(
              (check) => check['field'] == 'flutter',
            ),
            containsPair('status', status),
          );
        }
        await run([
          ...interval(from: previousVersion, to: _build),
          for (final file in guidance) ...['--guidance', file],
        ], 2);
      });

      test(
        'rejects duplicate packages resolved from distinct listings',
        () async {
          const alias = 'alias-listing.json';
          File(p.join(root.path, 'listing.json'))
              .copySync(p.join(root.path, alias));
          writeManifest([
            selection(),
            selection(listing: alias, from: _baseline),
          ]);
          await run(manifestOption, 2, command: flutter);
        },
      );

      test(
        'requires a Flutter target and rejects single-interval flags',
        () async {
          writeManifest([selection()]);
          await run(manifestOption, 2, command: ['flutter']);
          for (final options in [
            listingOption,
            ['--package-from', _build],
            ['--package-to', _target],
            ['--package-guidance', 'build.json'],
            [
              ...listingOption,
              '--package-from',
              _build,
              '--package-to',
              _target,
            ],
          ]) {
            await run([...manifestOption, ...options], 2, command: flutter);
          }
        },
      );

      test('rejects unsupported schemas and unsafe paths', () async {
        writeManifest([selection()], schemaVersion: 2);
        await run(manifestOption, 2, command: flutter);
        for (final row in [
          selection(listing: '../listing.json'),
          selection(guidance: ['../build.json']),
        ]) {
          writeManifest([row]);
          await run(manifestOption, 2, command: flutter);
        }
        writeManifest([selection()]);
        await run(
          ['--package-intervals', '../intervals.yaml'],
          2,
          command: flutter,
        );
      });

      test('caps the selection at 16 intervals', () async {
        final rows = [
          for (var index = 0; index <= 16; index++)
            selection(listing: 'listing-$index.json'),
        ];
        for (var index = 0; index < rows.length; index++) {
          final package = 'bounded_fixture_$index';
          _writeCache(
            root,
            'listing-$index.json',
            package,
            _build,
            _listing(package, [
              _release(package, _build),
              _release(package, _target),
            ]),
          );
        }
        writeManifest(rows.take(16));
        expect((await manifestAssessment())['intervals'], hasLength(16));
        writeManifest(rows);
        await run(manifestOption, 2, command: flutter);
      });
    });
  });

  group('offline package lockfile comparison', () {
    const baselinePath = 'pubspec.lock';
    const candidatePath = 'review/candidate.lock';
    const command = ['package-locks'];

    File inventory(String path, Iterable<String> packages) => write(
      path,
      packages.isEmpty ? 'packages: {}\n' : 'packages:\n${packages.join()}',
    );

    Future<Map<String, dynamic>> compare(
      int expected, {
      String candidate = candidatePath,
    }) => run([candidate], expected, command: command);

    test(
      'reports sorted public package changes with lockfile provenance',
      () async {
        final digest = 'a' * 64;
        final baseline = inventory(baselinePath, [
          _hostedPackage('versioned', _build, digest: digest),
          _hostedPackage('unchanged', '1.0.0', digest: digest),
          _hostedPackage('removed', '1.0.0'),
        ]);
        final candidate = inventory(candidatePath, [
          _hostedPackage('unchanged', '1.0.0', digest: digest),
          _hostedPackage('versioned', _target, digest: digest),
          _hostedPackage('added', '1.0.0'),
        ]);
        final report = await compare(0);
        expect(report['status'], 'observed');
        for (final (role, path, file) in [
          ('baseline', baselinePath, baseline),
          ('candidate', candidatePath, candidate),
        ]) {
          expect(report[role], {
            'path': path,
            'status': 'observed',
            'sha256': sha256.convert(file.readAsBytesSync()).toString(),
          });
        }
        expect(report['counts'], {
          'compared': 4,
          'changed': 3,
          'unchanged': 1,
          'unverified': 0,
        });
        final rows = (report['packages'] as List).cast<Map>();
        expect(
          rows.map(
            (row) => [row['name'], row['changes'], row['evidence_status']],
          ),
          [
            [
              'added',
              ['added'],
              'package_added',
            ],
            [
              'removed',
              ['removed'],
              'package_removed',
            ],
            [
              'versioned',
              ['version_changed'],
              'interval_review_required',
            ],
          ],
        );
        expect(rows[0]['baseline'], {'status': 'not_recorded'});
        expect(rows[1]['candidate'], {'status': 'not_recorded'});
        for (final (role, version) in [
          ('baseline', _build),
          ('candidate', _target),
        ]) {
          expect(rows[2][role], {
            'status': 'recorded',
            'version': version,
            'source': 'pub_dev',
            'archive_digest_status': 'recorded',
          });
        }
        expect(await compare(0), report);
      },
    );

    test(
      'keeps source, entry and digest gaps explicit and redacts raw values',
      () async {
        const privateBaseline = 'baseline.example.invalid/private-source';
        const privateCandidate = 'candidate.example.invalid/private-source';
        const invalidVersion = 'withheld_invalid_version';
        const invalidDigest = 'withheld_invalid_digest';
        const invalidName = 'withheld/invalid-name';
        final digest = 'a' * 64;
        inventory(baselinePath, [
          _hostedPackage('unknown_digest', '1.0.0'),
          _hostedPackage(
            'private_origin',
            '1.0.0',
            url: 'https://$privateBaseline',
          ),
          _hostedPackage('invalid_version', invalidVersion),
          _hostedPackage('changed_source', '1.0.0', digest: digest),
          _hostedPackage('changed_digest', '1.0.0', digest: digest),
          '  "$invalidName": {}\n',
        ]);
        inventory(candidatePath, [
          _hostedPackage('unknown_digest', '1.0.0', digest: invalidDigest),
          _hostedPackage(
            'private_origin',
            '1.0.0',
            url: 'https://$privateCandidate',
          ),
          _hostedPackage('invalid_version', '1.0.0', digest: digest),
          _hostedPackage(
            'changed_source',
            '1.0.0',
            url: 'https://$privateCandidate',
          ),
          _hostedPackage('changed_digest', '1.0.0', digest: 'b' * 64),
        ]);
        final report = await compare(4);
        expect(report['status'], 'partial');
        final rows = {
          for (final row in (report['packages'] as List).cast<Map>())
            row['name']: row,
        };
        expect(rows.keys, [
          'changed_digest',
          'changed_source',
          'invalid_version',
          'private_origin',
          'unknown_digest',
        ]);
        expect(
          rows['changed_digest'],
          containsPair('changes', ['archive_digest_changed']),
        );
        expect(
          rows['changed_digest'],
          containsPair('evidence_status', 'archive_digest_changed'),
        );
        expect(
          rows['changed_source'],
          containsPair('changes', ['source_changed']),
        );
        expect(
          rows['changed_source'],
          containsPair('evidence_status', 'source_unverified'),
        );
        expect(
          rows['invalid_version'],
          containsPair('baseline', {'status': 'invalid_entry'}),
        );
        expect(
          rows['invalid_version'],
          containsPair('evidence_status', 'entry_unverified'),
        );
        expect(rows['private_origin'], containsPair('changes', isEmpty));
        expect(
          rows['private_origin'],
          containsPair('candidate', {
            'status': 'recorded',
            'version': '1.0.0',
            'source': 'alternate_hosted',
          }),
        );
        expect(
          rows['private_origin'],
          containsPair('evidence_status', 'source_unverified'),
        );
        final unknownDigest = rows['unknown_digest']!;
        expect(unknownDigest['evidence_status'], 'digest_unverified');
        expect(
          unknownDigest['baseline'],
          containsPair('archive_digest_status', 'unavailable'),
        );
        expect(
          unknownDigest['candidate'],
          containsPair('archive_digest_status', 'invalid'),
        );
        expect(report['counts'], containsPair('compared', 5));
        expect(report['counts'], containsPair('changed', 2));
        for (final value in [
          privateBaseline,
          privateCandidate,
          invalidVersion,
          invalidDigest,
          invalidName,
          digest,
          'b' * 64,
        ]) {
          expect(jsonEncode(report), isNot(contains(value)));
        }
      },
    );

    test('withholds changes if either lockfile is unavailable', () async {
      inventory(candidatePath, [_hostedPackage('candidate_only', '1.0.0')]);
      final missingBaseline = await compare(4);
      expect(missingBaseline['status'], 'partial');
      expect(missingBaseline['reason'], 'lockfile_unavailable');
      expect(missingBaseline['packages'], isEmpty);
      expect(missingBaseline['baseline'], {
        'path': baselinePath,
        'status': 'absent',
      });
      expect(missingBaseline['candidate'], containsPair('status', 'observed'));

      inventory(baselinePath, [_hostedPackage('baseline_only', '1.0.0')]);
      write('review/malformed.lock', 'packages: [\n');
      Directory(p.join(root.path, 'review', 'directory.lock')).createSync();
      for (final (candidate, status) in [
        ('review/missing.lock', 'absent'),
        ('review/malformed.lock', 'invalid'),
        ('review/directory.lock', 'unavailable'),
      ]) {
        final report = await compare(4, candidate: candidate);
        expect(report['status'], 'partial');
        expect(report['reason'], 'lockfile_unavailable');
        expect(report['packages'], isEmpty);
        expect(report['candidate'], {'path': candidate, 'status': status});
        expect(report['baseline'], containsPair('status', 'observed'));
      }
    });

    test('caps the union of the two package inventories at 1024', () async {
      inventory(baselinePath, [
        for (var index = 0; index < 512; index++)
          _hostedPackage('baseline_$index', '1.0.0'),
      ]);
      final candidateRows = [
        for (var index = 0; index < 512; index++)
          _hostedPackage('candidate_$index', '1.0.0'),
      ];
      inventory(candidatePath, candidateRows);
      final atLimit = await compare(0);
      expect(atLimit['counts'], containsPair('compared', 1024));
      expect(atLimit['packages'], hasLength(1024));

      inventory(candidatePath, [
        ...candidateRows,
        _hostedPackage('exceeds_limit', '1.0.0'),
      ]);
      final report = await compare(4);
      expect(report['status'], 'partial');
      expect(report['reason'], 'limit_exceeded');
      expect(report['packages'], isEmpty);
      expect(report['counts'], containsPair('compared', 0));
    });

    test('requires one explicit safe project-relative path', () async {
      await run([], 2, command: command);
      await run([candidatePath, 'other.lock'], 2, command: command);
      await compare(2, candidate: '../candidate.lock');
      await compare(2, candidate: p.join(root.path, 'candidate.lock'));
    });

    test(
      'does not follow a candidate lockfile link',
      () async {
        inventory(baselinePath, []);
        final target = inventory(candidatePath, [
          _hostedPackage('hidden_package', '1.0.0'),
        ]);
        const linkPath = 'linked.lock';
        Link(p.join(root.path, linkPath)).createSync(target.path);
        final report = await compare(4, candidate: linkPath);
        expect(report['status'], 'partial');
        expect(report['reason'], 'lockfile_unavailable');
        expect(report['packages'], isEmpty);
        expect(report['candidate'], {
          'path': linkPath,
          'status': 'unavailable',
        });
      },
      skip: Platform.isWindows
          ? 'Symlink creation can require elevation.'
          : false,
    );
  });
}

String _hostedPackage(
  String name,
  String version, {
  String url = _pubDev,
  String? digest,
}) {
  final digestField = digest == null ? '' : ', sha256: "$digest"';
  return '''
  $name:
    dependency: transitive
    description: {name: $name, url: "$url"$digestField}
    source: hosted
    version: "$version"
''';
}

String _metadataUrl(String package) => 'https://pub.dev/api/packages/$package';

String _archiveUrl(String package, String version) =>
    'https://pub.dev/api/archives/$package-${Uri.encodeComponent(version)}.tar.gz';

Map<String, Object?> _release(
  String package,
  String version, {
  String? digest,
  bool retracted = false,
  String? dartConstraint,
  Map<String, Object?> environment = const {},
}) => {
  'version': version,
  'pubspec': {
    'name': package,
    'version': version,
    if (dartConstraint != null || environment.isNotEmpty)
      'environment': {
        if (dartConstraint != null) 'sdk': dartConstraint,
        ...environment,
      },
  },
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

List<int> _writeArchive(
  Directory root,
  String path,
  String package,
  String version,
  List<int> archive, {
  String? dartConstraint,
  Map<String, Object?> environment = const {},
}) {
  final listing = _listing(package, [
    _release(
      package,
      version,
      digest: sha256.convert(archive).toString(),
      dartConstraint: dartConstraint,
      environment: environment,
    ),
  ]);
  _writeCache(root, path, package, version, listing, archive: archive);
  return listing;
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
