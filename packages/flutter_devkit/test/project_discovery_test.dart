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
