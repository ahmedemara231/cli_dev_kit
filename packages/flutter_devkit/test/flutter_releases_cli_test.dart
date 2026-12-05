import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/dart_release_inventory.dart';
import 'package:flutter_devkit/src/sdk_guidance_capture.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test(
    'offline release inspection reports metadata and partial evidence',
    () async {
      final fixture = Directory.systemTemp.createTempSync(
        'devkit-archive-cli-',
      );
      addTearDown(() => fixture.deleteSync(recursive: true));
      final archive = File(p.join(fixture.path, 'archive.json'));
      final original = jsonEncode({
        'base_url':
            'https://storage.googleapis.com/flutter_infra_release/releases',
        'current_release': {'stable': 'a' * 40},
        'releases': [
          {
            'hash': 'a' * 40,
            'channel': 'stable',
            'version': '3.44.1',
            'dart_sdk_arch': 'x64',
            'dart_sdk_version': '3.12.1',
            'release_date': '2026-07-02T00:00:00.000Z',
            'archive': 'stable/linux/flutter_linux_3.44.1-stable.tar.xz',
            'sha256': 'f' * 64,
          },
          {
            'hash': 'b' * 40,
            'channel': 'stable',
            'version': '3.44.0',
            'dart_sdk_arch': 'x64',
            'dart_sdk_version': '3.12.0',
            'release_date': '2026-07-01T00:00:00.000Z',
            'archive': 'stable/linux/flutter_linux_3.44.0-stable.tar.xz',
            'sha256': 'e' * 64,
          },
        ],
      });
      archive.writeAsStringSync(original);

      Future<Map<String, dynamic>> call(List<String> command, int expected) =>
          _offlineCall(fixture, command, expected);

      const fetch = ['upgrade', 'fetch-archive', 'linux', 'cache.json'];
      final dryRun = await call([...fetch, '--dry-run'], 0);
      expect(dryRun['dry_run'], isTrue);
      expect(dryRun['archive_platform'], 'linux');
      expect(
        dryRun['official_url'],
        'https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json',
      );
      await call(fetch, 5);
      expect(File(p.join(fixture.path, 'cache.json')).existsSync(), isFalse);
      for (final output in ['archive.json', '../escape.json', 'cache.dart']) {
        await call([...fetch.take(3), output, '--dry-run'], 2);
      }
      await call(['upgrade', 'fetch-archive', 'other', 'out.json'], 2);
      const fetchDart = ['upgrade', 'fetch-dart-archive', 'dart.json'];
      final dartPreview = await call([...fetchDart, '--dry-run'], 0);
      expect(dartPreview['official_url'], DartReleaseInventory.officialUrl);
      await call(fetchDart, 5);
      final dartCache = File(p.join(fixture.path, 'dart.json'));
      expect(dartCache.existsSync(), isFalse);

      const releases = [
        'upgrade',
        'releases',
        'archive.json',
        '--from',
        '3.44.0',
        '--to',
        '3.44.1',
      ];
      final result = await call(releases, 0);
      expect(result.containsKey('guidance_selection'), isFalse);
      expect(
        (result['releases'] as List).map((row) => (row as Map)['version']),
        ['3.44.0', '3.44.1'],
      );
      final page = utf8.encode(
        jsonEncode({
          'prefixes': [
            'channels/stable/release/3.12.0/',
            'channels/stable/release/3.12.1/',
          ],
        }),
      );
      dartCache.writeAsStringSync(
        jsonEncode({
          'schema_version': 1,
          'kind': 'dart_stable_release_inventory',
          'source_url': DartReleaseInventory.officialUrl,
          'retrieved_at': '2026-12-01T16:00:00.000Z',
          'pages': [
            {
              'base64': base64.encode(page),
              'sha256': '${sha256.convert(page)}',
            },
          ],
        }),
      );
      final withInventory = await call([
        ...releases,
        '--dart-archive',
        'dart.json',
      ], 0);
      final range =
          (withInventory['release_guidance'] as Map)['dart_range'] as Map;
      expect(range['status'], 'inventory_available');
      expect(range['inventory_versions'], ['3.12.0', '3.12.1']);
      expect(range['inventory_versions_without_reviewed_findings'], [
        '3.12.0',
        '3.12.1',
      ]);
      expect((range['inventory_source'] as Map)['path'], 'dart.json');
      final inventoryBytes = dartCache.readAsBytesSync();
      final withInventoryPlan = await call([
        'upgrade',
        'flutter',
        '--release-archive',
        'archive.json',
        '--from',
        '3.44.0',
        '--to',
        '3.44.1',
        '--dart-archive',
        'dart.json',
      ], 4);
      expect(
        (withInventoryPlan['release_archive'] as Map)['release_guidance'],
        withInventory['release_guidance'],
      );
      expect(dartCache.readAsBytesSync(), inventoryBytes);
      await call([...fetchDart, '--dry-run'], 2);
      await call(['upgrade', 'flutter', '--dart-archive', 'dart.json'], 2);
      expect(
        (await call([...releases, '--arch', 'arm64'], 4))['status'],
        'partial',
      );
      final plan = await call([
        'upgrade',
        'flutter',
        '--release-archive',
        'archive.json',
        '--from',
        '3.44.0',
        '--to',
        '3.44.1',
      ], 4);
      expect(plan['status'], 'partial');
      final evidence = plan['release_archive'] as Map;
      expect(evidence['baseline_source'], 'explicit');
      expect(evidence['status'], 'available');
      expect((evidence['releases'] as List), hasLength(2));
      expect(evidence['release_guidance'], result['release_guidance']);
      expect(
        (evidence['release_guidance']
            as Map)['flutter_without_reviewed_findings'],
        ['3.44.0', '3.44.1'],
      );
      expect(
        (plan['steps'] as List).any(
          (step) =>
              (step as Map)['id'] == 'release_evidence' &&
              step['status'] == 'pending',
        ),
        isTrue,
      );
      await call(['upgrade', 'flutter', '--from', '3.44.0'], 2);
      await call([
        'upgrade',
        'flutter',
        '--release-archive',
        'archive.json',
      ], 2);
      final macArchive = File(p.join(fixture.path, 'macos.json'));
      final macBytes = original
          .replaceAll(
            'stable/linux/flutter_linux_',
            'stable/macos/flutter_macos_',
          )
          .replaceAll('.tar.xz', '.zip');
      macArchive.writeAsStringSync(macBytes);
      final macReport = await call([
        'upgrade',
        'releases',
        'macos.json',
        '--platform',
        'macos',
        '--from',
        '3.44.0',
        '--to',
        '3.44.1',
      ], 0);
      expect(macReport['archive_platform'], 'macos');
      final macPlan = await call([
        'upgrade',
        'flutter',
        '--release-archive',
        'macos.json',
        '--archive-platform',
        'macos',
        '--from',
        '3.44.0',
        '--to',
        '3.44.1',
      ], 4);
      expect((macPlan['release_archive'] as Map)['archive_platform'], 'macos');
      await call(['upgrade', 'flutter', '--archive-platform', 'macos'], 2);
      expect(macArchive.readAsStringSync(), macBytes);
      expect(archive.readAsStringSync(), original);
      expect(
        fixture.listSync().map((file) => p.basename(file.path)),
        unorderedEquals(['archive.json', 'macos.json', 'dart.json']),
      );
    },
  );

  group('offline SDK guidance directory', () {
    const retrieval = '2026-12-01T16:00:00.000Z';
    const baseline = '3.44.0';
    const target = '3.44.1';
    const directory = ['--guidance-directory', 'guidance'];
    const inventory = ['--dart-archive', 'dart.json'];
    const releases = ['upgrade', 'releases', 'archive.json'];
    const endpoints = ['--from', baseline, '--to', target];
    late Directory fixture;

    void write(String path, String contents) {
      File(p.joinAll([fixture.path, ...path.split('/')]))
          .writeAsStringSync(contents);
    }

    void writeArchive(
      List<String> versions, {
      Map<String, List<String>> revisions = const {},
      Map<String, String> bundledDart = const {},
    }) => write(
      'archive.json',
      jsonEncode({
        'base_url':
            'https://storage.googleapis.com/flutter_infra_release/releases',
        'current_release': {
          'stable': revisions[versions.first]?.first ?? 'a' * 40,
        },
        'releases': [
          for (final version in versions)
            for (final revision in revisions[version] ?? ['a' * 40])
              {
                'hash': revision,
                'channel': 'stable',
                'version': version,
                'dart_sdk_arch': 'x64',
                'dart_sdk_version':
                    bundledDart[version] ??
                    (version == target ? '3.12.2' : '3.12.0'),
                'release_date': retrieval,
                'archive': 'stable/linux/flutter_linux_$version-stable.tar.xz',
                'sha256': 'b' * 64,
              },
        ],
      }),
    );

    void writeGuidance(String path, String sdk, String version) {
      const revision = 'c8a0db5978a68d4037f7e5294ffc79867935c8c2';
      final official = SdkGuidanceCapture.initialSource(sdk, version);
      final notesUrl = sdk == 'dart'
          ? Uri.https(
              'raw.githubusercontent.com',
              '/dart-lang/sdk/$revision/CHANGELOG.md',
            )
          : official;
      write(
        path,
        jsonEncode({
          'schema_version': 1,
          'kind': 'sdk_release_guidance',
          'sdk': sdk,
          'version': version,
          'retrieved_at': retrieval,
          if (sdk == 'dart')
            'metadata': {
              'url': official.toString(),
              ..._captureBytes(
                jsonEncode({
                  'version': version,
                  'revision': revision,
                  'date': '2026-07-03',
                }),
              ),
            },
          'release_notes': {
            'url': notesUrl.toString(),
            ..._captureBytes(switch (sdk) {
              'dart' =>
                '## $version\n\n- **Breaking change:** Fixture update.\n',
              'flutter' when version == baseline =>
                '# Flutter $version release notes\n\n## Framework\n- Fixture update.\n',
              _ => '### $version\n\n- Fixture update.\n',
            }),
          },
        }),
      );
    }

    Map<String, String> source(String sdk, String version, String status) => {
      'sdk': sdk,
      'version': version,
      'path': 'guidance/${sdk.replaceFirst(':', '-')}-$version.json',
      if (status != 'unsupported_version')
        'official_url': SdkGuidanceCapture.initialSource(
          sdk,
          version,
        ).toString(),
      'status': status,
    };

    setUp(() {
      fixture = Directory.systemTemp.createTempSync('devkit-release-guidance-');
      addTearDown(() => fixture.deleteSync(recursive: true));
      Directory(p.join(fixture.path, 'guidance')).createSync();
      writeArchive([target, baseline]);
      write(
        'dart.json',
        jsonEncode({
          'schema_version': 1,
          'kind': 'dart_stable_release_inventory',
          'source_url': DartReleaseInventory.officialUrl,
          'retrieved_at': retrieval,
          'pages': [
            _captureBytes(
              jsonEncode({
                'prefixes': [
                  'channels/stable/release/3.12.0/',
                  'channels/stable/release/3.12.1/',
                  'channels/stable/release/3.12.3/',
                ],
              }),
            ),
          ],
        }),
      );
    });

    test(
      'selects exact release and inventory sources and honors overrides',
      () async {
        writeArchive([target, '$baseline+hotfix.1', baseline]);
        writeGuidance('guidance/flutter-$baseline.json', 'flutter', baseline);
        writeGuidance('guidance/dart-3.12.1.json', 'dart', '3.12.1');
        writeGuidance('guidance/dart-3.12.0.json', 'dart', '3.12.2');
        writeGuidance('explicit-target.json', 'flutter', target);
        write('guidance/flutter-$target.json', 'invalid fixture');
        write('guidance/dart-3.12.3.json', 'out-of-range fixture');
        write('guidance/flutter-$target-copy.json', 'noncanonical fixture');

        final options = [...inventory, ...directory];
        final partial = await _offlineCall(fixture, [
          ...releases,
          ...endpoints,
          ...options,
        ], 0);
        List<Map<String, String>> sources(String targetStatus) => [
          source('flutter', baseline, 'loaded'),
          source('flutter', '$baseline+hotfix.1', 'unsupported_version'),
          source('flutter', target, targetStatus),
          source('dart', '3.12.0', 'identity_mismatch'),
          source('dart', '3.12.1', 'loaded'),
          source('dart', '3.12.2', 'missing'),
        ];
        expect(partial['guidance_selection'], {
          'path': 'guidance',
          'status': 'partial',
          'sources': sources('invalid'),
        });
        final overridden = [...options, '--guidance', 'explicit-target.json'];
        final explicit = await _offlineCall(fixture, [
          ...releases,
          ...endpoints,
          ...overridden,
        ], 0);
        expect(explicit['guidance_selection'], {
          'path': 'guidance',
          'status': 'partial',
          'sources': sources('explicit'),
        });
        final guidance = explicit['release_guidance'] as Map;
        final flutterRows = (guidance['flutter'] as List).cast<Map>();
        expect(
          flutterRows.last['captured_source'],
          containsPair('path', 'explicit-target.json'),
        );
        final dartRows = ((guidance['dart_range'] as Map)['versions'] as List)
            .cast<Map>();
        final inventoryOnly = dartRows.singleWhere(
          (row) => row['version'] == '3.12.1',
        );
        expect(inventoryOnly['reported_in_flutter_archives'], isFalse);
        expect(inventoryOnly['reported_in_dart_inventory'], isTrue);
        expect(
          inventoryOnly['captured_source'],
          containsPair('path', 'guidance/dart-3.12.1.json'),
        );
        expect(dartRows.first['captured_source'], isNull);
        expect(dartRows.last['captured_source'], isNull);
        expect(
          await _offlineCall(fixture, [
            ...releases,
            ...endpoints,
            ...overridden,
          ], 0),
          explicit,
        );

        final plan = await _offlineCall(fixture, [
          'upgrade',
          'flutter',
          '--release-archive',
          'archive.json',
          ...endpoints,
          ...overridden,
        ], 4);
        final planArchive = plan['release_archive'] as Map;
        expect(
          planArchive['guidance_selection'],
          explicit['guidance_selection'],
        );
        expect(planArchive['release_guidance'], guidance);
        expect(plan['status'], 'partial');
      },
    );

    test(
      'reports a complete directory selection and requires explicit scope',
      () async {
        writeGuidance('guidance/flutter-$baseline.json', 'flutter', baseline);
        writeGuidance('guidance/dart-3.12.0.json', 'dart', '3.12.0');
        final result = await _offlineCall(fixture, [
          ...releases,
          '--from',
          baseline,
          '--to',
          baseline,
          ...directory,
        ], 0);
        expect(result['guidance_selection'], {
          'path': 'guidance',
          'status': 'available',
          'sources': [
            source('flutter', baseline, 'loaded'),
            source('dart', '3.12.0', 'loaded'),
          ],
        });
        await _offlineCall(fixture, [
          'upgrade',
          'flutter',
          '--to',
          target,
          ...directory,
        ], 2);
        await _offlineCall(fixture, [
          ...releases,
          ...endpoints,
          '--guidance-directory',
          '../guidance',
        ], 2);
      },
    );

    test(
      'refuses linked guidance scopes and leaves linked captures unusable',
      () async {
        writeGuidance('outside.json', 'flutter', baseline);
        Link(p.join(fixture.path, 'guidance', 'flutter-$baseline.json'))
            .createSync(p.join(fixture.path, 'outside.json'));
        Link(p.join(fixture.path, 'linked-dir'))
            .createSync(p.join(fixture.path, 'guidance'));
        final result = await _offlineCall(fixture, [
          ...releases,
          ...endpoints,
          ...directory,
        ], 0);
        expect(result['guidance_selection'], {
          'path': 'guidance',
          'status': 'partial',
          'sources': [
            source('flutter', baseline, 'invalid'),
            source('flutter', target, 'missing'),
            source('dart', '3.12.0', 'missing'),
            source('dart', '3.12.2', 'missing'),
          ],
        });
        await _offlineCall(fixture, [
          ...releases,
          ...endpoints,
          '--guidance-directory',
          'linked-dir',
        ], 2);
      },
      skip: Platform.isWindows
          ? 'Creating symlinks may require elevation.'
          : false,
    );

    const reviewed = '3.50.0';
    const reviewedRevision = 'ab2912035e160d9cad6306df307576da6128ebdb';
    const nativeRanges = {
      'flutter-android': 'android_toolchain_range',
      'flutter-xcode': 'xcode_toolchain_range',
      'flutter-cocoapods': 'cocoapods_toolchain_range',
      'flutter-visual-studio': 'visual_studio_toolchain_range',
      'flutter-linux-desktop': 'linux_desktop_toolchain_range',
    };

    test('selects the exact cataloged Flutter policies and guides', () async {
      const guideIds = [
        'material-ui-and-cupertino-ui',
        'restrict-android-engine-flags-release-mode',
        'soft-hyphen-rendering',
        'stricter-android-entrypoint-intent-verification',
        'viewport-fit-cover-safe-area',
        'widgetspan-rtl-bidi-order',
      ];
      const indexDate = '2026-11-30';
      const dartVersion = '3.14.0';
      writeArchive(
        [reviewed],
        revisions: {
          reviewed: [reviewedRevision],
        },
        bundledDart: {reviewed: dartVersion},
      );
      write('guidance/flutter-android-$reviewed.json', 'invalid policy');
      write(
        'guidance/flutter-guide-${guideIds.first}-$reviewed.json',
        'invalid guide',
      );
      write('guidance/flutter-breaking-index-$indexDate.json', 'invalid index');
      final result = await _offlineCall(fixture, [
        ...releases,
        '--from',
        reviewed,
        '--to',
        reviewed,
        ...directory,
      ], 0);
      final selection = result['guidance_selection'] as Map;
      final sources = (selection['sources'] as List).cast<Map>();
      expect(selection['status'], 'partial');
      expect(sources.take(2), [
        source('flutter', reviewed, 'missing'),
        source('dart', dartVersion, 'missing'),
      ]);
      expect(
        sources.skip(2),
        unorderedEquals([
          for (final kind in nativeRanges.keys)
            source(
              kind,
              reviewed,
              kind == 'flutter-android' ? 'invalid' : 'missing',
            ),
          source('flutter-migration', reviewed, 'missing'),
          for (final id in guideIds)
            source(
              'flutter-guide:$id',
              reviewed,
              id == guideIds.first ? 'invalid' : 'missing',
            ),
          source('flutter-breaking-index', indexDate, 'invalid'),
        ]),
      );
      expect(sources.last['sdk'], 'flutter-breaking-index');

      final guidance = result['release_guidance'] as Map;
      for (final range in nativeRanges.values) {
        expect((guidance[range] as Map)['releases'], [
          {
            'flutter_version': reviewed,
            'role': 'baseline_and_target',
            'status': 'not_captured',
          },
        ]);
      }
      final migration =
          (guidance['flutter_migration_range'] as Map)['releases'] as List;
      final migrationRow = migration.single as Map;
      expect(migrationRow['migration_source_status'], 'not_selected');
      expect(migrationRow['linked_guides_status'], 'incomplete');
      expect(migrationRow['linked_guides'], [
        for (final id in guideIds) {'id': id, 'status': 'not_captured'},
      ]);
    });

    test(
      'keeps an exact supplemental source distinct from primary notes',
      () async {
        const hotfix = '3.47.8';
        const hotfixRevision = '737ba8f885dc774b53b442759999a312c9461e4e';
        writeArchive(
          [hotfix],
          revisions: {
            hotfix: [hotfixRevision],
          },
          bundledDart: {hotfix: '3.13.7'},
        );
        writeGuidance('guidance/flutter-$hotfix.json', 'flutter', hotfix);
        write('guidance/flutter-supplement-$hotfix.json', 'invalid supplement');
        final result = await _offlineCall(fixture, [
          ...releases,
          '--from',
          hotfix,
          '--to',
          hotfix,
          ...directory,
        ], 0);
        final selection = result['guidance_selection'] as Map;
        final sources = (selection['sources'] as List).cast<Map>();
        expect(
          sources,
          containsAll([
            source('flutter', hotfix, 'loaded'),
            source('flutter-supplement', hotfix, 'invalid'),
            source('flutter-breaking-index', '2026-11-30', 'missing'),
          ]),
        );
        expect(
          sources.map((row) => row['sdk']),
          isNot(contains('flutter-migration')),
        );
      },
    );

    test(
      'skips native captures for mismatched or unresolved revisions',
      () async {
        write('guidance/flutter-android-$reviewed.json', 'unselected policy');
        for (final (revisions, exitCode, expectedStatus) in [
          (['c' * 40], 0, 'archive_revision_mismatch'),
          ([reviewedRevision, 'c' * 40], 4, 'archive_revision_unresolved'),
        ]) {
          writeArchive(
            [reviewed],
            revisions: {reviewed: revisions},
            bundledDart: {reviewed: '3.14.0'},
          );
          final result = await _offlineCall(fixture, [
            ...releases,
            '--from',
            reviewed,
            '--to',
            reviewed,
            ...directory,
          ], exitCode);
          final selection = result['guidance_selection'] as Map;
          final sources = (selection['sources'] as List).cast<Map>();
          expect(
            sources.where((row) => nativeRanges.containsKey(row['sdk'])),
            isEmpty,
          );
          final guidance = result['release_guidance'] as Map;
          for (final range in nativeRanges.values) {
            final rows = (guidance[range] as Map)['releases'] as List;
            expect(rows.single, containsPair('status', expectedStatus));
          }
        }
      },
    );

    test(
      'caps directory selection before opening any expected captures',
      () async {
        writeArchive([for (var patch = 0; patch < 64; patch++) '3.44.$patch']);
        const longRange = [...releases, '--from', baseline];
        final bounded = await _offlineCall(fixture, [
          ...longRange,
          '--to',
          '3.44.61',
          ...directory,
        ], 0);
        expect(
          (bounded['guidance_selection'] as Map)['sources'],
          hasLength(64),
        );
        await _offlineCall(fixture, [
          ...longRange,
          '--to',
          '3.44.62',
          ...directory,
        ], 2);
        final explicitOnly = await _offlineCall(fixture, [
          ...longRange,
          '--to',
          '3.44.62',
        ], 0);
        expect(explicitOnly.containsKey('guidance_selection'), isFalse);
      },
    );

    const fetchRange = ['upgrade', 'fetch-guidance-range', 'archive.json'];
    const fetchBaseline = [
      ...fetchRange,
      '--from',
      baseline,
      '--to',
      baseline,
      ...directory,
    ];
    const baselineDart = '3.12.0';
    const baselineDartPath = 'guidance/dart-$baselineDart.json';

    List<Map> rangeSources(Map report) =>
        (report['sources'] as List).cast<Map>();

    List<Map> sourceIdentities(Map report) => [
      for (final row in rangeSources(report))
        Map.of(row)
          ..remove('sha256')
          ..remove('retrieved_at')
          ..remove('reason'),
    ];

    test('previews a range offline and declines offline creation', () async {
      writeGuidance('selected-baseline.json', 'flutter', baseline);
      const command = [
        ...fetchBaseline,
        '--guidance',
        'selected-baseline.json',
      ];
      final preview = await _offlineCall(fixture, [...command, '--dry-run'], 0);
      expect(preview, containsPair('archive_status', 'available'));
      expect(preview, containsPair('from', baseline));
      expect(preview, containsPair('to', baseline));
      expect(preview, containsPair('guidance_directory', 'guidance'));
      expect(preview, containsPair('dry_run', isTrue));
      expect(preview['files'], [baselineDartPath]);
      expect(preview['sources'], [
        source('flutter', baseline, 'explicit'),
        source('dart', baselineDart, 'planned'),
      ]);

      final offline = await _offlineCall(fixture, command, 5);
      expect(offline['dry_run'], isFalse);
      expect(offline['files'], isEmpty);
      expect(sourceIdentities(offline), [
        source('flutter', baseline, 'explicit'),
        source('dart', baselineDart, 'offline'),
      ]);
    });

    test('retains a file created while the publisher responds', () async {
      const outputPath = 'guidance/flutter-$baseline.json';
      const concurrentContents = 'Created concurrently by the user';
      writeGuidance(baselineDartPath, 'dart', baselineDart);
      final before = _fixtureSnapshot(fixture);
      final requests = <Uri>[];
      final official = SdkGuidanceCapture.initialSource('flutter', baseline);
      final result = await _mockedRangeCall(
        fixture,
        fetchBaseline,
        4,
        requests,
        {official: (HttpStatus.ok, '# Flutter $baseline release notes\n')},
        onRequest: (_) => write(outputPath, concurrentContents),
      );
      expect(requests, [official]);
      expect(result['files'], isEmpty);
      expect(sourceIdentities(result), [
        source('flutter', baseline, 'destination_unavailable'),
        source('dart', baselineDart, 'loaded'),
      ]);
      expect(_fixtureSnapshot(fixture), {
        ...before,
        outputPath: base64.encode(utf8.encode(concurrentContents)),
      });
    });

    test(
      'preserves malformed, mismatched, and protected destinations',
      () async {
        write('guidance/flutter-$baseline.json', 'retained invalid capture');
        writeGuidance('guidance/flutter-$target.json', 'flutter', baseline);
        write(
          'devkit.yaml',
          'schema_version: 1\nprofile: minimal\n'
              'protected_paths: [$baselineDartPath]\n',
        );
        const targetDart = '3.12.2';
        writeGuidance('guidance/dart-$targetDart.json', 'dart', targetDart);
        const command = [...fetchRange, ...endpoints, ...directory];
        final preview = await _offlineCall(fixture, [
          ...command,
          '--dry-run',
        ], 4);
        final expectedSources = [
          source('flutter', baseline, 'invalid'),
          source('flutter', target, 'identity_mismatch'),
          source('dart', baselineDart, 'destination_unavailable'),
          source('dart', targetDart, 'loaded'),
        ];
        expect(preview['files'], isEmpty);
        expect(preview['sources'], expectedSources);

        final before = _fixtureSnapshot(fixture);
        final requests = <Uri>[];
        final live = await _mockedRangeCall(
          fixture,
          command,
          4,
          requests,
          const {},
        );
        expect(live['files'], isEmpty);
        expect(live['sources'], expectedSources);
        expect(requests, isEmpty);
        expect(_fixtureSnapshot(fixture), before);
      },
    );

    test('keeps completed captures when another source fails and retries only the gap', () async {
      const targetDart = '3.12.2';
      const baselinePath = 'guidance/flutter-$baseline.json';
      const targetPath = 'guidance/flutter-$target.json';
      writeGuidance(baselineDartPath, 'dart', baselineDart);
      writeGuidance('guidance/dart-$targetDart.json', 'dart', targetDart);
      const command = [...fetchRange, ...endpoints, ...directory];
      final baselineUrl = SdkGuidanceCapture.initialSource('flutter', baseline);
      final targetUrl = SdkGuidanceCapture.initialSource('flutter', target);
      final before = _fixtureSnapshot(fixture);
      final requests = <Uri>[];
      final partial = await _mockedRangeCall(fixture, command, 4, requests, {
        baselineUrl: (
          HttpStatus.ok,
          '# Flutter $baseline release notes\n\n'
              '## Framework\n- Fixture update.\n',
        ),
        targetUrl: (HttpStatus.serviceUnavailable, ''),
      });
      expect(requests, unorderedEquals([baselineUrl, targetUrl]));
      expect(partial['files'], [baselinePath]);
      expect(sourceIdentities(partial), [
        source('flutter', baseline, 'captured'),
        source('flutter', target, 'acquisition_unavailable'),
        source('dart', baselineDart, 'loaded'),
        source('dart', targetDart, 'loaded'),
      ]);
      final afterPartial = _fixtureSnapshot(fixture);
      expect(
        afterPartial.keys,
        unorderedEquals([...before.keys, baselinePath]),
      );
      expect(Map.of(afterPartial)..remove(baselinePath), before);
      expect(
        rangeSources(partial).first['sha256'],
        sha256.convert(base64.decode(afterPartial[baselinePath]!)).toString(),
      );

      requests.clear();
      final completed = await _mockedRangeCall(fixture, command, 0, requests, {
        targetUrl: (HttpStatus.ok, '### $target\n\n- Fixture update.\n'),
      });
      expect(requests, [targetUrl]);
      expect(completed['files'], [targetPath]);
      expect(sourceIdentities(completed), [
        source('flutter', baseline, 'loaded'),
        source('flutter', target, 'captured'),
        source('dart', baselineDart, 'loaded'),
        source('dart', targetDart, 'loaded'),
      ]);
      final afterCompleted = _fixtureSnapshot(fixture);
      expect(
        afterCompleted.keys,
        unorderedEquals([...afterPartial.keys, targetPath]),
      );
      expect(Map.of(afterCompleted)..remove(targetPath), afterPartial);

      requests.clear();
      final repeated = await _mockedRangeCall(
        fixture,
        command,
        0,
        requests,
        const {},
      );
      expect(requests, isEmpty);
      expect(repeated['files'], isEmpty);
      expect(repeated['sources'], [
        source('flutter', baseline, 'loaded'),
        source('flutter', target, 'loaded'),
        source('dart', baselineDart, 'loaded'),
        source('dart', targetDart, 'loaded'),
      ]);
      expect(_fixtureSnapshot(fixture), afterCompleted);

      final replay = await _offlineCall(fixture, [
        ...releases,
        ...endpoints,
        ...directory,
      ], 0);
      expect(replay['guidance_selection'], {
        'path': 'guidance',
        'status': 'available',
        'sources': repeated['sources'],
      });
    });
  });
}

