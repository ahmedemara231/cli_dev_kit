import 'dart:io';

import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late Project project;

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit discovery ');
    project = Project.find(path: root.path);
  });
  tearDown(() => root.deleteSync(recursive: true));

  String local(String relative) =>
      p.joinAll([root.path, ...relative.split('/')]);

  void mkdir(String relative) =>
      Directory(local(relative)).createSync(recursive: true);

  List<String> tree() =>
      root
          .listSync(recursive: true, followLinks: false)
          .map((entry) => entry.path)
          .toList()
        ..sort();

  test(
    'observes package and platform evidence without changing the project',
    () {
      for (final name in [
        'windows',
        'web',
        'linux',
        'ios',
        'android',
        'macos',
      ]) {
        mkdir(name);
      }
      mkdir('lib/core');
      mkdir('example/other');
      final manifest = File(local('pubspec.yaml'))
        ..writeAsStringSync('''
name: fixture_app
description: internal text outside the evidence
workspace:
  - packages/child
dev_dependencies:
  flutter_test:
    sdk: flutter
''');
      final before = tree();
      final manifestBefore = manifest.readAsBytesSync();

      expect(project.initializationEvidence(), {
        'manifest': {
          'status': 'available',
          'name': 'fixture_app',
          'flutter_sdk_declared': true,
          'workspace_declared': true,
          'workspace': {
            'status': 'partial',
            'members': [
              {'path': 'packages/child', 'status': 'unavailable'},
            ],
            'unresolved_count': 0,
          },
        },
        'platform_directories': [
          'android',
          'ios',
          'linux',
          'macos',
          'web',
          'windows',
        ],
        'infrastructure_candidates': ['lib/core'],
      });
      expect(tree(), before);
      expect(manifest.readAsBytesSync(), manifestBefore);
      expect(project.initialized, isFalse);
    },
  );

  test('observes scoped explicit workspace members and counts unresolved declarations', () {
    File(local('pubspec.yaml')).writeAsStringSync('''
name: fixture_root
workspace:
  - packages/local
  - packages/missing
  - packages/local
  - ../outside
  - packages/*
  - packages/invalid
''');
    mkdir('packages/local');
    File(local('packages/local/pubspec.yaml')).writeAsStringSync('''
name: local_child
resolution: workspace
description: internal child content
''');
    mkdir('packages/invalid');
    File(local('packages/invalid/pubspec.yaml'))
        .writeAsStringSync('name: [untrusted');
    final before = tree();
    final manifest = project.initializationEvidence()['manifest'] as Map;
    expect(manifest['workspace'], {
      'status': 'partial',
      'members': [
        {
          'path': 'packages/local',
          'status': 'observed',
          'name': 'local_child',
          'workspace_resolution_declared': true,
        },
        {'path': 'packages/missing', 'status': 'unavailable'},
      ],
      'unresolved_count': 4,
    });
    expect(tree(), before);
    final member = Project.find(path: local('packages/local'));
    expect(member.initializationEvidence()['manifest'], {
      'status': 'available',
      'name': 'local_child',
      'flutter_sdk_declared': false,
      'workspace_declared': false,
      'workspace_resolution_declared': true,
    });
  });

  test('bounds workspace members and candidate manifest reads', () {
    final manifestFile = File(local('pubspec.yaml'));
    manifestFile.writeAsStringSync(
      'name: fixture_root\nworkspace:\n'
      '${List.generate(65, (i) => '  - packages/member_$i').join('\n')}\n',
    );
    final limited = project.initializationEvidence()['manifest'] as Map;
    expect(limited['workspace'], {
      'status': 'unavailable',
      'reason': 'member_limit',
      'limit': 64,
    });

    manifestFile.writeAsStringSync('name: fixture_root\nworkspace: [member]\n');
    mkdir('member');
    final input = File(local('member/pubspec.yaml'))
        .openSync(mode: FileMode.write);
    try {
      input.truncateSync(64 * 1024 + 1);
    } finally {
      input.closeSync();
    }
    final oversized = project.initializationEvidence()['manifest'] as Map;
    expect(oversized['workspace'], {
      'status': 'partial',
      'members': <Map<String, Object?>>[],
      'unresolved_count': 1,
    });
  });

  test('recognizes declaration shapes independently of package identity', () {
    final manifest = File(local('pubspec.yaml'))
      ..writeAsStringSync('''
name: fixture
environment:
  flutter: '>=3.0.0'
dependencies:
  flutter: any
''');
    expect(project.initializationEvidence()['manifest'], {
      'status': 'available',
      'name': 'fixture',
      'flutter_sdk_declared': false,
      'workspace_declared': false,
    });

    manifest.writeAsStringSync('''
name: fixture
dependencies: invalid
workspace: invalid
''');
    expect(project.initializationEvidence()['manifest'], {
      'status': 'available',
      'name': 'fixture',
    });
  });

  test('keeps missing, malformed and oversized manifests unavailable', () {
    File(local('windows')).writeAsStringSync('regular file');
    mkdir('example/ios');
    const unavailable = {'status': 'unavailable'};
    expect(project.initializationEvidence(), {
      'manifest': unavailable,
      'platform_directories': <String>[],
      'infrastructure_candidates': <String>[],
    });

    final manifest = File(local('pubspec.yaml'));
    for (final contents in [
      'name: [private malformed text',
      'name: ../untrusted',
      'name: |\n  unsafe_trailing_newline\n',
      'version: 1.0.0',
    ]) {
      manifest.writeAsStringSync(contents);
      expect(project.initializationEvidence()['manifest'], unavailable);
    }

    final handle = manifest.openSync(mode: FileMode.write);
    try {
      handle.truncateSync(maxProjectDocumentBytes + 1);
    } finally {
      handle.closeSync();
    }
    expect(project.initializationEvidence()['manifest'], unavailable);
  });

  test('ignores a linked manifest and linked platform directory', () {
    final outside = Directory.systemTemp.createTempSync('devkit outside ');
    addTearDown(() => outside.deleteSync(recursive: true));
    final manifest = File(p.join(outside.path, 'pubspec.yaml'))
      ..writeAsStringSync('name: private_fixture');
    Link(local('pubspec.yaml')).createSync(manifest.path);
    Link(local('android')).createSync(outside.path);
    mkdir('web');

    expect(project.initializationEvidence(), {
      'manifest': {'status': 'unavailable'},
      'platform_directories': ['web'],
      'infrastructure_candidates': <String>[],
    });
  }, skip: Platform.isWindows);

  test('suggests common directories in sorted order without writing', () {
    for (final path in [
      'lib/src/shared_widgets',
      'lib/src/config',
      'lib/shared',
      'lib/common',
      'lib/core',
      'lib/features/common',
      'packages/shared/lib/core',
    ]) {
      mkdir(path);
    }
    final configFile = File(local(configurationFile))
      ..writeAsStringSync('invalid YAML: [');
    final ordinaryFile = File(local('lib/config'))..writeAsStringSync('file');
    final before = tree();
    final expected = [
      'lib/common',
      'lib/core',
      'lib/shared',
      'lib/src/config',
      'lib/src/shared_widgets',
    ];

    expect(project.infrastructureCandidates(), expected);
    expect(project.infrastructureCandidates(), expected);
    expect(tree(), before);
    expect(configFile.readAsStringSync(), 'invalid YAML: [');
    expect(ordinaryFile.readAsStringSync(), 'file');
  });

  test('has no suggestions for a generic project or non-directory lib', () {
    expect(project.infrastructureCandidates(), isEmpty);
    final placeholder = File(local('lib'))..writeAsStringSync('file');
    expect(project.infrastructureCandidates(), isEmpty);
    placeholder.deleteSync();

    mkdir('lib/features');
    File(local('lib/src')).writeAsStringSync('file');
    expect(project.infrastructureCandidates(), isEmpty);
    expect(project.initialized, isFalse);
  });

  test(
    'skips linked candidates and linked parent directories',
    () {
      final outside = Directory.systemTemp.createTempSync('devkit outside ');
      addTearDown(() => outside.deleteSync(recursive: true));
      Directory(p.join(outside.path, 'core')).createSync();
      mkdir('lib/common');
      Link(local('lib/core')).createSync(outside.path);
      Link(local('lib/src')).createSync(outside.path);
      Link(local('lib/shared')).createSync(local('lib/common'));

      expect(project.infrastructureCandidates(), ['lib/common']);

      Directory(local('lib')).deleteSync(recursive: true);
      Link(local('lib')).createSync(outside.path);
      expect(project.infrastructureCandidates(), isEmpty);
    },
    skip: Platform.isWindows
        ? 'Creating symlinks may require elevation.'
        : false,
  );
}
