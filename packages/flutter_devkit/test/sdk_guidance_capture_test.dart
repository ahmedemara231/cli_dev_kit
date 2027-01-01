import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/android_release_guidance.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/cocoapods_release_guidance.dart';
import 'package:flutter_devkit/src/dart_release_inventory.dart';
import 'package:flutter_devkit/src/flutter_guidance_data.dart';
import 'package:flutter_devkit/src/flutter_migration_guidance.dart';
import 'package:flutter_devkit/src/linux_desktop_release_guidance.dart';
import 'package:flutter_devkit/src/maintenance.dart';
import 'package:flutter_devkit/src/package_release_guidance.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:flutter_devkit/src/sdk_guidance_capture.dart';
import 'package:flutter_devkit/src/sdk_release_guidance.dart';
import 'package:flutter_devkit/src/visual_studio_release_guidance.dart';
import 'package:flutter_devkit/src/xcode_release_guidance.dart';
import 'package:test/test.dart';

const _revision3502 = '7ba05ddf9b7af365a5d690bd7c42718d74a17a75';

const _nativeToolchainRevisions = {
  '3.47.7': 'abaf9c523780a608bd46686fd5e53740a07077f8',
  '3.47.8': '737ba8f885dc774b53b442759999a312c9461e4e',
  '3.47.9': 'c197ca5199e9ee5661e865596c9c07294dfab51c',
  '3.50.0': 'ab2912035e160d9cad6306df307576da6128ebdb',
  '3.50.1': 'ae9b586f34a8443573f82ef57c3bf914a908cbf7',
  '3.50.2': _revision3502,
};

const _appleToolchainSources = {
  'flutter-xcode': 'xcode.dart',
  'flutter-cocoapods': 'cocoapods.dart',
};

Uri _appleToolchainSource(String sdk, String revision) => Uri.https(
  'raw.githubusercontent.com',
  '/flutter/flutter/$revision/packages/flutter_tools/lib/src/macos/'
      '${_appleToolchainSources[sdk]}',
);

const _desktopToolchainSources = {
  'flutter-visual-studio': 'lib/src/windows/visual_studio.dart',
  'flutter-linux-desktop': 'templates/app/linux.tmpl/CMakeLists.txt.tmpl',
};

Uri _desktopToolchainSource(String sdk, String revision) => Uri.https(
  'raw.githubusercontent.com',
  '/flutter/flutter/$revision/packages/flutter_tools/'
      '${_desktopToolchainSources[sdk]}',
);