Map<String, String> _captureBytes(String text) {
  final bytes = utf8.encode(text);
  return {
    'base64': base64.encode(bytes),
    'sha256': sha256.convert(bytes).toString(),
  };
}

Future<Map<String, dynamic>> _offlineCall(
  Directory fixture,
  List<String> command,
  int expected,
) async {
  final before = _fixtureSnapshot(fixture);
  final output = StringBuffer();
  final errors = StringBuffer();
  var httpRequested = false;
  final code = await HttpOverrides.runZoned(
    () => DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--json', '--offline', '--project', fixture.path, ...command]),
    createHttpClient: (_) {
      httpRequested = true;
      throw StateError('Unexpected HTTP client');
    },
  );
  expect(httpRequested, isFalse);
  expect(_fixtureSnapshot(fixture), before);
  expect(code, expected, reason: output.toString());
  expect(errors.toString(), isEmpty);
  return (jsonDecode(output.toString()) as Map<String, dynamic>)['data']
      as Map<String, dynamic>;
}

Map<String, String?> _fixtureSnapshot(Directory fixture) => {
  for (final entry in fixture.listSync(recursive: true, followLinks: false))
    p
        .relative(entry.path, from: fixture.path)
        .replaceAll(p.separator, '/'): switch (entry) {
      File() => base64.encode(entry.readAsBytesSync()),
      Link() => entry.targetSync(),
      _ => null,
    },
};

