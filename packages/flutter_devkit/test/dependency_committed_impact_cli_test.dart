import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory executableDirectory;
  late String executable;
  late Directory root;
  late Map<String, String> gitEnvironment;
  const project = 'packages/app';
  const packageName = 'commit_impact_fixture';
  const snapshotDirectory = '.devkit/registry/core';
  final skipWithoutGit = _gitAvailable() ? false : 'Git is unavailable.';

  setUpAll(() async {
    executableDirectory = Directory.systemTemp.createTempSync('devkit-cli-');
    executable = p.join(executableDirectory.path, 'devkit.dill');
    final result = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'bin/devkit.dart',
      '-o',
      executable,
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });
  tearDownAll(() => executableDirectory.deleteSync(recursive: true));

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-committed-impact-');
    gitEnvironment = {
      for (final entry in Platform.environment.entries)
        if (!entry.key.toUpperCase().startsWith('GIT_')) entry.key: entry.value,
      'GIT_CONFIG_NOSYSTEM': '1',
      'GIT_CONFIG_GLOBAL': Platform.isWindows ? 'NUL' : '/dev/null',
      'GIT_CEILING_DIRECTORIES': root.parent.resolveSymbolicLinksSync(),
    };
  });
  tearDown(() => root.deleteSync(recursive: true));

  String absolute(String path) => p.joinAll([root.path, ...path.split('/')]);

  File write(String path, String contents) => File(absolute(path))
    ..createSync(recursive: true)
    ..writeAsStringSync(contents);

  String git(List<String> arguments) {
    final result = Process.runSync(
      'git',
      arguments,
      workingDirectory: root.path,
      environment: gitEnvironment,
      includeParentEnvironment: false,
    );
    expect(result.exitCode, 0, reason: result.stderr as String);
    return (result.stdout as String).trim();
  }

  String commit(String message) {
    git(['add', '.']);
    git(['commit', '-qm', message]);
    return git(['rev-parse', 'HEAD']);
  }

  String commitBaseline() {
    git(['init', '-q']);
    git(['config', 'user.email', 'fixture@example.invalid']);
    git(['config', 'user.name', 'Fixture']);
    git(['config', 'commit.gpgsign', 'false']);
    git(['config', 'core.autocrlf', 'false']);
    return commit('Fixture baseline');
  }

  Future<Map<String, dynamic>> cli(List<String> command, int expected) async {
    final process = await Process.run(
      Platform.resolvedExecutable,
      [
        executable,
        '--project',
        absolute(project),
        '--json',
        '--no-ai',
        '--offline',
        ...command,
      ],
      environment: gitEnvironment,
      includeParentEnvironment: false,
    );
    expect(process.stderr, isEmpty);
    final result = jsonDecode(process.stdout as String) as Map<String, dynamic>;
    expect(process.exitCode, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    if (command.contains('--base-snapshot') ||
        command.contains('--check-current')) {
      expect(result.toString(), isNot(contains(root.path)));
    }
    return result['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> impact(
    int expected, {
    String? base,
    String? baseSnapshot,
  }) => cli([
    'impact',
    '--git-diff',
    if (base != null) ...['--base', base],
    if (baseSnapshot != null) ...['--base-snapshot', baseSnapshot],
  ], expected);

  Future<String> captureSnapshot(
    String id, {
    bool includeGraph = true,
    int expected = 0,
  }) async {
    final result = await cli([
      'core',
      'index',
      id,
      if (includeGraph) '--include-graph',
    ], expected);
    return (result['sha256'] as Map)['$snapshotDirectory/$id.json'] as String;
  }

  Future<Map<String, dynamic>> snapshotGraph(String id, {int expected = 0}) =>
      cli(['core', 'graph', '--snapshot', id], expected);

  Future<void> expectGraphComparison(
    String id,
    Map<String, dynamic> stored, {
    required String status,
    required Map<String, String> current,
    int expected = 4,
  }) async {
    final report = await cli([
      'core',
      'graph',
      '--snapshot',
      id,
      '--check-current',
    ], expected);
    final comparison = report.remove('git_comparison') as Map;
    expect(report, stored);
    expect(comparison['status'], status);
    expect(comparison['current'], current);
    expect(comparison['limitations'], isNotEmpty);
  }

  void createIndexedProject({List<String> roots = const ['lib']}) {
    write('.gitignore', '$project/.dart_tool/\n$project/$snapshotDirectory/\n');
    write('$project/devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [${roots.join(', ')}]
''');
    write(
      '$project/pubspec.yaml',
      'name: $packageName\nenvironment:\n  sdk: ^3.13.0\n',
    );
    write(
      '$project/.dart_tool/package_config.json',
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {
            'name': packageName,
            'rootUri': '../',
            'packageUri': 'lib/',
            'languageVersion': '3.13',
          },
        ],
      }),
    );
    write('$project/lib/model.dart', 'class Model {}\n');
    write(
      '$project/lib/consumer.dart',
      "import 'model.dart';\nModel useModel() => Model();\n",
    );
  }

  String library(String name) => 'package:$packageName/$name.dart';

  Map<String, Object?> indexed(String name) => {
    'path': 'lib/$name.dart',
    'status': 'indexed',
    'libraries': [library(name)],
  };

  Map<String, Object?> removed(String name) => {
    'path': 'lib/$name.dart',
    'status': 'removed',
    'libraries': [],
  };

  Map<String, Object?> node(String name) => {
    'id': library(name),
    'sources': ['lib/$name.dart'],
  };

  Matcher range(
    String base,
    String head,
    int paths, {
    bool worktreeDirty = false,
  }) => allOf(
    containsPair('source', 'git_commit_range'),
    containsPair('base', base),
    containsPair('head', head),
    containsPair('status', 'available'),
    containsPair('path_count', paths),
    containsPair('worktree_dirty', worktreeDirty),
  );

  test(
    'captures and compares exact scoped Git provenance for stored graphs',
    () async {
      createIndexedProject();
      const sibling = 'packages/sibling/notes.txt';
      write(sibling, 'Initial notes\n');
      final head = commitBaseline();
      final index = File(absolute('.git/index'));
      final indexBefore = index.readAsBytesSync();
      final preview = await cli([
        'core',
        'index',
        'clean_graph',
        '--include-graph',
        '--dry-run',
      ], 0);
      final applied = await cli([
        'core',
        'index',
        'clean_graph',
        '--include-graph',
      ], 0);
      expect(applied['sha256'], preview['sha256']);
      final cleanFile = File(
        absolute('$project/$snapshotDirectory/clean_graph.json'),
      );
      final cleanBytes = cleanFile.readAsBytesSync();
      final clean = await snapshotGraph('clean_graph');
      expect(clean, isNot(contains('git_comparison')));
      expect((clean['snapshot'] as Map)['git'], {
        'head': head,
        'status': 'clean',
      });
      await cli(['core', 'graph', '--check-current'], 2);
      write(sibling, 'Sibling work in progress\n');
      await expectGraphComparison(
        'clean_graph',
        clean,
        status: 'same_revision_clean',
        current: {'head': head, 'status': 'clean'},
        expected: 0,
      );

      write('$project/lib/model.dart', 'class Model { final value = 1; }\n');
      await cli(['core', 'index', 'dirty_graph', '--include-graph'], 0);
      final dirtyFile = File(
        absolute('$project/$snapshotDirectory/dirty_graph.json'),
      );
      final dirtyBytes = dirtyFile.readAsBytesSync();
      final dirty = await snapshotGraph('dirty_graph');
      expect((dirty['snapshot'] as Map)['git'], {
        'head': head,
        'status': 'dirty',
      });
      await expectGraphComparison(
        'dirty_graph',
        dirty,
        status: 'baseline_unavailable',
        current: {'head': head, 'status': 'dirty'},
      );

      const configuration = '$project/devkit.yaml';
      final originalConfig = File(absolute(configuration)).readAsStringSync();
      const brokenConfig = 'profile: [broken\n';
      final config = write(configuration, brokenConfig);
      await expectGraphComparison(
        'clean_graph',
        clean,
        status: 'worktree_dirty',
        current: {'head': head, 'status': 'dirty'},
      );
      expect(await snapshotGraph('clean_graph'), clean);
      expect(config.readAsStringSync(), brokenConfig);
      expect(index.readAsBytesSync(), indexBefore);
      expect(git(['rev-parse', 'HEAD']), head);

      write(configuration, originalConfig);
      final nextHead = commit('Modify the model and sibling notes');
      final nextIndex = index.readAsBytesSync();
      await expectGraphComparison(
        'clean_graph',
        clean,
        status: 'head_changed',
        current: {'head': nextHead, 'status': 'clean'},
      );

      final gitDirectory = Directory(absolute('.git'));
      final isolatedGit = gitDirectory.renameSync(absolute('isolated-git'));
      try {
        await expectGraphComparison(
          'clean_graph',
          clean,
          status: 'current_unavailable',
          current: {'status': 'unavailable'},
        );
      } finally {
        isolatedGit.renameSync(gitDirectory.path);
      }

      expect(cleanFile.readAsBytesSync(), cleanBytes);
      expect(dirtyFile.readAsBytesSync(), dirtyBytes);
      expect(index.readAsBytesSync(), nextIndex);
      expect(git(['rev-parse', 'HEAD']), nextHead);
      expect(git(['status', '--porcelain=v1']), isEmpty);
    },
    skip: skipWithoutGit,
  );

  test(
    'reports historical rename and deletion impact beside current evidence',
    () async {
      createIndexedProject(roots: ['lib', 'test']);
      write('$project/lib/old_name.dart', 'class Renamed {}\n');
      write('$project/lib/deleted.dart', 'class Deleted {}\n');
      write('$project/lib/old_usage.dart', '''
import 'old_name.dart';
export 'deleted.dart';
Object useOld() => Renamed();
''');
      const testPath = 'test/old_usage_test.dart';
      const testLibrary = 'project:$testPath';
      const testNode = {
        'id': testLibrary,
        'sources': [testPath],
      };
      write('$project/$testPath', '''
import 'package:$packageName/old_usage.dart';
void main() { useOld(); }
''');
      write('packages/sibling/lib/elsewhere.dart', 'int changed = 0;\n');
      final base = commitBaseline();
      final digest = await captureSnapshot('base_graph');

      git([
        'mv',
        '$project/lib/old_name.dart',
        '$project/lib/current_name.dart',
      ]);
      File(absolute('$project/lib/deleted.dart')).deleteSync();
      write('$project/lib/model.dart', 'class Model { final value = 1; }\n');
      write('$project/lib/old_usage.dart', 'Object useOld() => Object();\n');
      write('packages/sibling/lib/elsewhere.dart', 'int changed = 1;\n');
      final head = commit('Rename, delete, and modify in the fixture');

      final index = File(absolute('.git/index'));
      final indexBefore = index.readAsBytesSync();
      final snapshot = File(
        absolute('$project/$snapshotDirectory/base_graph.json'),
      );
      final snapshotBefore = snapshot.readAsBytesSync();
      final current = await impact(4, base: base);
      expect(current, isNot(contains('historical_impact')));
      expect(current['status'], 'partial');
      expect(current['change_set'], range(base, head, 5));
      expect(current['changed_paths'], [
        indexed('current_name'),
        removed('deleted'),
        indexed('model'),
        removed('old_name'),
        indexed('old_usage'),
      ]);
      expect(current['changed_libraries'], [
        node('current_name'),
        node('model'),
        node('old_usage'),
      ]);
      expect(current['direct'], [node('consumer'), testNode]);
      expect(current['transitive'], isEmpty);

      final result = await impact(4, base: base, baseSnapshot: 'base_graph');
      final historical = result.remove('historical_impact') as Map;
      expect(result, current);
      expect(historical['status'], 'resolved');
      expect(historical['snapshot'], {
        'id': 'base_graph',
        'sha256': digest,
        'schema_version': 2,
        'git': {'head': base, 'status': 'clean'},
      });
      expect(historical['changed_paths'], [
        indexed('deleted'),
        indexed('old_name'),
      ]);
      expect(historical['changed_libraries'], [
        node('deleted'),
        node('old_name'),
      ]);
      expect(historical['direct'], [node('old_usage')]);
      expect(historical['transitive'], [testNode]);
      expect(historical['test_evidence'], {
        'status': 'indexed_only',
        'configured_roots': ['test'],
        'candidates': [
          {
            'path': testPath,
            'libraries': [testLibrary],
            'relationships': ['transitive'],
          },
        ],
      });
      expect(historical['roots'], ['lib', 'test']);
      expect(historical['findings_count'], 0);
      expect(historical['limitations'], isNotEmpty);
      expect(snapshot.readAsBytesSync(), snapshotBefore);
      expect(index.readAsBytesSync(), indexBefore);
      expect(git(['rev-parse', 'HEAD']), head);
      expect(git(['status', '--porcelain=v1']), isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 1)),
    skip: skipWithoutGit,
  );

  test(
    'keeps positive historical evidence when snapshot coverage is partial',
    () async {
      createIndexedProject(roots: ['lib', 'lib/missing']);
      write('$project/lib/deleted.dart', 'class Deleted {}\n');
      write('$project/tool/unindexed.dart', 'void main() {}\n');
      final base = commitBaseline();
      final digest = await captureSnapshot('partial_graph', expected: 4);
      git(['rm', '$project/lib/deleted.dart', '$project/tool/unindexed.dart']);
      commit('Delete indexed and unindexed sources');

      final current = await impact(4, base: base);
      final result = await impact(4, base: base, baseSnapshot: 'partial_graph');
      final historical = result.remove('historical_impact') as Map;
      expect(result, current);
      expect(historical['status'], 'partial');
      expect(historical['snapshot'], {
        'id': 'partial_graph',
        'sha256': digest,
        'schema_version': 2,
        'git': {'head': base, 'status': 'clean'},
      });
      expect(historical['changed_paths'], [
        indexed('deleted'),
        {'path': 'tool/unindexed.dart', 'status': 'unindexed', 'libraries': []},
      ]);
      expect(historical['changed_libraries'], [node('deleted')]);
      expect(historical['findings_count'], 1);
      expect(historical, isNot(contains('findings')));
    },
    skip: skipWithoutGit,
  );

  test(
    'requires clean matching provenance when no paths were removed',
    () async {
      createIndexedProject();
      final base = commitBaseline();
      final exactDigest = await captureSnapshot('exact_graph');
      const modelPath = '$project/lib/model.dart';
      const committedModel = 'class Model { final value = 1; }\n';
      write(modelPath, committedModel);
      final head = commit('Modify the model without removing a path');
      final legacyDigest = await captureSnapshot(
        'legacy_graph',
        includeGraph: false,
      );
      write(modelPath, 'class Model { final value = 2; }\n');
      final dirtyDigest = await captureSnapshot('dirty_graph');
      write(modelPath, committedModel);
      write('$project/$snapshotDirectory/invalid_graph.json', root.path);

      final legacy = await snapshotGraph('legacy_graph', expected: 4);
      await expectGraphComparison(
        'legacy_graph',
        legacy,
        status: 'baseline_unavailable',
        current: {'head': head, 'status': 'clean'},
      );

      await impact(2, baseSnapshot: 'exact_graph');
      final current = await impact(0, base: base);
      expect(current['status'], 'resolved');
      final exact = await impact(0, base: base, baseSnapshot: 'exact_graph');
      final historical = exact.remove('historical_impact') as Map;
      expect(exact, current);
      expect(historical['status'], 'not_applicable');
      expect(historical['snapshot'], {
        'id': 'exact_graph',
        'sha256': exactDigest,
        'schema_version': 2,
        'git': {'head': base, 'status': 'clean'},
      });

      final empty = await impact(0, base: head);
      expect(empty['status'], 'clean');
      for (final (id, digest, version, git) in [
        ('dirty_graph', dirtyDigest, 2, {'head': head, 'status': 'dirty'}),
        ('exact_graph', exactDigest, 2, {'head': base, 'status': 'clean'}),
        ('legacy_graph', legacyDigest, 1, null),
        ('missing_graph', null, null, null),
        ('invalid_graph', null, null, null),
      ]) {
        final result = await impact(4, base: head, baseSnapshot: id);
        final historical = result.remove('historical_impact') as Map;
        expect(result, empty, reason: id);
        expect(historical['status'], 'unavailable', reason: id);
        expect(
          historical['snapshot'],
          digest == null
              ? null
              : {
                  'id': id,
                  'sha256': digest,
                  'schema_version': version,
                  if (git != null) 'git': git,
                },
        );
        expect(historical['changed_libraries'] ?? [], isEmpty);
      }
    },
    timeout: const Timeout(Duration(minutes: 1)),
    skip: skipWithoutGit,
  );

  test(
    'reports scoped worktree drift without treating it as a committed change',
    () async {
      createIndexedProject();
      write('packages/sibling/lib/elsewhere.dart', 'int changed = 0;\n');
      final base = commitBaseline();
      write('$project/lib/model.dart', 'class Model { final value = 1; }\n');
      final head = commit('Modify the model');
      write('packages/sibling/lib/elsewhere.dart', 'int changed = 1;\n');

      final outsideOnly = await impact(0, base: base);
      expect(outsideOnly['status'], 'resolved');
      expect(outsideOnly['change_set'], range(base, head, 1));
      expect(outsideOnly['changed_paths'], [indexed('model')]);
      expect(outsideOnly['direct'], [node('consumer')]);

      write(
        '$project/lib/dirty_only.dart',
        "import 'model.dart';\nModel fromWorkingTree() => Model();\n",
      );
      final dirty = await impact(4, base: base);
      expect(dirty['status'], 'partial');
      expect(dirty['change_set'], range(base, head, 1, worktreeDirty: true));
      expect(dirty['changed_paths'], [indexed('model')]);
      expect(dirty['direct'], [node('consumer'), node('dirty_only')]);

      final clean = await impact(0, base: head);
      expect(clean['status'], 'clean');
      expect(clean['change_set'], range(head, head, 0, worktreeDirty: true));
      expect(clean['changed_paths'], isEmpty);

      final worktree = await impact(0);
      expect(worktree['change_set'], {
        'source': 'git_worktree',
        'status': 'available',
        'path_count': 1,
      });
      expect(worktree['changed_paths'], [indexed('dirty_only')]);
    },
    skip: skipWithoutGit,
  );

  test(
    'accepts only full hashes and distinguishes absent and non-commit objects',
    () async {
      write('$project/README.md', 'Fixture\n');
      final base = commitBaseline();
      for (final invalid in ['HEAD', base.substring(0, 7), '$base~1']) {
        await impact(2, base: invalid);
      }
      final blob = git(['rev-parse', 'HEAD:$project/README.md']);
      for (final unavailable in [
        List.filled(40, '0').join(),
        List.filled(64, '0').join(),
        blob,
      ]) {
        final result = await impact(4, base: unavailable);
        expect(result['status'], 'unavailable');
        expect(
          result['change_set'],
          allOf(
            containsPair('source', 'git_commit_range'),
            containsPair('status', 'unavailable'),
          ),
        );
        expect(result['changed_paths'], isEmpty);
        expect(result['changed_libraries'], isEmpty);
      }
    },
    skip: skipWithoutGit,
  );
}

bool _gitAvailable() {
  try {
    return Process.runSync('git', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