void main() {
  late Directory root;
  late Project project;

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-guidance-');
    project = Project.find(path: root.path);
  });
  tearDown(() => root.deleteSync(recursive: true));

  Map<String, String> source(Uri uri, String text) {
    final bytes = utf8.encode(text);
    return {
      'url': uri.toString(),
      'base64': base64.encode(bytes),
      'sha256': sha256.convert(bytes).toString(),
    };
  }

  Map<String, Object?> document(
    String sdk,
    String version,
    Map<String, String> releaseNotes, {
    Map<String, String>? metadata,
  }) => {
    'schema_version': 1,
    'kind': 'sdk_release_guidance',
    'sdk': sdk,
    'version': version,
    'retrieved_at': '2026-12-01T17:00:00.000Z',
    'release_notes': releaseNotes,
    if (metadata != null) 'metadata': metadata,
  };

  void write(Map<String, Object?> cache) =>
      File(project.resolve('guidance.json'))
          .writeAsStringSync(jsonEncode(cache));

  test('replays Flutter notes and preserves the exact-version section gap', () {
    const flutterVersion = '3.44.0';
    final uri = SdkGuidanceCapture.initialSource('flutter', flutterVersion);
    expect(
      uri.toString(),
      'https://docs.flutter.dev/release/release-notes/release-notes-3.44.0.md',
    );
    final notes = source(uri, '# Flutter 3.44.0 release notes\n\n## Changes\n');
    write(document('flutter', flutterVersion, notes));
    final loaded = SdkGuidanceCapture.load(project, 'guidance.json');
    expect(loaded.sdk, 'flutter');
    expect(loaded.version, flutterVersion);
    expect(loaded.report['status'], 'version_section_available');
    expect(loaded.report['path'], 'guidance.json');
    expect(loaded.report['retrieved_at'], '2026-12-01T17:00:00.000Z');
    expect((loaded.report['release_notes'] as Map)['sha256'], notes['sha256']);

    write(
      document(
        'flutter',
        flutterVersion,
        source(uri, '# Flutter 3.44.1 release notes\n'),
      ),
    );
    expect(
      SdkGuidanceCapture.load(project, 'guidance.json').report['status'],
      'version_section_unavailable',
    );
    write(document('flutter', flutterVersion, {...notes, 'sha256': '0' * 64}));
    expect(
      () => SdkGuidanceCapture.load(project, 'guidance.json'),
      throwsFormatException,
    );
  });

  test('binds Dart notes to validated exact VERSION bytes and revision', () {
    const version = '3.14.0';
    const revision = 'fa8c1270c374c1346931583a17c3b7f278d3822d';
    final metadata = source(
      SdkGuidanceCapture.initialSource('dart', version),
      jsonEncode({
        'version': version,
        'revision': revision,
        'date': '2026-11-04',
      }),
    );
    final notes = source(
      Uri.parse(
        'https://raw.githubusercontent.com/dart-lang/sdk/$revision/CHANGELOG.md',
      ),
      '## 3.14.0\n\n- **Breaking change:** Example is gone.\n',
    );
    write(document('dart', version, notes, metadata: metadata));
    final report = SdkGuidanceCapture.load(project, 'guidance.json').report;
    final stable = report['stable_release'] as Map;
    expect(stable['revision'], revision);
    expect(stable['released_on'], '2026-11-04');
    expect(stable['sha256'], metadata['sha256']);

    write(
      document('dart', version, {
        ...notes,
        'url': 'https://example.invalid',
      }, metadata: metadata),
    );
    expect(
      () => SdkGuidanceCapture.load(project, 'guidance.json'),
      throwsFormatException,
    );
    expect(
      () => SdkGuidanceCapture.load(project, '../guidance.json'),
      throwsFormatException,
    );
  });

  test(
    'CLI previews exact sources offline and refuses implicit acquisition',
    () async {
      Future<(int, Map<String, dynamic>)> run(List<String> command) async {
        final output = StringBuffer();
        final code = await DevKitCli(
          stdout: output,
          stderr: StringBuffer(),
        ).run(['--project', root.path, '--json', '--offline', ...command]);
        return (code, jsonDecode(output.toString()) as Map<String, dynamic>);
      }

      const command = [
        'upgrade',
        'fetch-guidance',
        'dart',
        '3.14.0',
        'guidance.json',
      ];
      final (previewCode, preview) = await run([...command, '--dry-run']);
      expect(previewCode, 0);
      expect(
        (preview['data'] as Map)['official_url'],
        SdkGuidanceCapture.initialSource('dart', '3.14.0').toString(),
      );
      expect((await run(command)).$1, 5);
      final native = [...command]
        ..replaceRange(2, 4, ['flutter-android', '3.50.1']);
      for (final version in ['3.50.1', '3.50.2']) {
        native[3] = version;
        final (nativeCode, nativePreview) = await run([...native, '--dry-run']);
        expect(nativeCode, 0);
        expect(
          (nativePreview['data'] as Map)['official_url'],
          AndroidReleaseGuidance.forVersion(version)!.uri.toString(),
        );
        expect((await run(native)).$1, 5);
      }
      native[3] = '3.50.3';
      expect((await run([...native, '--dry-run'])).$1, 2);
      final package = [...command]
        ..replaceRange(2, 4, ['package:material_ui', '1.1.0']);
      final (packageCode, packagePreview) = await run([
        ...package,
        '--dry-run',
      ]);
      expect(packageCode, 0);
      expect(
        (packagePreview['data'] as Map)['official_url'],
        PackageReleaseGuidance.forVersion(
          'material_ui',
          '1.1.0',
        )!.uri.toString(),
      );
      expect((await run(package)).$1, 5);
      package[3] = '1.0.1';
      expect((await run([...package, '--dry-run'])).$1, 2);
      expect(
        (await run([
          'upgrade',
          'fetch-guidance',
          'flutter',
          '3.14',
          'out.json',
        ])).$1,
        2,
      );
      expect(
        (await run(['upgrade', 'flutter', '--guidance', 'guidance.json'])).$1,
        2,
      );
      expect(root.listSync(), isEmpty);
    },
  );

  test('Android replay requires the independently pinned source digest', () {
    const version = '3.50.1';
    final uri = SdkGuidanceCapture.initialSource('flutter-android', version);
    final record = document('flutter-android', version, {});
    record['native_policy'] = source(
      uri,
      'A different policy with its own digest.',
    );
    record.remove('release_notes');
    write(record);
    expect(
      () => SdkGuidanceCapture.load(project, 'guidance.json'),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('differs from the reviewed revision'),
        ),
      ),
    );
  });

  test(
    'Android Java and Kotlin policy matches six pinned Flutter checkers',
    () {
      const digest347 =
          '573148ac80642432e1c84a7874efdea6a827fcaa8dd34de01e61ab4a6be309ef';
      const digests = {
        '3.47.7': digest347,
        '3.47.8': digest347,
        '3.47.9': digest347,
        '3.50.0':
            'c5c93a43f7ae5bc21226d782267cabeb20eb60bc921d8c9da5de45e13fce0226',
        '3.50.1':
            'b70917a9f8446200b341f3cb5da043532ac53ea5a8e7ec4e1abed47ce8972fde',
        '3.50.2':
            'b70917a9f8446200b341f3cb5da043532ac53ea5a8e7ec4e1abed47ce8972fde',
      };
      for (final entry in _nativeToolchainRevisions.entries) {
        final policy = AndroidReleaseGuidance.forVersion(entry.key)!;
        expect(policy.revision, entry.value, reason: entry.key);
        expect(policy.sha256, digests[entry.key], reason: entry.key);
        final report = policy.report();
        expect(report['runtime_status'], 'pending', reason: entry.key);
        final checks = (report['checks'] as List).cast<Map>();
        expect(checks.map((check) => check['id']), [
          'gradle',
          'agp',
          'java',
          'kgp',
        ]);
        final recent = entry.key.startsWith('3.50.');
        expect(checks.skip(2), [
          {
            'id': 'java',
            'enforced_minimum': '17',
            'warning_threshold': '17',
            'observed_at': 'gradle_jvm',
          },
          {
            'id': 'kgp',
            'enforced_minimum': recent ? '2.4.10' : '2.2.20',
            'warning_threshold': recent ? '2.4.20' : '2.3.20',
            'applicability': recent
                ? 'when_detected_and_agp_built_in_kotlin_inactive'
                : 'when_detected',
          },
        ], reason: entry.key);
      }
    },
  );

  test(
    'Apple toolchain previews select exact official sources without using HTTP',
    () async {
      Future<(int, Map<String, dynamic>)> run(
        String sdk,
        String version,
        bool dryRun,
      ) async {
        final output = StringBuffer();
        final code = await DevKitCli(stdout: output, stderr: StringBuffer())
            .run([
              '--project',
              root.path,
              '--json',
              '--offline',
              'upgrade',
              'fetch-guidance',
              sdk,
              version,
              'guidance.json',
              if (dryRun) '--dry-run',
            ]);
        return (code, jsonDecode(output.toString()) as Map<String, dynamic>);
      }

      await HttpOverrides.runZoned(() async {
        for (final sdk in _appleToolchainSources.keys) {
          for (final entry in _nativeToolchainRevisions.entries) {
            final (code, preview) = await run(sdk, entry.key, true);
            expect(code, 0, reason: '$sdk ${entry.key}: $preview');
            expect(preview['data'], {
              'sdk': sdk,
              'version': entry.key,
              'official_url': _appleToolchainSource(
                sdk,
                entry.value,
              ).toString(),
              'dry_run': true,
              'files': ['guidance.json'],
            });
          }
          expect((await run(sdk, '3.50.3', true)).$1, 2);
          final (code, refused) = await run(sdk, '3.50.1', false);
          expect(code, 5);
          expect(refused['status'], 'unavailable');
          expect(refused['message'], contains('requires network access'));
        }
      }, createHttpClient: (_) => throw StateError('Unexpected HTTP client'));
      expect(root.listSync(), isEmpty);
    },
  );

  test('Apple replay refuses a self-consistent cache of unreviewed bytes', () {
    const version = '3.50.1';
    for (final sdk in _appleToolchainSources.keys) {
      final record = document(sdk, version, {})..remove('release_notes');
      record['native_policy'] = source(
        _appleToolchainSource(sdk, _nativeToolchainRevisions[version]!),
        'An unreviewed Apple toolchain policy with a self-consistent digest.',
      );
      write(record);
      expect(
        () => SdkGuidanceCapture.load(project, 'guidance.json'),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('differs from the reviewed revision'),
          ),
        ),
        reason: sdk,
      );
    }
  });

  test(
    'reviewed Xcode thresholds retain independent pins and pending runtime',
    () {
      const digest347 =
          'cc2ff95267a71c4552bf71ae7e94f021fe848e4ad0ea5164ae675dd48f285070';
      const digest350 =
          '28fc9a6b5882e48a104e05e3861e27d8d1ce465513ad7852d9400e86d5e28ee4';
      for (final entry in _nativeToolchainRevisions.entries) {
        final policy = XcodeReleaseGuidance.forVersion(entry.key)!;
        expect(policy.revision, entry.value, reason: entry.key);
        expect(
          policy.sha256,
          entry.key.startsWith('3.47.') ? digest347 : digest350,
          reason: entry.key,
        );
        expect(policy.report(), containsPair('platforms', ['ios', 'macos']));
        expect(policy.report(), containsPair('runtime_status', 'pending'));
        expect(policy.report(), containsPair('classification', 'toolchain'));
        expect(policy.report()['checks'], [
          {
            'id': 'xcode',
            'enforced_minimum': '15',
            'recommended_version': '16',
          },
        ]);
      }
    },
  );

  test('CocoaPods pins and thresholds leave project applicability pending', () {
    const digest347 =
        'a5f3df4e62e4f04e70bc638b22f3057534c3910c6d56033bf9708270ef314d36';
    const digest350 =
        '6f729ca9aff76a02a7e52361ccc219bebb3404f5a46f14c6232eb0c799f3348e';
    for (final entry in _nativeToolchainRevisions.entries) {
      final policy = CocoaPodsReleaseGuidance.forVersion(entry.key)!;
      expect(policy.revision, entry.value, reason: entry.key);
      expect(
        policy.sha256,
        entry.key.startsWith('3.47.') ? digest347 : digest350,
        reason: entry.key,
      );
      final report = policy.report();
      expect(report, containsPair('platforms', ['ios', 'macos']));
      expect(report, containsPair('project_applicability', 'unverified'));
      expect(report, containsPair('runtime_status', 'pending'));
      expect(report['checks'], [
        {
          'id': 'cocoapods',
          'enforced_minimum': '1.10.0',
          'recommended_version': '1.16.2',
        },
      ]);
    }
  });

  test('reviews exact Visual Studio policies for six Flutter revisions', () {
    const sdk = 'flutter-visual-studio';
    const digest347 =
        '2edeca77dc9bace3712d03acb6fde98d2d3c5473df1f9d1e8d2b86fc2fdabad1';
    const digest350 =
        '96f73cbe29d791e3b7265305eff50c3cdada08784d7dd3f215c06eeb5a3b67f3';
    for (final entry in _nativeToolchainRevisions.entries) {
      final policy = VisualStudioReleaseGuidance.forVersion(entry.key)!;
      expect(policy.revision, entry.value, reason: entry.key);
      expect(
        policy.sha256,
        entry.key.startsWith('3.47.') ? digest347 : digest350,
        reason: entry.key,
      );
      final uri = _desktopToolchainSource(sdk, entry.value);
      expect(policy.uri, uri, reason: entry.key);
      expect(SdkGuidanceCapture.initialSource(sdk, entry.key), uri);
      final report = policy.report();
      expect(report, containsPair('platforms', ['windows']));
      expect(report, containsPair('flutter_version', entry.key));
      expect(report, containsPair('classification', 'toolchain'));
      expect(report, containsPair('runtime_status', 'pending'));
      expect(report['checks'], [
        {
          'id': 'visual_studio',
          'enforced_minimum_major': 16,
          'accepted_workloads': [
            'Microsoft.VisualStudio.Workload.NativeDesktop',
            'Microsoft.VisualStudio.Workload.VCTools',
          ],
          'required_components': [
            'Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
            'Microsoft.VisualStudio.Component.VC.CMake.Project',
          ],
          'cmake_generators': {
            '17': 'Visual Studio 17 2022',
            '18': 'Visual Studio 18 2026',
            'fallback': 'Visual Studio 16 2019',
          },
        },
        {'id': 'windows_sdk', 'detection': 'highest_installed_windows_10_sdk'},
      ]);
    }
    expect(VisualStudioReleaseGuidance.forVersion('3.50.3'), isNull);
    expect(
      () => SdkGuidanceCapture.initialSource(sdk, '3.50.3'),
      throwsFormatException,
    );
  });

  test('Linux desktop policy comes from six exact stock app templates', () {
    const sdk = 'flutter-linux-desktop';
    const digest347 =
        'ea80f743a28319b4e2b1085f07fedc696bf47398239a6707d6f1ba8aed8d2309';
    const digest350 =
        'fcb080b97e29179ba6b5a2149bad4e0fb1e7a4a618372597e69290683a8d1a71';
    for (final entry in _nativeToolchainRevisions.entries) {
      final policy = LinuxDesktopReleaseGuidance.forVersion(entry.key)!;
      final uri = _desktopToolchainSource(sdk, entry.value);
      expect(policy.version, entry.key);
      expect(policy.revision, entry.value, reason: entry.key);
      expect(policy.uri, uri);
      expect(SdkGuidanceCapture.initialSource(sdk, entry.key), uri);
      expect(
        policy.sha256,
        entry.key.startsWith('3.47.') ? digest347 : digest350,
        reason: entry.key,
      );
      final report = policy.report();
      expect(report, containsPair('platforms', ['linux']));
      expect(report, containsPair('flutter_version', entry.key));
      expect(report, containsPair('classification', 'toolchain'));
      expect(report, containsPair('runtime_status', 'pending'));
      expect(report, containsPair('scope', 'stock_app_template'));
      expect(report['checks'], [
        {'id': 'cmake', 'minimum_version': '3.13'},
        {'id': 'cxx', 'standard': 14},
        {'id': 'gtk', 'pkg_config_module': 'gtk+-3.0'},
      ]);
    }
    expect(LinuxDesktopReleaseGuidance.forVersion('3.50.3'), isNull);
    expect(
      () => SdkGuidanceCapture.initialSource(sdk, '3.50.3'),
      throwsFormatException,
    );
  });

  test('desktop guidance CLI previews offline and never acquires', () async {
    Future<(int, Map<String, dynamic>)> run(String sdk, bool dryRun) async {
      final output = StringBuffer();
      final code = await DevKitCli(stdout: output, stderr: StringBuffer()).run([
        '--project',
        root.path,
        '--json',
        '--offline',
        'upgrade',
        'fetch-guidance',
        sdk,
        '3.50.1',
        'guidance.json',
        if (dryRun) '--dry-run',
      ]);
      return (code, jsonDecode(output.toString()) as Map<String, dynamic>);
    }

    await HttpOverrides.runZoned(() async {
      for (final sdk in _desktopToolchainSources.keys) {
        final (code, preview) = await run(sdk, true);
        expect(code, 0, reason: sdk);
        expect(preview['data'], {
          'sdk': sdk,
          'version': '3.50.1',
          'official_url': _desktopToolchainSource(
            sdk,
            _nativeToolchainRevisions['3.50.1']!,
          ).toString(),
          'dry_run': true,
          'files': ['guidance.json'],
        });
        final (refusedCode, refused) = await run(sdk, false);
        expect(refusedCode, 5, reason: sdk);
        expect(refused['status'], 'unavailable');
      }
    }, createHttpClient: (_) => throw StateError('Unexpected HTTP client'));
    expect(root.listSync(), isEmpty);
  });

  test(
    'desktop guidance replay refuses missing, repinned, and altered evidence',
    () {
      const version = '3.50.1';
      SdkGuidanceCapture load() =>
          SdkGuidanceCapture.load(project, 'guidance.json');
      for (final sdk in _desktopToolchainSources.keys) {
        final record = document(sdk, version, {})..remove('release_notes');
        write(record);
        expect(load, throwsFormatException, reason: sdk);

        final differentRevision = _desktopToolchainSource(
          sdk,
          _nativeToolchainRevisions['3.50.0']!,
        );
        write({
          ...record,
          'native_policy': source(
            differentRevision,
            'Unreviewed native policy.',
          ),
        });
        expect(load, throwsFormatException, reason: sdk);

        final correctRevision = _desktopToolchainSource(
          sdk,
          _nativeToolchainRevisions[version]!,
        );
        write({
          ...record,
          'native_policy': source(correctRevision, 'Unreviewed native policy.'),
        });
        expect(
          load,
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              contains('differs from the reviewed revision'),
            ),
          ),
          reason: sdk,
        );
      }
    },
  );

  test(
    'requires the 3.50.2 policy URL when the reviewed digests match 3.50.1',
    () {
      const baseline = '3.50.1';
      const target = '3.50.2';
      const digests = {
        'flutter-android':
            'b70917a9f8446200b341f3cb5da043532ac53ea5a8e7ec4e1abed47ce8972fde',
        'flutter-xcode':
            '28fc9a6b5882e48a104e05e3861e27d8d1ce465513ad7852d9400e86d5e28ee4',
        'flutter-cocoapods':
            '6f729ca9aff76a02a7e52361ccc219bebb3404f5a46f14c6232eb0c799f3348e',
        'flutter-visual-studio':
            '96f73cbe29d791e3b7265305eff50c3cdada08784d7dd3f215c06eeb5a3b67f3',
        'flutter-linux-desktop':
            'fcb080b97e29179ba6b5a2149bad4e0fb1e7a4a618372597e69290683a8d1a71',
      };
      SdkGuidanceCapture load() =>
          SdkGuidanceCapture.load(project, 'guidance.json');
      for (final MapEntry(key: sdk, value: reviewedDigest) in digests.entries) {
        final baselineUri = SdkGuidanceCapture.initialSource(sdk, baseline);
        final targetUri = SdkGuidanceCapture.initialSource(sdk, target);
        expect(targetUri, isNot(baselineUri), reason: sdk);
        expect(
          targetUri.toString(),
          baselineUri.toString().replaceFirst(
            _nativeToolchainRevisions[baseline]!,
            _revision3502,
          ),
          reason: sdk,
        );
        final record = document(sdk, target, {})..remove('release_notes');
        final fixture = source(baselineUri, 'Synthetic policy payload.');

        // The self-consistent fixture reaches the reviewed-byte check only
        // with the exact URL. A different URL fails at the cache boundary.
        for (final (url, digest, message) in [
          (
            baselineUri,
            fixture['sha256']!,
            'Invalid SDK release guidance cache.',
          ),
          (baselineUri, reviewedDigest, 'Invalid SDK release guidance cache.'),
          (targetUri, fixture['sha256']!, 'differs from the reviewed revision'),
        ]) {
          write({
            ...record,
            'native_policy': {
              ...fixture,
              'url': url.toString(),
              'sha256': digest,
            },
          });
          expect(
            load,
            throwsA(
              isA<FormatException>().having(
                (error) => error.message,
                'message',
                contains(message),
              ),
            ),
            reason: '$sdk $url',
          );
        }
      }
    },
  );

  test(
    'desktop platform alone does not imply verified toolchain guidance',
    () async {
      const version = '3.50.1';
      final revision = _nativeToolchainRevisions[version]!;
      File(project.resolve('archive.json')).writeAsStringSync(
        jsonEncode({
          'base_url':
              'https://storage.googleapis.com/flutter_infra_release/releases',
          'current_release': {'stable': revision},
          'releases': [
            {
              'hash': revision,
              'channel': 'stable',
              'version': version,
              'release_date': '2026-11-20T00:00:00.000Z',
              'archive': 'stable/linux/flutter_linux_$version-stable.tar.xz',
              'sha256': 'a' * 64,
              'dart_sdk_arch': 'x64',
            },
          ],
        }),
      );
      final service = MaintenanceService(project, sdkEnvironment: const {});
      Future<Map?> plan() async {
        final result = await service.upgradePlan(
          mode: 'safe',
          target: version,
          releaseArchive: 'archive.json',
          releaseBaseline: version,
        );
        expect(result['migration_assessments'], isNull);
        final platforms = result['platforms'] as List;
        return platforms.isEmpty ? null : platforms.single as Map;
      }

      expect(await plan(), isNull);
      final target = Directory(project.resolve('alternate'))..createSync();
      for (final platform in ['windows', 'linux']) {
        final path = project.resolve(platform);
        Directory(path).createSync();
        expect(await plan(), containsPair('platform', platform));
        Directory(path).deleteSync();
        if (!Platform.isWindows) {
          Link(path).createSync(target.path);
          expect(await plan(), containsPair('status', 'path_unverified'));
          Link(path).deleteSync();
        }
      }
    },
  );

  test('published package guidance cannot reuse a different changelog', () {
    const sdk = 'package:material_ui';
    const version = '1.0.0';
    final uri = SdkGuidanceCapture.initialSource(sdk, version);
    final record = document(sdk, version, {});
    record['package_changelog'] = source(uri, '## 1.0.0\nCounterfeit');
    record.remove('release_notes');
    write(record);
    expect(
      () => SdkGuidanceCapture.load(project, 'guidance.json'),
      throwsFormatException,
    );
  });

  group('exact pub.dev package version metadata', () {
    const package = 'fixture_package';
    const sdk = 'pub-package:$package';
    const version = '1.2.3-alpha.1+2';
    const publishedAt = '2026-11-30T01:02:03.456Z';
    const rawMarker = 'internal-fixture-detail';
    final uri = Uri.parse('https://pub.dev/api/packages/$package');
    final archiveSha256 = 'a' * 64;

    Map<String, Object?> packageVersion(String exactVersion) => {
      'version': exactVersion,
      'pubspec': {
        'name': package,
        'version': exactVersion,
        'description': rawMarker,
      },
      'archive_url':
          'https://pub.dev/api/archives/$package-${Uri.encodeComponent(exactVersion)}.tar.gz',
      'archive_sha256': archiveSha256,
      'published': publishedAt,
    };

    Map<String, Object?> listing(List<Map<String, Object?>> versions) => {
      'name': package,
      'latest': {'version': '2.0.0', 'advisory': rawMarker},
      'versions': versions,
      'metadata_injection': {
        'compatibility_status': 'verified',
        'detail': rawMarker,
      },
    };

    Map<String, String> writeRecord(
      Map<String, Object?> metadata, {
      Uri? sourceUri,
      String? recordDigest,
    }) {
      final raw = source(sourceUri ?? uri, jsonEncode(metadata));
      write(
        document(sdk, version, {})
          ..remove('release_notes')
          ..['pub_version_metadata'] = {
            ...raw,
            if (recordDigest != null) 'sha256': recordDigest,
          },
      );
      return raw;
    }

    SdkGuidanceCapture load() =>
        SdkGuidanceCapture.load(project, 'guidance.json');

    test(
      'previews the official package listing without offline HTTP access',
      () async {
        Future<(int, Map<String, dynamic>)> run(bool dryRun) async {
          final stdout = StringBuffer();
          final code = await DevKitCli(stdout: stdout, stderr: StringBuffer())
              .run([
                '--project',
                root.path,
                '--json',
                '--offline',
                'upgrade',
                'fetch-guidance',
                sdk,
                version,
                'guidance.json',
                if (dryRun) '--dry-run',
              ]);
          return (code, jsonDecode(stdout.toString()) as Map<String, dynamic>);
        }

        expect(SdkGuidanceCapture.initialSource(sdk, version), uri);
        expect(
          SdkGuidanceCapture.initialSource(
            'pub-package:FixturePackage',
            version,
          ),
          Uri.parse('https://pub.dev/api/packages/FixturePackage'),
        );
        for (final (kind, exact) in [
          ('pub-package:', version),
          ('pub-package:../$package', version),
          ('pub-package:1$package', version),
          ('pub-package:${'x' * 65}', version),
          (sdk, '^$version'),
          (sdk, '1.2.3?query'),
          (sdk, '1.2.3+${'x' * 64}'),
          (sdk, 'latest'),
        ]) {
          expect(
            () => SdkGuidanceCapture.initialSource(kind, exact),
            throwsFormatException,
          );
        }

        await HttpOverrides.runZoned(() async {
          final (code, preview) = await run(true);
          expect(code, 0);
          expect(preview['data'], {
            'sdk': sdk,
            'version': version,
            'official_url': uri.toString(),
            'dry_run': true,
            'files': ['guidance.json'],
          });
          expect((await run(false)).$1, 5);
        }, createHttpClient: (_) => throw StateError('Unexpected HTTP client'));
        expect(root.listSync(), isEmpty);
      },
    );

    test(
      'replays only the selected release and reports evidence boundaries',
      () {
        final selected = packageVersion(version);
        final raw = writeRecord(listing([packageVersion('2.0.0'), selected]));
        final capture = load();
        final report = capture.report;
        expect(report, containsPair('path', 'guidance.json'));
        expect(report, containsPair('registry', 'pub.dev'));
        expect(report, containsPair('package', package));
        expect(report, containsPair('version', version));
        expect(report, containsPair('status', 'metadata_available'));
        expect(report, containsPair('authenticity', 'recorded_local_cache'));
        expect(
          report,
          containsPair('retrieved_at', '2026-12-01T17:00:00.000Z'),
        );
        expect(report, containsPair('published_at', publishedAt));
        expect(report['source'], {
          'url': uri.toString(),
          'sha256': raw['sha256'],
        });
        expect(report['archive'], {
          'url': selected['archive_url'],
          'sha256': archiveSha256,
          'status': 'pending',
        });
        expect(report['changelog_status'], 'pending');
        expect(report['compatibility_status'], 'pending');
        expect(report['project_applicability'], 'unverified');
        expect(report['retraction_status'], 'not_retracted');
        expect(jsonEncode(report), isNot(contains(rawMarker)));

        const release = (
          version: '3.50.1',
          rangeRole: 'target',
          bundledDart: {'3.14.0'},
          revisions: <String>{},
        );
        expect(
          sdkReleaseGuidance([release])
              .containsKey('selected_pub_package_versions'),
          isFalse,
        );
        final guidance = sdkReleaseGuidance([release], captures: [capture]);
        expect(guidance['selected_pub_package_versions'], [report]);
        expect(guidance['unused_captures'], isNull);
        for (final (flag, status) in [
          (false, 'not_retracted'),
          (true, 'retracted'),
        ]) {
          writeRecord(
            listing([
              {...selected, 'retracted': flag},
            ]),
          );
          expect(load().report['retraction_status'], status);
        }
      },
    );

    test('preserves absent and null optional metadata as unknown', () {
      final withoutOptional = packageVersion(version)
        ..remove('archive_sha256')
        ..remove('published');
      for (final release in [
        withoutOptional,
        {
          ...withoutOptional,
          'archive_sha256': null,
          'published': null,
          'retracted': null,
        },
      ]) {
        writeRecord(listing([release]));
        final report = load().report;
        expect(report.containsKey('published_at'), isFalse);
        expect(report['retraction_status'], 'not_retracted');
        expect(report['archive'], {
          'url': release['archive_url'],
          'status': 'digest_unavailable',
        });
      }
    });

    test('rejects invalid exact identity and metadata without disclosure', () {
      final selected = packageVersion(version);
      final canonical = listing([selected]);
      final failure = throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          isNot(contains(rawMarker)),
        ),
      );
      for (final record in [
        {...canonical, 'name': rawMarker},
        listing([packageVersion('2.0.0')]),
        listing([selected, selected]),
        listing([
          {
            ...selected,
            'pubspec': {'name': rawMarker, 'version': version},
          },
        ]),
        listing([
          {
            ...selected,
            'pubspec': {'name': package, 'version': '2.0.0'},
          },
        ]),
        listing([
          {...selected, 'archive_url': 'https://example.invalid/$rawMarker'},
        ]),
        listing([
          {
            ...selected,
            'archive_url':
                'https://pub.dev/api/archives/$package-$version.tar.gz',
          },
        ]),
        listing([
          {
            ...selected,
            'archive_url': '${selected['archive_url']}?marker=$rawMarker',
          },
        ]),
        listing([
          {...selected, 'archive_sha256': 'A' * 64},
        ]),
        listing([
          {...selected, 'published': rawMarker},
        ]),
        listing([
          {...selected, 'published': '2026-02-30T01:02:03.456Z'},
        ]),
        listing([
          {...selected, 'published': '2026-11-30T01:02:03.456+01:00'},
        ]),
        listing([
          {...selected, 'retracted': rawMarker},
        ]),
      ]) {
        writeRecord(record);
        expect(load, failure);
      }
      writeRecord(
        canonical,
        sourceUri: Uri.parse('https://example.invalid/$rawMarker'),
      );
      expect(load, failure);
      writeRecord(canonical, recordDigest: '0' * 64);
      expect(load, failure);
      writeRecord({
        ...canonical,
        'large_ignored_field': 'x' * (2 * 1024 * 1024),
      });
      expect(load, failure);
    });
  });

  test(
    'uses a fixed official breaking index and keeps package scope distinct',
    () {
      const kind = 'flutter-breaking-index';
      const date = FlutterMigrationGuidance.indexSnapshot;
      final index = FlutterMigrationGuidance.forSource(kind, date)!;
      expect(SdkGuidanceCapture.initialSource(kind, date), index.uri);
      final series = index.report()['series'] as Map;
      final entries = (series['3.50'] as Map)['entries'] as List;
      expect(
        entries.where((entry) => entry['scope'] == 'flutter_series'),
        hasLength(6),
      );
      expect(
        entries.singleWhere((entry) => entry['scope'] == 'package_release'),
        containsPair('package_version', '1.8.0'),
      );
      expect(
        () => SdkGuidanceCapture.initialSource(kind, '2026-12-01'),
        throwsFormatException,
      );

      final record = document(kind, date, {});
      record['breaking_change_source'] = source(
        index.uri,
        'A different index with a self-consistent digest.',
      );
      record.remove('release_notes');
      write(record);
      expect(
        () => SdkGuidanceCapture.load(project, 'guidance.json'),
        throwsFormatException,
      );
    },
  );

  test('expects only linked SDK guides for the exact reviewed release', () {
    const version = '3.50.0';
    final slugs = FlutterMigrationGuidance.guideSlugs(version).toList();
    expect(slugs, hasLength(6));
    for (final slug in slugs) {
      final uri = SdkGuidanceCapture.initialSource(
        'flutter-guide:$slug',
        version,
      );
      expect(uri.path, endsWith('/breaking-changes/$slug.md'));
    }
    expect(
      () => SdkGuidanceCapture.initialSource(
        'flutter-guide:${slugs.first}',
        '3.50.1',
      ),
      throwsFormatException,
    );
    expect(
      () => SdkGuidanceCapture.initialSource(
        'flutter-guide:dropdownbuttonformfield-enabled-parameter',
        version,
      ),
      throwsFormatException,
    );
    final report = sdkReleaseGuidance([
      (
        version: version,
        rangeRole: 'target',
        bundledDart: {'3.14.0'},
        revisions: <String>{},
      ),
    ]);
    final migration = report['flutter_migration_range'] as Map;
    final row = (migration['releases'] as List).single as Map;
    expect(row['linked_guides_status'], 'incomplete');
    expect(
      (row['linked_guides'] as List).map((guide) => guide['status']),
      everyElement('not_captured'),
    );
  });

  test('supplemental hotfix guidance requires the reviewed exact version and bytes', () {
    const sdk = 'flutter-supplement';
    const version = '3.47.8';
    final uri = SdkGuidanceCapture.initialSource(sdk, version);
    expect(
      uri.path,
      '/flutter/flutter/c197ca5199e9ee5661e865596c9c07294dfab51c/CHANGELOG.md',
    );
    expect(
      () => SdkGuidanceCapture.initialSource(sdk, '3.47.9'),
      throwsFormatException,
    );
    final record = document(sdk, version, {});
    record['supplemental_release_notes'] = source(
      uri,
      '### 3.47.8\n- Incorrect source copy.',
    );
    record.remove('release_notes');
    write(record);
    expect(
      () => SdkGuidanceCapture.load(project, 'guidance.json'),
      throwsFormatException,
    );
  });

  test('patch line review requires the exact captured source bytes', () {
    const releases = [
      (
        version: '3.47.8',
        rangeRole: 'baseline',
        bundledDart: {'3.13.6'},
        revisions: <String>{},
      ),
      (
        version: '3.50.1',
        rangeRole: 'target',
        bundledDart: {'3.14.0'},
        revisions: <String>{},
      ),
    ];

    Map review(Map report, String version) {
      final row = (report['flutter'] as List).cast<Map>().singleWhere(
        (row) => row['version'] == version,
      );
      return row['source_review'] as Map;
    }

    void expectNoPatchLineCoverage(Map review, String status) {
      expect(
        review['patch_line_review'],
        allOf(
          containsPair('status', status),
          containsPair('findings', isEmpty),
          containsPair('structural_lines', isEmpty),
        ),
      );
    }

    final uncaptured = sdkReleaseGuidance(releases);
    expectNoPatchLineCoverage(
      review(uncaptured, '3.50.1'),
      'source_unavailable',
    );

    SdkGuidanceCapture capture(String version, String notes) {
      final uri = SdkGuidanceCapture.initialSource('flutter', version);
      write(document('flutter', version, source(uri, notes)));
      return SdkGuidanceCapture.load(project, 'guidance.json');
    }

    final missingHotfix = capture('3.47.8', '### 3.47.7\n- Earlier patch.');
    const syntheticNotes =
        '# Flutter changelog\n\n'
        '### 3.50.1\n- First synthetic line.\n\n- Second synthetic line.\n'
        '### 3.50.0\n- Earlier release.';
    final substitutedTag = capture('3.50.1', syntheticNotes);
    final report = sdkReleaseGuidance(
      releases,
      captures: [missingHotfix, substitutedTag],
    );

    final hotfixReview = review(report, '3.47.8');
    expect(hotfixReview['capture_status'], 'version_section_unavailable');
    expect(hotfixReview['exact_section_origin'], 'unavailable');
    expectNoPatchLineCoverage(hotfixReview, 'source_unavailable');
    expect(
      report['exact_sdk_sources'],
      allOf(
        containsPair('flutter_without_exact_sections', ['3.47.8']),
        containsPair('flutter_with_supplemental_sections', isEmpty),
      ),
    );

    final tagReview = review(report, '3.50.1');
    expect(tagReview['capture_status'], 'version_section_available');
    expect(tagReview['exact_section_origin'], 'primary');
    expect(tagReview['unclassified_content_observed'], isTrue);
    expectNoPatchLineCoverage(tagReview, 'source_mismatch');
    expect(tagReview['unclassified_source'], {
      'url': SdkGuidanceCapture.initialSource('flutter', '3.50.1').toString(),
      'sha256': sha256.convert(utf8.encode(syntheticNotes)).toString(),
      'section_line': 3,
      'line_ranges': [
        {'start': 4, 'end': 4},
        {'start': 6, 'end': 6},
      ],
    });
  });

  test(
    'same-position Flutter hotfix headings still require the reviewed digest',
    () {
      for (final version in ['3.47.7', '3.47.9']) {
        final notes = [
          ...List.filled(34, ''),
          '### $version',
          '- Unreviewed content at an expected line.',
        ].join('\n');
        final uri = SdkGuidanceCapture.initialSource('flutter', version);
        final record = source(uri, notes);
        write(document('flutter', version, record));
        final capture = SdkGuidanceCapture.load(project, 'guidance.json');
        final report = sdkReleaseGuidance(
          [
            (
              version: version,
              rangeRole: 'target',
              bundledDart: {'3.13.7'},
              revisions: <String>{},
            ),
          ],
          captures: [capture],
        );
        final row = (report['flutter'] as List).single as Map;
        final review = row['source_review'] as Map;
        expect(review['exact_section_origin'], 'primary');
        expect(review['unclassified_source'], containsPair('section_line', 35));
        expect(review['patch_line_review'], {
          'status': 'source_mismatch',
          'source': {'url': uri.toString(), 'sha256': record['sha256']},
          'findings': isEmpty,
          'structural_lines': isEmpty,
          'remaining_unclassified_lines': 1,
        });
      }
    },
  );

  test('Flutter minor line review requires the reviewed release-note digest', () {
    const version = '3.50.0';
    const releases = [
      (
        version: version,
        rangeRole: 'target',
        bundledDart: {'3.14.0'},
        revisions: <String>{},
      ),
    ];
    Map review(Map report) =>
        (report['flutter'] as List).single['source_review'] as Map;

    final uncaptured = sdkReleaseGuidance(releases);
    expect(review(uncaptured)['minor_line_review'], {
      'status': 'source_unavailable',
      'findings': isEmpty,
      'structural_lines': isEmpty,
    });

    final uri = SdkGuidanceCapture.initialSource('flutter', version);
    expect(
      uri.toString(),
      'https://docs.flutter.dev/release/release-notes/release-notes-3.50.0.md',
    );
    final notes = source(
      uri,
      [
        '# Flutter $version release notes',
        ...List.filled(770, ''),
        '* Synthetic update in [192947](https://github.com/flutter/flutter/pull/192947).',
        '',
        '* Another synthetic release detail.',
      ].join('\n'),
    );
    write(document('flutter', version, notes));
    final capture = SdkGuidanceCapture.load(project, 'guidance.json');
    final report = sdkReleaseGuidance(releases, captures: [capture]);
    final capturedReview = review(report);
    expect(capturedReview['capture_status'], 'version_section_available');
    expect(capturedReview['exact_section_origin'], 'primary');
    expect(capturedReview['unclassified_source'], {
      'url': uri.toString(),
      'sha256': notes['sha256'],
      'section_line': 1,
      'line_ranges': [
        {'start': 772, 'end': 772},
        {'start': 774, 'end': 774},
      ],
    });
    expect(capturedReview['minor_line_review'], {
      'status': 'source_mismatch',
      'source': {'url': uri.toString(), 'sha256': notes['sha256']},
      'findings': isEmpty,
      'structural_lines': isEmpty,
      'remaining_unclassified_lines': 2,
    });
    expect(
      report['flutter_migration_range'],
      uncaptured['flutter_migration_range'],
    );
  });

  test('reconciles exact Flutter release-note sections once', () {
    final review = flutterMinorLineReviews['3.50.0']!;
    final reviewedIds = flutterGuidanceData['3.50.0']!.map(
      (finding) => finding.id,
    );
    expect(reviewedIds, hasLength(reviewedIds.toSet().length));
    expect(review.findings.keys, everyElement(isIn(reviewedIds)));
    final reviewedLines = review.findings.values.expand((lines) => lines);
    for (final (first, last) in [
      (13, 285),
      (289, 305),
      (309, 398),
      (402, 453),
      (457, 477),
      (481, 502),
      (506, 570),
      (574, 851),
      (855, 865),
      (869, 1222),
    ]) {
      bool withinSection(int line) => line >= first && line <= last;
      final matches = reviewedLines.where(withinSection).toList()..sort();
      expect(
        matches,
        List.generate(last - first + 1, (index) => first + index),
      );
      expect(review.structuralLines.where(withinSection), isEmpty);
    }

    bool contributorCredit(int line) => line >= 1226 && line <= 1294;
    expect(reviewedLines.where(contributorCredit), isEmpty);
    expect(
      review.structuralLines.where(contributorCredit),
      List.generate(69, (index) => 1226 + index),
    );
  });

  test('reports reviewed package gaps only for a relevant transition', () {
    Map range(String role) =>
        sdkReleaseGuidance([
              (
                version: '3.50.0',
                rangeRole: role,
                bundledDart: {'3.14.0'},
                revisions: <String>{},
              ),
            ])['package_range']
            as Map;
    expect(range('baseline')['status'], 'review_unavailable_for_range');
    final transition = range('target');
    expect(transition['status'], 'incomplete');
    expect(transition['flutter_transition'], '3.50.0');
    expect((transition['releases'] as List).map((row) => row['status']), [
      'not_captured',
      'not_captured',
      'not_captured',
    ]);
  });

  test('reports exact native toolchain archive revision and capture gaps', () {
    final expected = AndroidReleaseGuidance.forVersion('3.47.7')!.revision;
    final report = sdkReleaseGuidance([
      (
        version: '3.47.7',
        rangeRole: 'baseline',
        bundledDart: {'3.13.5'},
        revisions: {expected},
      ),
      (
        version: '3.47.8',
        rangeRole: 'intervening',
        bundledDart: {'3.13.6'},
        revisions: {},
      ),
      (
        version: '3.50.1',
        rangeRole: 'intervening',
        bundledDart: {'3.14.0'},
        revisions: {'another-revision'},
      ),
      (
        version: '3.50.2',
        rangeRole: 'target',
        bundledDart: {'3.14.2'},
        revisions: {'unreviewed-revision'},
      ),
    ]);
    for (final key in [
      'android_toolchain_range',
      'xcode_toolchain_range',
      'cocoapods_toolchain_range',
      'visual_studio_toolchain_range',
      'linux_desktop_toolchain_range',
    ]) {
      final native = report[key] as Map;
      expect(native['status'], 'incomplete', reason: key);
      expect((native['releases'] as List).map((row) => row['status']), [
        'not_captured',
        'archive_revision_unresolved',
        'archive_revision_mismatch',
        'archive_revision_mismatch',
      ], reason: key);
      expect(
        (native['releases'] as List).where(
          (row) => row.containsKey('captured_source'),
        ),
        isEmpty,
        reason: key,
      );
    }
    expect(
      report['android_toolchain_range'],
      containsPair('scope', ['gradle', 'agp', 'java', 'kgp']),
    );
    expect(report['xcode_toolchain_range'], containsPair('scope', ['xcode']));
    expect(
      report['xcode_toolchain_range'],
      containsPair('platforms', ['ios', 'macos']),
    );
    expect(
      report['cocoapods_toolchain_range'],
      containsPair('scope', ['cocoapods']),
    );
    expect(
      report['cocoapods_toolchain_range'],
      containsPair('platforms', ['ios', 'macos']),
    );
    expect(
      report['visual_studio_toolchain_range'],
      containsPair('platforms', ['windows']),
    );
    expect(
      report['linux_desktop_toolchain_range'],
      containsPair('platforms', ['linux']),
    );
    expect(
      report['linux_desktop_toolchain_range'],
      containsPair('scope', ['cmake', 'cxx', 'gtk']),
    );
  });

  test('reports missing, mismatched, and uncaptured 3.50.2 native archive evidence', () {
    for (final (revisions, expected) in [
      (<String>{}, 'archive_revision_unresolved'),
      ({_nativeToolchainRevisions['3.50.1']!}, 'archive_revision_mismatch'),
      ({_revision3502}, 'not_captured'),
    ]) {
      final guidance = sdkReleaseGuidance([
        (
          version: '3.50.2',
          rangeRole: 'target',
          bundledDart: {'3.14.2'},
          revisions: revisions,
        ),
      ]);
      for (final key in [
        'android_toolchain_range',
        'xcode_toolchain_range',
        'cocoapods_toolchain_range',
        'visual_studio_toolchain_range',
        'linux_desktop_toolchain_range',
      ]) {
        final native = guidance[key] as Map;
        expect(native['status'], 'incomplete', reason: key);
        expect(native['releases'], [
          {'flutter_version': '3.50.2', 'role': 'target', 'status': expected},
        ], reason: key);
      }
    }
  });

  test(
    'keeps publisher evidence separate from the pinned Dart minor review',
    () {
      const version = '3.14.0';
      const revision = 'fa8c1270c374c1346931583a17c3b7f278d3822d';
      final notes = [
        '## $version',
        '',
        '**Released on:** Unreleased',
        '- **Breaking change:** A synthetic labeled change.',
        '',
        for (var index = 0; index < 34; index++) ...[
          '- Unclassified synthetic detail $index.',
          '',
        ],
      ].join('\n');
      final uri = Uri.https(
        'raw.githubusercontent.com',
        '/dart-lang/sdk/$revision/CHANGELOG.md',
      );
      final record = source(uri, notes);
      write(
        document(
          'dart',
          version,
          record,
          metadata: source(
            SdkGuidanceCapture.initialSource('dart', version),
            jsonEncode({
              'version': version,
              'revision': revision,
              'date': '2026-11-04',
            }),
          ),
        ),
      );
      final capture = SdkGuidanceCapture.load(project, 'guidance.json');
      Map row(List<SdkGuidanceCapture> captures) {
        final report = sdkReleaseGuidance(const [
          (
            version: '3.50.1',
            rangeRole: 'target',
            bundledDart: {version},
            revisions: <String>{},
          ),
        ], captures: captures);
        return ((report['dart_range'] as Map)['versions'] as List).single
            as Map;
      }

      final absent = row([])['source_review'] as Map;
      expect(
        absent['minor_line_review'],
        containsPair('status', 'source_unavailable'),
      );
      final observed = row([capture]);
      final review = observed['source_review'] as Map;
      expect(
        (observed['captured_source'] as Map)['stable_release'],
        containsPair('released_on', '2026-11-04'),
      );
      expect(review['publisher_classified_count'], 1);
      final sourceReview = review['unclassified_source'] as Map;
      expect(sourceReview['url'], uri.toString());
      expect(sourceReview['sha256'], record['sha256']);
      expect(sourceReview['section_line'], 1);
      expect(sourceReview['omitted_lines'], 3);
      expect((sourceReview['line_ranges'] as List).first, {
        'start': 3,
        'end': 3,
      });
      final releaseNotes = capture.report['release_notes'] as Map;
      final section = releaseNotes['exact_section'] as Map;
      expect(section['reviewed_lines_beyond_range_limit'], isNull);
      expect(review['minor_line_review'], {
        'status': 'source_mismatch',
        'source': {'url': uri.toString(), 'sha256': record['sha256']},
        'findings': isEmpty,
        'structural_lines': isEmpty,
        'remaining_unclassified_lines': 35,
      });
    },
  );

  test('Dart patch line review requires the reviewed revision and bytes', () {
    const version = '3.13.5';
    const revision = '0123456789abcdef0123456789abcdef01234567';
    const changelog =
        '# Dart changelog\n\n'
        '## $version\n\n- First synthetic line.\n- Second synthetic line.\n\n'
        '- Third synthetic line.\n## 3.13.4\n- Earlier patch.';
    final uri = Uri.https(
      'raw.githubusercontent.com',
      '/dart-lang/sdk/$revision/CHANGELOG.md',
    );
    final notes = source(uri, changelog);
    write(
      document(
        'dart',
        version,
        notes,
        metadata: source(
          SdkGuidanceCapture.initialSource('dart', version),
          jsonEncode({
            'version': version,
            'revision': revision,
            'date': '2026-12-01',
          }),
        ),
      ),
    );
    final capture = SdkGuidanceCapture.load(project, 'guidance.json');
    final report = sdkReleaseGuidance(
      const [
        (
          version: '3.47.7',
          rangeRole: 'baseline',
          bundledDart: {version},
          revisions: <String>{},
        ),
        (
          version: '3.47.8',
          rangeRole: 'target',
          bundledDart: {'3.13.6'},
          revisions: <String>{},
        ),
      ],
      captures: [capture],
    );
    final rows = (report['dart_range'] as Map)['versions'] as List;
    expect(rows.map((row) => row['version']), [version, '3.13.6']);

    final mismatched = rows.first['source_review'] as Map;
    expect(mismatched['capture_status'], 'version_section_available');
    expect(mismatched['exact_section_origin'], 'primary');
    expect(mismatched['unclassified_content_observed'], isTrue);
    expect(mismatched['unclassified_source'], {
      'url': uri.toString(),
      'sha256': notes['sha256'],
      'section_line': 3,
      'line_ranges': [
        {'start': 5, 'end': 6},
        {'start': 8, 'end': 8},
      ],
    });

    final uncaptured = rows.last['source_review'] as Map;
    expect(uncaptured['capture_status'], 'not_selected');
    expect(uncaptured['exact_section_origin'], 'unavailable');
    expect(uncaptured['unclassified_source'], isNull);
    for (final (review, status) in [
      (mismatched, 'source_mismatch'),
      (uncaptured, 'source_unavailable'),
    ]) {
      expect(
        review['patch_line_review'],
        allOf(
          containsPair('status', status),
          containsPair('findings', isEmpty),
          containsPair('structural_lines', isEmpty),
        ),
      );
    }
  });

  test(
    'reconciles Flutter 3.50.2 and both Dart patch reviews across the range',
    () {
      const releases = [
        (
          version: '3.50.1',
          rangeRole: 'baseline',
          bundledDart: {'3.14.0'},
          revisions: {'ae9b586f34a8443573f82ef57c3bf914a908cbf7'},
        ),
        (
          version: '3.50.2',
          rangeRole: 'target',
          bundledDart: {'3.14.2'},
          revisions: {_revision3502},
        ),
      ];
      const versions = ['3.14.0', '3.14.1', '3.14.2'];
      final page = utf8.encode(
        jsonEncode({
          'prefixes': [
            for (final version in [...versions, '3.14.3'])
              'channels/stable/release/$version/',
          ],
        }),
      );
      File(project.resolve('inventory.json')).writeAsStringSync(
        jsonEncode({
          'schema_version': 1,
          'kind': 'dart_stable_release_inventory',
          'source_url': DartReleaseInventory.officialUrl,
          'retrieved_at': '2026-12-01T17:00:00.000Z',
          'pages': [
            {
              'base64': base64.encode(page),
              'sha256': sha256.convert(page).toString(),
            },
          ],
        }),
      );
      final inventory = DartReleaseInventory.load(project, 'inventory.json');
      final flutterUri = SdkGuidanceCapture.initialSource('flutter', '3.50.2');
      final flutter = [
        ...List.filled(34, ''),
        '### [3.50.2](https://github.com/flutter/flutter/releases/tag/3.50.2)',
        for (var line = 36; line <= 43; line++) '- Flutter patch note $line.',
        '### 3.50.1',
      ].join('\n');
      write(document('flutter', '3.50.2', source(flutterUri, flutter)));
      final captures = [SdkGuidanceCapture.load(project, 'guidance.json')];
      const dartPatches = [
        (
          '3.14.1',
          'c8a0db5978a68d4037f7e5294ffc79867935c8c2',
          '2026-11-17',
          '64917',
        ),
        (
          '3.14.2',
          '00891b1a251ec6b56a9819c6e2fedad7a9de5372',
          '2026-12-01',
          '64956',
        ),
      ];
      for (final (version, revision, date, issue) in dartPatches) {
        final changelog =
            '''
## $version

**Released on:** $date

This is a patch release that:

- Dart patch note for issue #$issue.
  Continuation of the patch note.
  Remaining patch note detail.

[#$issue]: https://github.com/dart-lang/sdk/issues/$issue
''';
        write(
          document(
            'dart',
            version,
            source(
              Uri.https(
                'raw.githubusercontent.com',
                '/dart-lang/sdk/$revision/CHANGELOG.md',
              ),
              changelog,
            ),
            metadata: source(
              SdkGuidanceCapture.initialSource('dart', version),
              jsonEncode({
                'version': version,
                'revision': revision,
                'date': date,
              }),
            ),
          ),
        );
        captures.add(SdkGuidanceCapture.load(project, 'guidance.json'));
      }

      Map<String, Object?> range() => sdkReleaseGuidance(
        releases,
        dartInventory: inventory,
        captures: captures,
      );
      Map patchReview(Map row) =>
          (row['source_review'] as Map)['patch_line_review'] as Map;
      List<Map> selectedPatches(Map report) => [
        (report['flutter'] as List).last as Map,
        ...(report['dart_range']['versions'] as List).skip(1).cast<Map>(),
      ];

      final mismatched = selectedPatches(range());
      for (final (index, row) in mismatched.indexed) {
        final evidence = row['source_review'] as Map;
        expect(evidence['exact_section_origin'], 'primary');
        expect(
          evidence['unclassified_source'],
          containsPair('section_line', index == 0 ? 35 : 1),
        );
        expect(
          patchReview(row),
          allOf(
            containsPair('status', 'source_mismatch'),
            containsPair('findings', isEmpty),
            containsPair('structural_lines', isEmpty),
            containsPair('remaining_unclassified_lines', index == 0 ? 8 : 6),
          ),
        );
      }

      // The fixtures above exercise the byte-based rejection. At the capture
      // report boundary, supply the independently pinned full-source digests to
      // test reconciliation without storing the full changelogs in the suite.
      const reviewedDigests = [
        'c8232d9541ba483997b19e933a38682cc22a63e3592d4530599a255848f83a25',
        '02ec4b972373d8abd76052620818d7beaa3a1d71bd4c3d9d744af03ecc60eda4',
        '036de31dffa20f181d72e29541834b2cca421ea8392bf63e89c4c79b00de8c99',
      ];
      for (final (index, capture) in captures.indexed) {
        final notes = capture.report['release_notes'] as Map;
        expect(notes['sha256'], isNot(reviewedDigests[index]));
        notes['sha256'] = reviewedDigests[index];
      }
      final report = range();
      final [flutterRow, dartFirst, dartSecond] = selectedPatches(report);
      final flutterReview = patchReview(flutterRow);
      expect(flutterRow['bundled_dart'], ['3.14.2']);
      expect(flutterReview['status'], 'verified');
      expect(flutterReview['source'], {
        'url': flutterUri.toString(),
        'sha256': reviewedDigests[0],
      });
      expect(flutterReview['structural_lines'], isEmpty);
      expect(flutterReview['remaining_unclassified_lines'], 0);
      final flutterFindings = (flutterReview['findings'] as List).cast<Map>();
      expect(flutterFindings, hasLength(8));
      expect(
        {
          for (final finding in flutterFindings)
            finding['id']: finding['lines'],
        },
        {
          'flutter_3502_windows_gpu_race': [36],
          'flutter_3502_web_test_assets': [37],
          'flutter_3502_standalone_ui_localizations': [38],
          'flutter_3502_linux_rendering': [39],
          'flutter_3502_ios_shutdown_messages': [40],
          'flutter_3502_repository_url_redaction': [41],
          'flutter_3502_xcode_temporary_directory': [42],
          'flutter_3502_bundled_dart': [43],
        },
      );

      final dart = report['dart_range'] as Map;
      expect(dart['status'], 'inventory_available');
      expect(dart['from'], '3.14.0');
      expect(dart['to'], '3.14.2');
      expect(dart['inventory_versions'], versions);
      expect(dart['inventory_endpoint_gaps'], isEmpty);
      expect(
        (dart['versions'] as List).cast<Map>().map((row) => row['version']),
        versions,
      );
      for (final (row, patch, bundled) in [
        (dartFirst, dartPatches[0], false),
        (dartSecond, dartPatches[1], true),
      ]) {
        final (version, revision, date, issue) = patch;
        expect(row['version'], version);
        expect(row['reported_in_flutter_archives'], bundled);
        expect(row['reported_in_dart_inventory'], isTrue);
        expect(
          row['captured_source']['stable_release'],
          allOf(
            containsPair('revision', revision),
            containsPair('released_on', date),
          ),
        );
        final review = patchReview(row);
        expect(review['status'], 'verified');
        expect(review['findings'], [
          {
            'id': 'dart-$issue',
            'category': 'compatibility_fix',
            'lines': [7, 8, 9],
          },
        ]);
        expect(review['structural_lines'], [3, 5, 11]);
        expect(review['remaining_unclassified_lines'], 0);
      }
      final exact = report['exact_sdk_sources'] as Map;
      expect(exact['flutter_without_exact_sections'], ['3.50.1']);
      expect(exact['dart_without_exact_sections'], ['3.14.0']);
      for (final toolchain in [
        'android_toolchain_range',
        'xcode_toolchain_range',
        'cocoapods_toolchain_range',
        'visual_studio_toolchain_range',
        'linux_desktop_toolchain_range',
      ]) {
        final range = report[toolchain] as Map;
        expect(range['status'], 'incomplete', reason: toolchain);
        expect(range['releases'], [
          {
            'flutter_version': '3.50.1',
            'role': 'baseline',
            'status': 'not_captured',
          },
          {
            'flutter_version': '3.50.2',
            'role': 'target',
            'status': 'not_captured',
          },
        ], reason: toolchain);
      }
    },
  );

  test('reconciles capture gaps and every observed stable Dart version', () {
    SdkGuidanceCapture dartCapture(String version, String changelog) {
      const revision = 'fa8c1270c374c1346931583a17c3b7f278d3822d';
      write(
        document(
          'dart',
          version,
          source(
            Uri.https(
              'raw.githubusercontent.com',
              '/dart-lang/sdk/$revision/CHANGELOG.md',
            ),
            changelog,
          ),
          metadata: source(
            SdkGuidanceCapture.initialSource('dart', version),
            jsonEncode({
              'version': version,
              'revision': revision,
              'date': '2026-12-01',
            }),
          ),
        ),
      );
      return SdkGuidanceCapture.load(project, 'guidance.json');
    }

    const a = (
      version: '3.50.2',
      rangeRole: 'baseline',
      bundledDart: {'3.14.1'},
      revisions: <String>{},
    );
    const b = (
      version: '3.51.0',
      rangeRole: 'target',
      bundledDart: {'3.14.3'},
      revisions: <String>{},
    );
    const flutterNotes =
        '### 3.50.2\n- **Breaking change:** Reviewed label.\n- Unclassified release line.';
    final flutterSource = SdkGuidanceCapture.initialSource(
      'flutter',
      a.version,
    );
    write(document('flutter', a.version, source(flutterSource, flutterNotes)));
    final flutter = SdkGuidanceCapture.load(project, 'guidance.json');
    const dartNotes = '## 3.14.1\n\n- First\n- Second\n\n- Third';
    final dart1 = dartCapture('3.14.1', dartNotes);
    final dart2 = dartCapture('3.14.2', '## 3.14.10\n- Excluded');
    final page = utf8.encode(
      jsonEncode({
        'prefixes': [
          for (final version in ['3.14.1', '3.14.2', '3.14.3'])
            'channels/stable/release/$version/',
        ],
      }),
    );
    File(project.resolve('inventory.json')).writeAsStringSync(
      jsonEncode({
        'schema_version': 1,
        'kind': 'dart_stable_release_inventory',
        'source_url': DartReleaseInventory.officialUrl,
        'retrieved_at': '2026-12-01T17:00:00.000Z',
        'pages': [
          {
            'base64': base64.encode(page),
            'sha256': sha256.convert(page).toString(),
          },
        ],
      }),
    );
    final inventory = DartReleaseInventory.load(project, 'inventory.json');
    final report = sdkReleaseGuidance(
      [a, b],
      dartInventory: inventory,
      captures: [dart1, dart2, flutter],
    );
    final dart = (report['dart_range'] as Map)['versions'] as List;
    final flutterRows = report['flutter'] as List;
    expect(
      flutterRows.first['source_review'],
      containsPair('unclassified_source', {
        'url': flutterSource.toString(),
        'sha256': sha256.convert(utf8.encode(flutterNotes)).toString(),
        'section_line': 1,
        'line_ranges': [
          {'start': 3, 'end': 3},
        ],
      }),
    );
    expect(dart.map((row) => row['version']), ['3.14.1', '3.14.2', '3.14.3']);
    expect(dart[1]['reported_in_flutter_archives'], isFalse);
    expect(dart[1]['reported_in_dart_inventory'], isTrue);
    expect(
      dart[0]['source_review'],
      containsPair('publisher_classified_count', 0),
    );
    expect(
      dart[0]['source_review'],
      containsPair('unclassified_source', {
        'url': 'https://raw.githubusercontent.com/dart-lang/sdk/fa8c1270c374c1346931583a17c3b7f278d3822d/CHANGELOG.md',
        'sha256': sha256.convert(utf8.encode(dartNotes)).toString(),
        'section_line': 1,
        'line_ranges': [
          {'start': 3, 'end': 4},
          {'start': 6, 'end': 6},
        ],
      }),
    );
    expect(
      dart[1]['source_review'],
      containsPair('capture_status', 'version_section_unavailable'),
    );
    expect((dart[1]['source_review'] as Map)['unclassified_source'], isNull);
    expect(
      dart[2]['source_review'],
      containsPair('capture_status', 'not_selected'),
    );
    expect(
      report['exact_sdk_sources'],
      containsPair('dart_without_exact_sections', ['3.14.2', '3.14.3']),
    );
    expect(
      report['exact_sdk_sources'],
      containsPair('flutter_with_unclassified_content', ['3.50.2']),
    );
    final single = sdkReleaseGuidance(
      [a],
      dartInventory: inventory,
      captures: [dart1, dart2, flutter],
    );
    expect(
      single['exact_sdk_sources'],
      containsPair('status', 'sections_available'),
    );
    expect(single['status'], 'partial');
    expect(single['unused_captures'], [
      {'sdk': 'dart', 'version': '3.14.2'},
    ]);
  });
}