Future<Map<String, dynamic>> _mockedRangeCall(
  Directory fixture,
  List<String> command,
  int expected,
  List<Uri> requests,
  Map<Uri, (int, String)> responses, {
  void Function(Uri)? onRequest,
}) async {
  final output = StringBuffer();
  final errors = StringBuffer();
  final exitCode = await HttpOverrides.runZoned(
    () => DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--json', '--project', fixture.path, ...command]),
    createHttpClient: (_) => _RangeClient((uri) {
      requests.add(uri);
      onRequest?.call(uri);
      return responses[uri] ?? fail('Unexpected source request $uri');
    }),
  );
  expect(exitCode, expected, reason: output.toString());
  expect(errors.toString(), isEmpty);
  return (jsonDecode(output.toString()) as Map<String, dynamic>)['data']
      as Map<String, dynamic>;
}

final class _RangeClient implements HttpClient {
  _RangeClient(this.respond);

  final (int, String) Function(Uri) respond;

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    final (status, body) = respond(url);
    return _RangeRequest(_RangeResponse(status, utf8.encode(body)));
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _RangeRequest implements HttpClientRequest {
  _RangeRequest(this.response);

  final HttpClientResponse response;

  @override
  bool followRedirects = true;

  @override
  Future<HttpClientResponse> close() async => response;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _RangeResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _RangeResponse(this.statusCode, this.bytes);

  final List<int> bytes;

  @override
  final int statusCode;

  @override
  int get contentLength => bytes.length;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
