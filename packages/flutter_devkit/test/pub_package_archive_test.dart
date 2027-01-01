import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:flutter_devkit/src/pub_package_archive.dart';
import 'package:flutter_devkit/src/pub_package_reviewed_guidance.dart';
import 'package:flutter_devkit/src/sdk_changelog_sections.dart';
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
    String package = _package,
    String version = _version,
  }) {
    final metadataUrl = 'https://pub.dev/api/packages/$package';
    final archiveUrl =
        'https://pub.dev/api/archives/$package-${Uri.encodeComponent(version)}.tar.gz';
    final metadata = utf8.encode(
      jsonEncode({
        'name': package,
        'versions': [
          {
            'version': version,
            'pubspec': {'name': package, 'version': version},
            'archive_url': archiveUrl,
            if (digest != null) 'archive_sha256': digest,
          },
        ],
      }),
    );
    File(project.resolve('archive.json')).writeAsStringSync(
      jsonEncode({
        'schema_version': 1,
        'kind': 'sdk_release_guidance',
        'sdk': 'pub-archive:$package',
        'version': version,
        'retrieved_at': '2026-12-02T04:30:00.000Z',
        'pub_version_metadata': _record(metadataUrl, metadata),
        if (!omit) 'pub_package_archive': _record(archiveUrl, archive),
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

  group('reviewed public package changelogs', () {
    const releases = {
      ('collection', '1.19.0'): (
        archiveDigest:
            'a1ace0a119f20aabc852d165077c036cd864315bd99b7eaa10a60100341941bf',
        changelogDigest:
            '989c273c2f8c06622d67694e38f0566550142adc4e7d4db6d70c4ac28f8ba9d6',
        lastLine: 16,
        structural: [9],
        findings: [
          ('optional_modernization', 3, 3),
          ('compatibility_fix', 4, 4),
          ('compatibility_fix', 5, 6),
          ('optional_modernization', 7, 7),
          ('optional_modernization', 8, 8),
          ('optional_modernization', 10, 10),
          ('optional_modernization', 11, 11),
          ('deprecation', 12, 12),
          ('deprecation', 13, 15),
          ('toolchain', 16, 16),
        ],
      ),
      ('collection', '1.19.1'): (
        archiveDigest:
            '2f5709ae4d3d59dd8f7cd309b4e023046b57d8a6c82130785d2b0e5868084e76',
        changelogDigest:
            '9a795e9f3881c5a28b01cf343e2b1cf8b2f6735969b6b296085ff5a26d455972',
        lastLine: 3,
        structural: <int>[],
        findings: [('dependencies', 3, 3)],
      ),
      ('flutter_svg', '2.2.3'): (
        archiveDigest:
            '87fbd7c534435b6c5d9d98b01e1fd527812b82e68ddd8bd35fc45ed0fa8f0a95',
        changelogDigest:
            '6ff4e00a6ca6cff12f74715a86cbcd15ec314651000514bb801d14225aa943bb',
        lastLine: 4,
        structural: <int>[],
        findings: [('optional_modernization', 3, 3), ('toolchain', 4, 4)],
      ),
      ('flutter_svg', '2.2.4'): (
        archiveDigest:
            '1ded017b39c8e15c8948ea855070a5ff8ff8b3d5e83f3446e02d6bb12add7ad9',
        changelogDigest:
            '026bf393fd98601e6150bfd3ff2b20901b7a8c942650c1c233cf113a3d89ec7c',
        lastLine: 4,
        structural: <int>[],
        findings: [('optional_modernization', 3, 3), ('toolchain', 4, 4)],
      ),
      ('http', '1.5.0'): (
        archiveDigest:
            'bb2ce4590bc2667c96f318d68cac1b5a7987ec819351d32b1c987239a815e007',
        changelogDigest:
            '1ef7071b7820a82cc55ca19d3e598926daa1855cfe0b531ad4c1561245a7827d',
        lastLine: 6,
        structural: <int>[],
        findings: [
          ('compatibility_fix', 3, 4),
          ('optional_modernization', 5, 5),
          ('optional_modernization', 6, 6),
        ],
      ),
    };

    Map<String, Object?> exactSection(
      int lastLine, {
      int firstUnclassifiedLine = 3,
      List<Map<String, Object?>> explicitFindings = const [],
    }) => {
      'status': 'section_found',
      'section_line': 1,
      'explicit_findings': explicitFindings,
      'unclassified_lines_observed': lastLine - firstUnclassifiedLine + 1,
      'unclassified_line_ranges': [
        {'start': firstUnclassifiedLine, 'end': lastLine},
      ],
    };

    void expectCoverage(
      Map<String, Object?>? report, {
      required int publisherLines,
      required List<(String, int, int)> coordinates,
      List<int> structural = const [],
      List<int> publisherClassifiedStarts = const [],
    }) {
      expect(report, isNotNull);
      expect(report!['status'], 'complete');
      expect(report['publisher_lines'], publisherLines);
      expect(report['structural_lines'], structural);
      expect(report['unclassified_lines_remaining'], 0);
      final findings = (report['findings'] as List).cast<Map>();
      expect(
        findings.map(
          (finding) =>
              (finding['category'], finding['start_line'], finding['end_line']),
        ),
        coordinates,
      );
      expect(
        findings.map((finding) => finding['summary']),
        everyElement(isNotEmpty),
      );
      expect(
        findings
            .where((finding) => finding.containsKey('publisher_classified'))
            .map(
              (finding) =>
                  (finding['start_line'], finding['publisher_classified']),
            ),
        publisherClassifiedStarts.map((line) => (line, true)),
      );
    }

    for (final entry in releases.entries) {
      final (package, version) = entry.key;
      test('registers complete reviewed coverage for $package $version', () {
        final source = entry.value;
        final review = reviewedPubPackageChangelog(
          package: package,
          version: version,
          archiveDigest: source.archiveDigest,
          changelogDigest: source.changelogDigest,
        );
        expect(review, isNotNull);
        expectCoverage(
          review!.report(exactSection(source.lastLine)),
          publisherLines: source.lastLine - 2,
          structural: source.structural,
          coordinates: source.findings,
        );
      });
    }

    group('http 1.6.0 publisher evidence', () {
      const version = '1.6.0';
      const changelog = '''## 1.6.0

* **Breaking change**: A fixture compatibility label.
  The first continuation line.
  The second continuation line.
* A fixture without an explicit label.
  Its continuation line.
* Another fixture line.
* A final fixture line.
''';
      const publisherFinding = {
        'line': 3,
        'end_line': 5,
        'category': 'required_compatibility',
      };
      ReviewedPubPackageChangelog?
      reviewedHttp() => reviewedPubPackageChangelog(
        package: 'http',
        version: version,
        archiveDigest:
            '87721a4a50b19c7f1d49001e51409bddc46303966ce89a65af4f4e6004896412',
        changelogDigest:
            '9a6ba3bc202ce976bd6f5eee4a35a8c5a08d60817746103d5354eec17089a876',
      );

      test('retains publisher coordinates in reviewed coverage', () {
        expect(pubPackageChangelogSection(changelog, version), {
          'status': 'section_found',
          'section_line': 1,
          'explicit_findings': [
            {'line': 3, 'category': 'required_compatibility'},
          ],
          'unclassified_lines_observed': 4,
        });
        final section = pubPackageChangelogSection(
          changelog,
          version,
          includeUnclassifiedCoordinates: true,
        );
        expect(
          section,
          exactSection(
            9,
            firstUnclassifiedLine: 6,
            explicitFindings: [publisherFinding],
          ),
        );
        final review = reviewedHttp();
        expect(review, isNotNull);
        expectCoverage(
          review!.report(section),
          publisherLines: 7,
          coordinates: [
            ('required_compatibility', 3, 5),
            ('compatibility_fix', 6, 7),
            ('optional_modernization', 8, 8),
            ('optional_modernization', 9, 9),
          ],
          publisherClassifiedStarts: [3],
        );
      });

      test('withholds coverage after publisher label or coordinates drift', () {
        final review = reviewedHttp()!;
        for (final drift in [
          {'category': 'compatibility_fix'},
          {'line': 4},
          {'end_line': 4},
        ]) {
          final section = exactSection(
            9,
            firstUnclassifiedLine: 6,
            explicitFindings: [
              {...publisherFinding, ...drift},
            ],
          );
          expect(review.report(section), isNull, reason: '$drift');
        }
      });
    });

    group('meta publisher evidence', () {
      // Only the selected sections are needed to exercise the line scanner.
      const releases = {
        '1.17.0': (
          archiveDigest: '23f08335362185a5ea2ad3a4e597f1375e78bce8a040df5c600c8d3552ef2394',
          changelogDigest: '0ef10a48afcd430e15af58a45c2266ad128bf4ca9affdc152fe60cfdf28b6059',
          body: '''
## 1.17.0

- Introduce `@awaitNotRequired` to annotate `Future`-returning functions and
  `Future`-typed fields and top-level variables whose value does not
  necessarily need to be awaited. This annotation can be used to suppress
  `unawaited_futures` and `discarded_futures` lint diagnostics at call sites.

  For example, this `log` function returns a `Future`, but maybe the return
  value is typically not important, and is only useful in tests or while
  debugging:

  ```dart
  @awaitNotRequired Future<LogMessage> log(String message) { ... }

  void fn() {
    log('Message'); // Not important to wait for logging to complete.
  }
  ```

  Without the annotation on `log`, the analyzer may report a lint diagnostic at
  the call to `log`, such as `unawaited_futures` or `discarded_futures`
  regarding the danger of not awaiting the function call, depending on what
  lint rules are enabled.

- Mark `Required` and `required` as `@Deprecated`.
- Update SDK constraints to `^3.5.0`.
''',
          ranges: [
            {'start': 3, 'end': 6},
            {'start': 8, 'end': 10},
            {'start': 20, 'end': 23},
            {'start': 25, 'end': 26},
          ],
          publisherLines: 13,
          structural: [8, 9, 10, 20, 21, 22, 23],
          findings: [
            ('optional_modernization', 3, 6),
            ('deprecation', 25, 25),
            ('toolchain', 26, 26),
          ],
        ),
        '1.18.0': (
          archiveDigest: '1741988757a65eb6b36abe716829688cf01910bbf91c34354ff7ec1c3de2b349',
          changelogDigest: '219319ec2b3f54a6c00065730dd9d12957c301eefcaf37c080fbb49259b3ab1c',
          body: '''
## 1.18.0

- The `@redeclare` annotation is no longer considered experimental.
- Two new TargetKinds are introduced: `TargetKind.exportDirective`, which
  indicates an annotation is valid on an export directive, and
  `TargetKind.partOfDirective`, which indicates an annnotation is valid on a
  "part of" directive.
- The `TargetKind.directive` value is deprecated in favor of the above new
  TargetKinds and the existing `TargetKind.library`.
''',
          ranges: [
            {'start': 3, 'end': 9},
          ],
          publisherLines: 7,
          structural: <int>[],
          findings: [
            ('optional_modernization', 3, 3),
            ('optional_modernization', 4, 7),
            ('deprecation', 8, 9),
          ],
        ),
      };

      for (final MapEntry(key: version, value: source) in releases.entries) {
        test('matches the published $version section and exact archive', () {
          final section = pubPackageChangelogSection(
            source.body,
            version,
            includeUnclassifiedCoordinates: true,
          );
          expect(section, {
            'status': 'section_found',
            'section_line': 1,
            'explicit_findings': [],
            'unclassified_lines_observed': source.publisherLines,
            'unclassified_line_ranges': source.ranges,
          });
          final review = reviewedPubPackageChangelog(
            package: 'meta',
            version: version,
            archiveDigest: source.archiveDigest,
            changelogDigest: source.changelogDigest,
          )!;
          expectCoverage(
            review.report(section),
            publisherLines: source.publisherLines,
            coordinates: source.findings,
            structural: source.structural,
          );

          final shifted = source.body.replaceFirst('\n\n', '\n\n\n');
          expect(
            review.report(
              pubPackageChangelogSection(
                shifted,
                version,
                includeUnclassifiedCoordinates: true,
              ),
            ),
            isNull,
          );
          final substitute = _tar([
            _entry('CHANGELOG.md', utf8.encode(source.body)),
          ]);
          final report = load(
            substitute,
            digest: sha256.convert(substitute).toString(),
            package: 'meta',
            version: version,
          ).report;
          expect(
            report['archive'],
            containsPair('status', 'verified_against_metadata'),
          );
          expect(
            (report['changelog'] as Map)['exact_section'],
            pubPackageChangelogSection(source.body, version),
          );
        });
      }
    });

    test('requires the exact package, version and both verified digests', () {
      final source = releases[('collection', '1.19.0')]!;
      final different = releases[('collection', '1.19.1')]!;
      for (final (package, version, archiveDigest, changelogDigest) in [
        (_package, '1.19.0', source.archiveDigest, source.changelogDigest),
        (
          'collection',
          '1.19.0+1',
          source.archiveDigest,
          source.changelogDigest,
        ),
        ('collection', '1.19.1', source.archiveDigest, source.changelogDigest),
        (
          'collection',
          '1.19.0',
          different.archiveDigest,
          source.changelogDigest,
        ),
        (
          'collection',
          '1.19.0',
          source.archiveDigest,
          different.changelogDigest,
        ),
      ]) {
        expect(
          reviewedPubPackageChangelog(
            package: package,
            version: version,
            archiveDigest: archiveDigest,
            changelogDigest: changelogDigest,
          ),
          isNull,
        );
      }
    });

    test(
      'withholds coverage after section heading or line evidence drifts',
      () {
        final source = releases[('collection', '1.19.0')]!;
        final review = reviewedPubPackageChangelog(
          package: 'collection',
          version: '1.19.0',
          archiveDigest: source.archiveDigest,
          changelogDigest: source.changelogDigest,
        )!;
        final section = exactSection(source.lastLine);
        for (final drift in [
          {'status': 'ambiguous_section'},
          {'section_line': 2},
          {
            'explicit_findings': [
              {'line': 3, 'category': 'optional_modernization'},
            ],
          },
          {'unclassified_lines_observed': 13},
          {
            'unclassified_line_ranges': [
              {'start': 4, 'end': 17},
            ],
          },
          {'unclassified_lines_omitted': 1},
          {'findings_truncated': true},
          {'scan_truncated': true},
        ]) {
          expect(
            review.report({...section, ...drift}),
            isNull,
            reason: '$drift',
          );
        }
      },
    );

    test(
      'withholds coverage for a substituted archive with matching heading',
      () {
        const version = '1.19.1';
        final archive = _tar([
          _entry(
            'CHANGELOG.md',
            utf8.encode('## $version\n\n- Fixture text\n'),
          ),
        ]);
        final report = load(
          archive,
          digest: sha256.convert(archive).toString(),
          package: 'collection',
          version: version,
        ).report;
        expect(
          report['archive'],
          containsPair('status', 'verified_against_metadata'),
        );
        expect(report['changelog_status'], 'available');
        expect((report['changelog'] as Map)['exact_section'], {
          'status': 'section_found',
          'section_line': 1,
          'explicit_findings': [],
          'unclassified_lines_observed': 1,
        });
      },
    );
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
