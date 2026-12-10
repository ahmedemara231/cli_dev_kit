import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/maintenance.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late Project project;
  const emptySdkEnvironment = <String, String>{};
  final gitAvailable = _gitAvailable();
  final gitEnvironment = {
    for (final entry in Platform.environment.entries)
      if (!entry.key.toUpperCase().startsWith('GIT_')) entry.key: entry.value,
    'GIT_CONFIG_NOSYSTEM': '1',
    'GIT_CONFIG_GLOBAL': Platform.isWindows ? 'NUL' : '/dev/null',
  };

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-maintenance-');
    project = Project.find(path: root.path);
  });

  tearDown(() => root.deleteSync(recursive: true));

  File write(String path, String contents, {Directory? inDirectory}) {
    final base = inDirectory ?? root;
    return File(p.joinAll([base.path, ...path.split('/')]))
      ..createSync(recursive: true)
      ..writeAsStringSync(contents);
  }

  void oversize(File file) {
    final handle = file.openSync(mode: FileMode.append);
    try {
      handle.truncateSync(maxProjectDocumentBytes + 1);
    } finally {
      handle.closeSync();
    }
  }

  MaintenanceService maintenance([Project? selected]) =>
      MaintenanceService(selected ?? project, gitEnvironment: gitEnvironment);

  void git(List<String> args) {
    final result = Process.runSync(
      'git',
      args,
      workingDirectory: root.path,
      environment: gitEnvironment,
      includeParentEnvironment: false,
    );
    expect(
      result.exitCode,
      0,
      reason: 'git ${args.join(' ')}: ${result.stderr}',
    );
  }

  void init() {
    git(['init', '-q']);
    git(['symbolic-ref', 'HEAD', 'refs/heads/main']);
    git(['config', 'user.email', 'fixture@example.invalid']);
    git(['config', 'user.name', 'Fixture']);
    git(['config', 'commit.gpgsign', 'false']);
  }

  test(
    'inventories staged, unstaged, renamed and untracked project paths',
    () async {
      init();
      write('packages/app/old name.dart', 'void oldName() {}');
      write('packages/app/both.dart', 'int value = 0;');
      write('packages/other/app.dart', 'int outside = 0;');
      git(['add', '.']);
      git(['commit', '-qm', 'Fixture baseline']);
      git(['mv', 'packages/app/old name.dart', 'packages/app/new name.dart']);
      write('packages/app/both.dart', 'int value = 1;');
      git(['add', 'packages/app/both.dart']);
      write('packages/app/both.dart', 'int value = 2;');
      final oddName = Platform.isWindows ? '-new file.dart' : '-new\nfile.dart';
      write('packages/app/$oddName', 'void created() {}');
      write('packages/other/app.dart', 'int outside = 1;');
      final index = File(p.join(root.path, '.git', 'index'));
      final indexBefore = index.readAsBytesSync();
      final selected = Project.find(path: p.join(root.path, 'packages', 'app'));
      final result = await maintenance(selected).changes();
      expect(
        result['status'],
        'available',
        reason: result['evidence'] as String?,
      );
      expect(result['branch'], 'main');
      expect(result['project_prefix'], 'packages/app');
      expect(result['clean'], isFalse);
      final list = result['changes']! as List<Map<String, Object?>>;
      final byPath = {for (final entry in list) entry['path']: entry};
      expect(
        byPath.keys,
        unorderedEquals([
          'packages/app/new name.dart',
          'packages/app/both.dart',
          'packages/app/$oddName',
        ]),
      );
      expect(
        byPath['packages/app/new name.dart']!['original_path'],
        'packages/app/old name.dart',
      );
      expect(byPath['packages/app/new name.dart']!['index_status'], 'R');
      expect(byPath['packages/app/both.dart']!['staged'], isTrue);
      expect(byPath['packages/app/both.dart']!['unstaged'], isTrue);
      expect(byPath['packages/app/$oddName']!['untracked'], isTrue);
      expect(byPath['packages/app/$oddName']!['staged'], isFalse);
      expect(index.readAsBytesSync(), indexBefore);
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test('reports clean unborn and detached worktrees', () async {
    init();
    var result = await maintenance().changes();
    expect(
      result['status'],
      'available',
      reason: result['evidence'] as String?,
    );
    expect(result['branch'], 'main');
    expect(result['upstream'], isNull);
    expect(result['clean'], isTrue);

    git(['commit', '--allow-empty', '-qm', 'Fixture baseline']);
    git(['checkout', '--detach', '-q']);
    result = await maintenance().changes();
    expect(result['status'], 'available');
    expect(result['branch'], isNull);
    expect(result['upstream'], isNull);
    expect(result['changes'], isEmpty);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test(
    'reports upstream counts and missing upstream without fetching',
    () async {
      init();
      git(['commit', '--allow-empty', '-qm', 'Fixture baseline']);
      git(['branch', 'upstream']);
      git(['branch', '--set-upstream-to=upstream']);
      git(['config', 'status.aheadBehind', 'false']);

      final service = maintenance();
      Map<String, Object?> tracking(int ahead, int behind) => {
        'name': 'upstream',
        'status': 'available',
        'ahead': ahead,
        'behind': behind,
      };

      expect((await service.changes())['upstream'], tracking(0, 0));
      git(['commit', '--allow-empty', '-qm', 'Local change']);
      expect((await service.changes())['upstream'], tracking(1, 0));
      git(['checkout', '-q', 'upstream']);
      git(['commit', '--allow-empty', '-qm', 'Upstream change']);
      git(['branch', 'behind', 'HEAD^']);
      git(['checkout', '-q', 'behind']);
      git(['branch', '--set-upstream-to=upstream']);
      expect((await service.changes())['upstream'], tracking(0, 1));
      git(['checkout', '-q', 'main']);
      expect((await service.changes())['upstream'], tracking(1, 1));

      git(['branch', '-D', 'upstream']);
      expect((await service.changes())['upstream'], {
        'name': 'upstream',
        'status': 'gone',
      });
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test('skips baseline when Git has configured executable filters', () async {
    init();
    git(['config', 'filter.fixture.clean', 'untrusted-tool']);
    final result = await maintenance().changes();
    expect(result['status'], 'unavailable');
    expect(result['evidence'], contains('executable content filters'));
    expect(jsonEncode(result), isNot(contains('untrusted-tool')));
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test('checks explicitly selected global Git filters', () async {
    init();
    final file = write(
      'fixture.gitconfig',
      '[filter "fixture"]\n  clean = untrusted-tool\n',
    );
    final result = await MaintenanceService(
      project,
      gitEnvironment: {...gitEnvironment, 'GIT_CONFIG_GLOBAL': file.path},
    ).changes();
    expect(result['status'], 'unavailable');
    expect(result['evidence'], contains('executable content filters'));
    expect(jsonEncode(result), isNot(contains('untrusted-tool')));
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test(
    'records pending SDK and target verification without toolchain',
    () async {
      final baseline = await MaintenanceService(
        project,
        sdkEnvironment: emptySdkEnvironment,
      ).upgradePlan(mode: 'safe');
      expect(baseline['status'], 'partial');
      expect(baseline['pubspec_present'], isFalse);
      expect((baseline['sdk']! as Map)['status'], 'unavailable');
      expect(
        (baseline['steps']! as List).map((step) => step['id']),
        containsAll([
          'select_target',
          'detect_sdk',
          'release_evidence',
          'target_verification',
        ]),
      );
    },
  );

  group('design package lockfile evidence', () {
    setUp(() {
      write(
        'archive.json',
        jsonEncode({
          'base_url':
              'https://storage.googleapis.com/flutter_infra_release/releases',
          'current_release': {'stable': 'b' * 40},
          'releases': [
            for (final (version, marker) in [('3.47.9', 'a'), ('3.50.0', 'b')])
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

    Future<Map<String, Object?>> plan() =>
        MaintenanceService(
          project,
          gitEnvironment: gitEnvironment,
          sdkEnvironment: emptySdkEnvironment,
        ).upgradePlan(
          mode: 'safe',
          target: '3.50.0',
          releaseArchive: 'archive.json',
          releaseBaseline: '3.47.9',
        );

    Map assessment(Map result) {
      final row = (result['migration_assessments'] as List).single as Map;
      expect(row['id'], 'flutter_3_50_design_packages');
      return row;
    }

    Map<String, Map> packages(Map row) => {
      for (final package in (row['packages'] as List).cast<Map>())
        package['name'] as String: package,
    };

    test(
      'reports exact public and alternate locked sources separately',
      () async {
        const privateHost = 'packages.example.invalid/team-fixtures';
        write('pubspec.yaml', '''
name: upgrade_fixture
dependencies:
  material_ui: ^1.1.0
''');
        final lockfile = write('pubspec.lock', '''
# Generated lockfile fixture
packages:
  material_ui:
    dependency: direct main
    description: {name: material_ui, url: 'https://pub.dev'}
    source: hosted
    version: '1.0.0'
  cupertino_ui:
    dependency: transitive
    description: {name: cupertino_ui, url: 'https://$privateHost'}
    source: hosted
    version: '1.0.0'
  unrelated:
    description: {path: '/fixture/unrelated-private-content'}
    source: path
    version: '9.9.9'
''');
        final bytes = lockfile.readAsBytesSync();

        final result = await plan();
        final row = assessment(result);
        final selected = packages(row);
        expect(result['lockfile_status'], 'present');
        expect(result['lockfile_present'], isTrue);
        expect(row['lockfile'], {
          'path': 'pubspec.lock',
          'status': 'observed',
          'sha256': '${sha256.convert(bytes)}',
        });
        expect(selected.keys, ['material_ui', 'cupertino_ui']);
        final material = selected['material_ui']!;
        final cupertino = selected['cupertino_ui']!;
        expect(material['locked_package'], {
          'status': 'recorded',
          'version': '1.0.0',
          'source': 'pub_dev',
          'changelog_status': 'not_captured',
        });
        expect(cupertino['locked_package'], {
          'status': 'recorded',
          'version': '1.0.0',
          'source': 'alternate_hosted',
          'changelog_status': 'source_unmatched',
        });
        expect(material['runtime_dependency_declared'], isTrue);
        expect(cupertino['runtime_dependency_declared'], isFalse);
        final checks = (material['released_version_checks'] as List)
            .cast<Map>();
        expect(checks.map((check) => check['version']), ['1.0.0', '1.1.0']);
        expect(checks.map((check) => check['declared_constraint_status']), [
          'outside_declared_constraint',
          'allows_declared_constraint',
        ]);
        expect(
          checks.map((check) => check['dependency_resolution']),
          everyElement('pending'),
        );
        final rendered = jsonEncode(result);
        expect(rendered, isNot(contains(privateHost)));
        expect(rendered, isNot(contains('unrelated-private-content')));
        expect(lockfile.readAsBytesSync(), bytes);
      },
    );

    test(
      'keeps Git provenance and unreviewed public versions distinct',
      () async {
        const contents = '''
packages:
  material_ui:
    description:
      url: 'https://example.invalid/fixture-git-package'
      ref: fixture-private-topic
      resolved-ref: 0123456789abcdef0123456789abcdef01234567
    source: git
    version: '1.1.0'
  cupertino_ui:
    description: {name: cupertino_ui, url: 'https://pub.dev/'}
    source: hosted
    version: '7.0.0-beta.1+2'
''';
        final lockfile = write('pubspec.lock', contents);

        final result = await plan();
        final selected = packages(assessment(result));
        expect(selected['material_ui']!['locked_package'], {
          'status': 'recorded',
          'version': '1.1.0',
          'source': 'git',
          'changelog_status': 'source_unmatched',
        });
        expect(selected['cupertino_ui']!['locked_package'], {
          'status': 'recorded',
          'version': '7.0.0-beta.1+2',
          'source': 'pub_dev',
          'changelog_status': 'review_unavailable',
        });
        final report = jsonEncode(result);
        expect(report, isNot(contains('fixture-git-package')));
        expect(report, isNot(contains('fixture-private-topic')));
        expect(report, isNot(contains('0123456789abcdef')));
        expect(lockfile.readAsStringSync(), contents);
      },
    );

    test(
      'reports unavailable lockfiles and invalid entries without writes',
      () async {
        Future<void> unavailable(
          String status, {
          bool regularFile = false,
        }) async {
          final result = await plan();
          final row = assessment(result);
          expect(result['lockfile_status'], regularFile ? 'present' : status);
          expect(result['lockfile_present'], regularFile);
          expect(row['lockfile'], containsPair('status', status));
          for (final package in packages(row).values) {
            expect(package['locked_package'], {
              'status': 'lockfile_unavailable',
            });
          }
        }

        await unavailable('absent');
        const invalid = 'packages: [ fixture_private_invalid';
        final lockfile = write('pubspec.lock', invalid);
        await unavailable('invalid', regularFile: true);
        expect(lockfile.readAsStringSync(), invalid);

        lockfile.writeAsStringSync('''
packages:
  material_ui:
    description: {name: material_ui, url: 'https://pub.dev'}
    source: hosted
    version: '^1.0.0'
''');
        final exact = lockfile.readAsBytesSync();
        final selected = packages(assessment(await plan()));
        expect(selected['material_ui']!['locked_package'], {
          'status': 'invalid_entry',
        });
        expect(selected['cupertino_ui']!['locked_package'], {
          'status': 'not_recorded',
        });
        expect(lockfile.readAsBytesSync(), exact);
        oversize(lockfile);
        final oversizedLength = lockfile.lengthSync();
        await unavailable('unavailable', regularFile: true);
        expect(lockfile.lengthSync(), oversizedLength);
        lockfile.deleteSync();
        final directory = Directory(lockfile.path)..createSync();
        await unavailable('unavailable');
        expect(directory.existsSync(), isTrue);
      },
    );

    test(
      'linked lockfile is unavailable and its target is left intact',
      () async {
        final directory = Directory.systemTemp.createTempSync(
          'devkit-lockfile-link-',
        );
        addTearDown(() => directory.deleteSync(recursive: true));
        const contents = 'packages: {} # fixture linked data';
        final external = write(
          'pubspec.lock',
          contents,
          inDirectory: directory,
        );
        final link = Link(p.join(root.path, 'pubspec.lock'))
          ..createSync(external.path);

        final result = await plan();
        expect(result['lockfile_present'], isFalse);
        expect(result['lockfile_status'], 'unavailable');
        expect(assessment(result)['lockfile'], {
          'path': 'pubspec.lock',
          'status': 'unavailable',
        });
        expect(jsonEncode(result), isNot(contains(directory.path)));
        expect(external.readAsStringSync(), contents);
        expect(link.targetSync(), external.path);
      },
      skip: Platform.isWindows
          ? 'Symlink creation can require elevation.'
          : false,
    );
  });

  test('reads SDK cache, project version pin and platform presence', () async {
    final sdk = Directory.systemTemp.createTempSync('devkit-sdk-');
    addTearDown(() => sdk.deleteSync(recursive: true));
    write(
      'bin/cache/flutter.version.json',
      jsonEncode({
        'frameworkVersion': '3.50.1',
        'dartSdkVersion': '3.14.0',
        'frameworkRevision': 'example-revision',
        'repositoryUrl': 'https://example.invalid/sensitive-metadata',
      }),
      inDirectory: sdk,
    );
    write(
      'bin/cache/flutter_tools.stamp',
      'example-revision:\n',
      inDirectory: sdk,
    );
    write('pubspec.yaml', '''
name: fixture
environment:
  sdk: '>=3.6.0 <4.0.0'
  flutter: '>=3.30.0'
''');
    write('pubspec.lock', 'packages: {}');
    write('.fvmrc', '{"flutter":"3.50.1"}');
    Directory(p.join(root.path, 'ios')).createSync();
    Directory(p.join(root.path, 'web')).createSync();

    final service = MaintenanceService(
      project,
      sdkEnvironment: {'FLUTTER_ROOT': sdk.path},
    );
    final result = await service.upgradePlan(
      mode: 'modernize',
      target: '3.51.0-0.1.pre',
    );
    final cached = result['sdk']! as Map;
    write(
      'release_archive.json',
      jsonEncode({
        'base_url':
            'https://storage.googleapis.com/flutter_infra_release/releases',
        'current_release': {'stable': 'a' * 40},
        'releases': [
          {
            'hash': 'a' * 40,
            'channel': 'stable',
            'version': '3.50.1',
            'release_date': '2026-11-20T00:00:00.000Z',
            'archive': 'stable/linux/flutter_linux_3.50.1-stable.tar.xz',
            'sha256': 'b' * 64,
            'dart_sdk_version': '3.14.0',
            'dart_sdk_arch': 'x64',
          },
          for (final (version, marker) in [('3.47.9', 'c'), ('3.50.0', 'd')])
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
    final withArchive = await service.upgradePlan(
      mode: 'safe',
      target: '3.50.1',
      releaseArchive: 'release_archive.json',
    );
    final archive = withArchive['release_archive']! as Map;
    expect(archive['status'], 'available');
    expect(archive['baseline_source'], 'sdk_cache');
    expect(archive['from'], '3.50.1');
    expect(withArchive['migration_assessments'], isNull);
    final targetConstraints = withArchive['target_constraints'] as Map;
    expect(targetConstraints['dependency_resolution'], 'pending');
    expect(targetConstraints['checks'], [
      {
        'field': 'flutter',
        'status': 'allows_declared_constraint',
        'target_version': '3.50.1',
        'version_source': 'explicit_target',
      },
      {
        'field': 'sdk',
        'status': 'allows_declared_constraint',
        'target_version': '3.14.0',
        'version_source': 'local_release_archive',
      },
    ]);
    final cacheOnly = await service.upgradePlan(mode: 'safe', target: '3.50.1');
    expect(((cacheOnly['target_constraints'] as Map)['checks'] as List).last, {
      'field': 'sdk',
      'status': 'allows_declared_constraint',
      'target_version': '3.14.0',
      'version_source': 'matching_sdk_cache',
    });
    final wrongArch = await service.upgradePlan(
      mode: 'safe',
      target: '3.50.1',
      releaseArchive: 'release_archive.json',
      releaseArchitecture: 'arm64',
    );
    expect(((wrongArch['target_constraints'] as Map)['checks'] as List).last, {
      'field': 'sdk',
      'status': 'target_version_unavailable',
    });
    final archiveFile = File(p.join(root.path, 'release_archive.json'));
    final originalArchive = archiveFile.readAsStringSync();
    final ambiguousSnapshot = jsonDecode(originalArchive) as Map;
    final rows = ambiguousSnapshot['releases'] as List;
    rows.add({
      ...rows.first as Map,
      'hash': 'e' * 40,
      'dart_sdk_version': '3.15.0',
    });
    archiveFile.writeAsStringSync(jsonEncode(ambiguousSnapshot));
    final ambiguous = await service.upgradePlan(
      mode: 'safe',
      target: '3.50.1',
      releaseArchive: 'release_archive.json',
    );
    expect(((ambiguous['target_constraints'] as Map)['checks'] as List).last, {
      'field': 'sdk',
      'status': 'target_version_unavailable',
    });
    archiveFile.writeAsStringSync(originalArchive);

    const source = '''
import 'package:flutter/material.dart';
export 'local.dart'
    if (dart.library.io) 'package:flutter/cupertino.dart';
const commentOnly = 'package:flutter/material.dart';
''';
    final imports = write('lib/design.dart', source);
    write('test/incomplete.dart', 'void test( {');
    final crossing = await service.upgradePlan(
      mode: 'modernize',
      target: '3.50.1',
      releaseArchive: 'release_archive.json',
      releaseBaseline: '3.47.9',
    );
    final assessments = (crossing['migration_assessments'] as List).cast<Map>();
    final assessment = assessments.singleWhere(
      (row) => row['id'] == 'flutter_3_50_design_packages',
    );
    final webAssessment = assessments.singleWhere(
      (row) => row['id'] == 'flutter_3_50_0_web_safe_area',
    );
    expect(webAssessment['guide_status'], 'not_captured');
    expect(webAssessment['viewport'], {
      'path': 'web/index.html',
      'status': 'absent',
    });
    expect(assessment['classification'], 'review_deprecated_imports');
    expect(assessment['status'], 'partial');
    final importEvidence = assessment['imports'] as Map;
    final findings = (importEvidence['findings'] as List).cast<Map>();
    expect(findings.map((item) => item['uri']), [
      'package:flutter/material.dart',
      'package:flutter/cupertino.dart',
    ]);
    expect(findings.map((item) => item['conditional']), [false, true]);
    expect((importEvidence['skipped'] as List).single, {
      'path': 'test/incomplete.dart',
      'reason': 'dart_parse_diagnostics',
    });
    expect(imports.readAsStringSync(), source);

    final blocked =
        await MaintenanceService(
          project,
          sdkEnvironment: emptySdkEnvironment,
        ).upgradePlan(
          mode: 'safe',
          target: '3.50.1',
          releaseArchive: 'release_archive.json',
        );
    expect((blocked['release_archive'] as Map)['status'], 'blocked');

    expect(cached['status'], 'cached');
    expect(cached['flutter_version'], '3.50.1');
    expect(cached['bundled_dart_version'], '3.14.0');
    expect(cached['matches_project_version_pin'], isTrue);
    expect(jsonEncode(result), isNot(contains('sensitive-metadata')));
    expect(result['target'], '3.51.0-0.1.pre');
    expect(result['constraints'], {
      'sdk': '>=3.6.0 <4.0.0',
      'flutter': '>=3.30.0',
    });
    expect(result['lockfile_present'], isTrue);
    expect((result['platforms']! as List).map((item) => item['platform']), [
      'ios',
      'web',
    ]);
    expect(
      (result['platforms']! as List).first['status'],
      Platform.isMacOS ? 'toolchain_unverified' : 'host_unsupported',
    );
    final steps = result['steps']! as List<Map<String, String>>;
    expect(
      steps.any(
        (step) => step['id'] == 'modernizations' && step['kind'] == 'optional',
      ),
      isTrue,
    );
    expect(steps.every((step) => step['status'] == 'pending'), isTrue);

    final mismatchedTarget =
        ((result['target_constraints'] as Map)['checks'] as List).last;
    expect(mismatchedTarget, {
      'field': 'sdk',
      'status': 'target_version_unavailable',
    });

    final full = await service.upgradePlan(mode: 'full', target: '3.51.0');
    expect(
      (full['steps']! as List).map((step) => step['id']),
      contains('extended_audit'),
    );

    write(
      'bin/cache/flutter_tools.stamp',
      'different-revision:\n',
      inDirectory: sdk,
    );
    final stale = await service.upgradePlan(mode: 'safe', target: '3.51.0');
    expect((stale['sdk']! as Map)['status'], 'unavailable');
    expect((stale['sdk']! as Map)['evidence'], contains('disagree'));
  });

  group('Flutter SDK evidence', () {
    const cache = 'sdk/bin/cache/flutter.version.json';
    const stamp = 'sdk/bin/cache/flutter_tools.stamp';
    const cacheContents = '''
{"flutterVersion":"3.50.1","dartSdkVersion":"3.14.1","frameworkRevision":"fixture-revision"}
''';

    Map<String, Object?> observe() => MaintenanceService(
      project,
      sdkEnvironment: {'FLUTTER_ROOT': p.join(root.path, 'sdk')},
    ).flutterSdkEvidence();

    test(
      'preserves pin precedence, fallback, channels and absent evidence',
      () {
        write(cache, cacheContents);
        final missingPin = observe();
        expect(missingPin['status'], 'cached');
        expect(missingPin['flutter_version'], '3.50.1');
        expect(missingPin.containsKey('project_flutter_pin_status'), isFalse);
        expect(missingPin.containsKey('project_flutter_pin'), isFalse);

        final primary = write('.fvmrc', '{"flutter":"stable"}');
        final legacy = write(
          '.fvm/fvm_config.json',
          '{"flutterSdkVersion":"3.50.1"}',
        );
        final channel = observe();
        expect(channel['project_flutter_pin'], 'stable');
        expect(channel.containsKey('matches_project_version_pin'), isFalse);

        oversize(primary);
        final fallback = observe();
        expect(fallback['project_flutter_pin'], '3.50.1');
        expect(fallback['matches_project_version_pin'], isTrue);
        expect(fallback.containsKey('project_flutter_pin_status'), isFalse);
        legacy.deleteSync();

        final unavailablePin = observe();
        expect(unavailablePin['status'], 'cached');
        expect(unavailablePin['project_flutter_pin_status'], 'unavailable');
        expect(unavailablePin.containsKey('project_flutter_pin'), isFalse);
      },
    );

    test('refuses malformed, oversized and wrong-type version caches', () {
      expect(observe()['evidence'], 'No Flutter SDK version cache found.');
      final candidate = write(cache, '{"private":');
      final invalid = observe();
      expect(invalid['status'], 'unavailable');
      expect(invalid['evidence'], 'Flutter SDK version cache is invalid.');
      expect(jsonEncode(invalid), isNot(contains('private')));

      candidate.writeAsStringSync(cacheContents);
      oversize(candidate);
      final large = observe();
      expect(large['status'], 'unavailable');
      expect(large['evidence'], 'Flutter SDK version cache is unreadable.');
      candidate.deleteSync();
      Directory(candidate.path).createSync();
      expect(observe(), large);
      expect(jsonEncode(large), isNot(contains(root.path)));
    });

    test('allows an absent stamp and rejects an unsafe or oversized stamp', () {
      write(cache, cacheContents);
      expect(observe()['status'], 'cached');
      final marker = write(stamp, 'fixture-revision:\n');
      expect(observe()['status'], 'cached');

      oversize(marker);
      final unavailable = observe();
      expect(unavailable['status'], 'unavailable');
      expect(
        unavailable['evidence'],
        'Flutter tool snapshot stamp is unreadable.',
      );
      marker.deleteSync();
      Directory(marker.path).createSync();
      expect(observe(), unavailable);
    });
  });

  test('distinguishes invalid, absent and excluding declarations', () async {
    final service = MaintenanceService(
      project,
      sdkEnvironment: emptySdkEnvironment,
    );
    final manifest = write('pubspec.yaml', '''
name: fixture
environment:
  flutter: '<3.50.0'
  sdk: 'invalid constraint'
''');
    final plan = await service.upgradePlan(mode: 'safe', target: '3.50.1');
    final checks = (plan['target_constraints'] as Map)['checks'] as List;
    expect(checks.map((check) => check['status']), [
      'outside_declared_constraint',
      'invalid_constraint',
    ]);
    expect(manifest.readAsStringSync(), contains('invalid constraint'));

    manifest.writeAsStringSync('name: fixture');
    final without = await service.upgradePlan(mode: 'safe', target: '3.50.1');
    expect(
      ((without['target_constraints'] as Map)['checks'] as List).map(
        (check) => check['status'],
      ),
      ['not_declared', 'not_declared'],
    );
  });

  test('rejects unknown modes and malformed explicit targets', () async {
    final service = MaintenanceService(
      project,
      sdkEnvironment: emptySdkEnvironment,
    );
    await expectLater(
      service.upgradePlan(mode: 'unknown'),
      throwsFormatException,
    );
    await expectLater(
      service.upgradePlan(mode: 'safe', target: '--force'),
      throwsFormatException,
    );
  });
}

bool _gitAvailable() {
  try {
    return Process.runSync('git', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
