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
    return result['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> impact(int expected, {String? base}) => cli([
    'impact',
    '--git-diff',
    if (base != null) ...['--base', base],
  ], expected);

  void createIndexedProject() {
    write('.gitignore', '$project/.dart_tool/\n');
    write('$project/devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib]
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
    'captures exact clean and dirty graph snapshot revision evidence',
    () async {
      createIndexedProject();
      File(absolute('.gitignore')).writeAsStringSync(
        '$project/.devkit/registry/core/\n',
        mode: FileMode.append,
      );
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
      final clean = await cli([
        'core',
        'graph',
        '--snapshot',
        'clean_graph',
      ], 0);
      expect((clean['snapshot'] as Map)['git'], {
        'head': head,
        'status': 'clean',
      });

      write('$project/lib/model.dart', 'class Model { final value = 1; }\n');
      await cli(['core', 'index', 'dirty_graph', '--include-graph'], 0);
      final dirty = await cli([
        'core',
        'graph',
        '--snapshot',
        'dirty_graph',
      ], 0);
      expect((dirty['snapshot'] as Map)['git'], {
        'head': head,
        'status': 'dirty',
      });
      final historical = await cli([
        'core',
        'graph',
        '--snapshot',
        'clean_graph',
      ], 0);
      expect((historical['snapshot'] as Map)['git'], {
        'head': head,
        'status': 'clean',
      });
      expect(index.readAsBytesSync(), indexBefore);
    },
    skip: skipWithoutGit,
  );

  test('compares exact commits and scopes rename and deletion evidence to the project', () async {
    createIndexedProject();
    write('$project/lib/old_name.dart', 'class Renamed {}\n');
    write('$project/lib/deleted.dart', 'class Deleted {}\n');
    write('packages/sibling/lib/elsewhere.dart', 'int changed = 0;\n');
    final base = commitBaseline();

    git(['mv', '$project/lib/old_name.dart', '$project/lib/current_name.dart']);
    File(absolute('$project/lib/deleted.dart')).deleteSync();
    write('$project/lib/model.dart', 'class Model { final value = 1; }\n');
    write('packages/sibling/lib/elsewhere.dart', 'int changed = 1;\n');
    final head = commit('Rename, delete, and modify in the fixture');

    final index = File(absolute('.git/index'));
    final before = index.readAsBytesSync();
    final result = await impact(4, base: base);
    expect(result['status'], 'partial');
    expect(result['change_set'], range(base, head, 4));
    expect(result['changed_paths'], [
      indexed('current_name'),
      removed('deleted'),
      indexed('model'),
      removed('old_name'),
    ]);
    expect(result['changed_libraries'], [node('current_name'), node('model')]);
    expect(result['direct'], [node('consumer')]);
    expect(result['transitive'], isEmpty);
    expect(index.readAsBytesSync(), before);
  }, skip: skipWithoutGit);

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
