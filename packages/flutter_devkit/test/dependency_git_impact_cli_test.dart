import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory executableDirectory;
  late String executable;
  late Directory root;
  late Map<String, String> gitEnvironment;
  final gitAvailable = _gitAvailable();
  const project = 'packages/app';
  const packageName = 'impact_fixture';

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
    root = Directory.systemTemp.createTempSync('devkit-git-impact-');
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

  File write(String path, String content) => File(absolute(path))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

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

  void commitBaseline() {
    git(['init', '-q']);
    git(['config', 'user.email', 'fixture@example.invalid']);
    git(['config', 'user.name', 'Fixture']);
    git(['config', 'commit.gpgsign', 'false']);
    git(['config', 'core.autocrlf', 'false']);
    git(['add', '.']);
    git(['commit', '-qm', 'Fixture baseline']);
  }

  Future<Map<String, dynamic>> cli(int expected, List<String> command) async {
    final result = await Process.run(
      Platform.resolvedExecutable,
      [
        executable,
        '--project',
        absolute(project),
        '--json',
        '--offline',
        '--no-ai',
        ...command,
      ],
      environment: gitEnvironment,
      includeParentEnvironment: false,
    );
    expect(result.stderr, isEmpty);
    final report = jsonDecode(result.stdout as String) as Map<String, dynamic>;
    expect(result.exitCode, expected, reason: report.toString());
    expect(report['exit_code'], expected);
    if (command.contains('--include-declarations')) {
      expect(report.toString(), isNot(contains(root.path)));
    }
    return report['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> impact(
    int expected, {
    bool includeDeclarations = false,
    String? base,
    String? baseSnapshot,
  }) => cli(expected, [
    'impact',
    '--git-diff',
    if (base != null) ...['--base', base],
    if (baseSnapshot != null) ...['--base-snapshot', baseSnapshot],
    if (includeDeclarations) '--include-declarations',
  ]);

  Map<String, dynamic> declarationEvidence(
    Map<String, dynamic> report,
    Map<String, dynamic> baseline,
  ) {
    final evidence =
        report.remove('declaration_evidence') as Map<String, dynamic>;
    expect(report, baseline);
    expect(evidence['limitations'], isNotEmpty);
    return evidence;
  }

  String library(String name) => 'package:$packageName/core/$name.dart';

  Map<String, Object?> declaration(
    String libraryName,
    String name,
    int line, {
    String kind = 'class',
  }) => {
    'id': '${library(libraryName)}#$name',
    'name': name,
    'kind': kind,
    'library_uri': library(libraryName),
    'line': line,
  };

  Map<String, Object?> node(String name) => {
    'id': library(name),
    'sources': ['lib/core/$name.dart'],
  };

  Map<String, Object?> indexed(String name) => {
    'path': 'lib/core/$name.dart',
    'status': 'indexed',
    'libraries': [library(name)],
  };

  void createIndexedProject({bool includeTests = false}) {
    write('.gitignore', '$project/.dart_tool/\n');
    write('$project/devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/core${includeTests ? ', test' : ''}]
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
    write('$project/lib/core/base.dart', 'class Base {}\n');
    write(
      '$project/lib/core/working.dart',
      "import 'base.dart';\nclass Working extends Base {}\n",
    );
    write('$project/lib/core/direct.dart', '''
import 'dart:async';
import 'working.dart';
Future<Working> create() async => Working();
''');
    write(
      '$project/lib/core/screen.dart',
      "import 'direct.dart';\nObject show() => create();\n",
    );
  }

  test('reports indexed staged, unstaged and untracked library impact in a nested project', () async {
    createIndexedProject();
    write('packages/other/lib/core/base.dart', 'class Outside {}\n');
    commitBaseline();
    write('$project/lib/core/base.dart', 'class Base { final value = 1; }\n');
    git(['add', '$project/lib/core/base.dart']);
    write(
      '$project/lib/core/working.dart',
      "import 'base.dart';\nclass Working extends Base { final other = 2; }\n",
    );
    write(
      '$project/lib/core/new_file.dart',
      "import 'working.dart';\nclass NewFile extends Working {}\n",
    );
    write('packages/other/lib/core/base.dart', 'class OtherChange {}\n');

    final index = File(absolute('.git/index'));
    final indexBefore = index.readAsBytesSync();
    final report = await impact(0);
    expect(report['status'], 'resolved');
    expect(report['change_set'], {
      'source': 'git_worktree',
      'status': 'available',
      'path_count': 3,
    });
    expect(report['roots'], ['lib/core']);
    expect(report['test_evidence'], containsPair('status', 'not_indexed'));
    expect(report['changed_paths'], [
      indexed('base'),
      indexed('new_file'),
      indexed('working'),
    ]);
    expect(report['changed_libraries'], [
      node('base'),
      node('new_file'),
      node('working'),
    ]);
    expect(report['direct'], [node('direct')]);
    expect(report['transitive'], [node('screen')]);
    expect(
      report['outside_scope'],
      contains(equals({'from': library('direct'), 'to': 'dart:async'})),
    );
    expect(report['findings'], isEmpty);
    expect(report['limitations'], isNotEmpty);
    expect(index.readAsBytesSync(), indexBefore);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test(
    'reports affected test candidates from a configured test root',
    () async {
      createIndexedProject(includeTests: true);
      write('$project/test/base_test.dart', """
import 'package:$packageName/core/base.dart';
Base createBase() => Base();
""");
      write('$project/test/screen_test.dart', """
import 'package:$packageName/core/screen.dart';
Object showScreen() => show();
""");
      write('$project/test/changed_test.dart', 'class ChangedTest {}\n');
      write('$project/test/helper.dart', """
import 'package:$packageName/core/base.dart';
Base createHelper() => Base();
""");
      commitBaseline();
      write('$project/lib/core/base.dart', 'class Base { final value = 1; }\n');
      write(
        '$project/test/changed_test.dart',
        'class ChangedTest { final value = 2; }\n',
      );

      final report = await impact(0);
      final evidence = report['test_evidence'] as Map;
      expect(evidence['status'], 'indexed_only');
      expect(evidence['configured_roots'], ['test']);
      expect(
        (evidence['candidates'] as List).map(
          (entry) => {
            'path': (entry as Map)['path'],
            'relationships': entry['relationships'],
          },
        ),
        [
          {
            'path': 'test/base_test.dart',
            'relationships': ['direct'],
          },
          {
            'path': 'test/changed_test.dart',
            'relationships': ['changed'],
          },
          {
            'path': 'test/screen_test.dart',
            'relationships': ['transitive'],
          },
        ],
      );
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test('maps a changed library without public declarations', () async {
    createIndexedProject();
    write('$project/lib/core/no_symbols.dart', '// Existing library.\n');
    write(
      '$project/lib/core/no_symbols_importer.dart',
      "import 'no_symbols.dart';\n",
    );
    commitBaseline();
    write('$project/lib/core/no_symbols.dart', '// Updated library.\n');

    final report = await impact(0);
    expect(report['status'], 'resolved');
    expect(report['changed_paths'], [indexed('no_symbols')]);
    expect(report['changed_libraries'], [node('no_symbols')]);
    expect(report['direct'], [node('no_symbols_importer')]);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test('reports public declarations from exact changed sources', () async {
    createIndexedProject();
    write('$project/lib/core/owner.dart', '''
part 'changed_part.dart';
part 'stable_part.dart';
class OwnerOnly {}
''');
    write('$project/lib/core/changed_part.dart', "part of 'owner.dart';\n");
    write('$project/lib/core/stable_part.dart', '''
part of 'owner.dart';
class StableOnly {}
''');
    write('$project/lib/core/other.dart', 'class Shared {}\n');
    write('$project/lib/core/private_only.dart', 'class _Private {}\n');
    commitBaseline();
    write(
      '$project/lib/core/other.dart',
      'class Shared { final value = 1; }\n',
    );
    write('$project/lib/core/private_only.dart', 'class _PrivateChanged {}\n');
    write('$project/lib/core/changed_part.dart', '''
part of 'owner.dart';
int createValue() => 1;
class _Hidden {}
class Shared {}
''');

    final baseline = await impact(0);
    expect(baseline, isNot(contains('declaration_evidence')));
    final evidence = declarationEvidence(
      await impact(0, includeDeclarations: true),
      baseline,
    );
    expect(evidence['status'], 'indexed_only');
    expect(evidence['sources'], [
      {
        'path': 'lib/core/changed_part.dart',
        'status': 'indexed',
        'declarations': [
          declaration('owner', 'Shared', 4),
          declaration('owner', 'createValue', 2, kind: 'function'),
        ],
      },
      {
        'path': 'lib/core/other.dart',
        'status': 'indexed',
        'declarations': [declaration('other', 'Shared', 1)],
      },
      {
        'path': 'lib/core/private_only.dart',
        'status': 'indexed',
        'declarations': [],
      },
    ]);
    await cli(2, ['impact', 'Shared', '--include-declarations']);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test('traces changes through a declaration-free re-export barrel', () async {
    createIndexedProject();
    write('$project/lib/core/reexported.dart', 'class Reexported {}\n');
    write('$project/lib/auxiliary/helper.dart', 'class Helper {}\n');
    write('$project/lib/core/barrel.dart', """
export 'reexported.dart';
export '../auxiliary/helper.dart';
""");
    write('$project/lib/core/barrel_consumer.dart', """
import 'barrel.dart';
Reexported createExported() => Reexported();
""");
    commitBaseline();
    write(
      '$project/lib/core/reexported.dart',
      'class Reexported { final value = 1; }\n',
    );

    final report = await impact(0);
    expect(report['changed_libraries'], [node('reexported')]);
    expect(report['direct'], [node('barrel')]);
    expect(report['transitive'], [node('barrel_consumer')]);
    expect(report['outside_scope_exports'], [
      {
        'from': library('barrel'),
        'to': 'package:$packageName/auxiliary/helper.dart',
      },
    ]);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test('follows a changed project-local test support library', () async {
    createIndexedProject(includeTests: true);
    write('$project/test/support.dart', 'class TestSupport {}\n');
    write('$project/test/local_test.dart', """
import 'support.dart';
TestSupport createSupport() => TestSupport();
""");
    commitBaseline();
    write(
      '$project/test/support.dart',
      'class TestSupport { final value = 1; }\n',
    );

    final report = await impact(0);
    expect(report['changed_libraries'], [
      {
        'id': 'project:test/support.dart',
        'sources': ['test/support.dart'],
      },
    ]);
    expect(report['direct'], [
      {
        'id': 'project:test/local_test.dart',
        'sources': ['test/local_test.dart'],
      },
    ]);
    expect(
      report['test_evidence'],
      containsPair('candidates', [
        {
          'path': 'test/local_test.dart',
          'libraries': ['project:test/local_test.dart'],
          'relationships': ['direct'],
        },
      ]),
    );
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test('returns a clean result without a resolved package index', () async {
    write(
      '$project/devkit.yaml',
      'schema_version: 1\nprofile: minimal\ninfrastructure_roots: [lib/absent]\n',
    );
    commitBaseline();

    final report = await impact(0);
    expect(report['status'], 'clean');
    expect(report['test_evidence'], containsPair('status', 'not_evaluated'));
    expect(report['change_set'], {
      'source': 'git_worktree',
      'status': 'available',
      'path_count': 0,
    });
    for (final field in [
      'changed_paths',
      'changed_libraries',
      'direct',
      'transitive',
      'findings',
    ]) {
      expect(report[field], isEmpty, reason: field);
    }
    final evidence = declarationEvidence(
      await impact(0, includeDeclarations: true),
      report,
    );
    expect(evidence['status'], 'not_applicable');
    expect(evidence['sources'], isEmpty);
  }, skip: gitAvailable ? false : 'Git is unavailable.');

  test(
    'retains known impact alongside deleted, renamed and unindexed paths',
    () async {
      createIndexedProject();
      write(
        '.gitignore',
        '$project/.dart_tool/\n$project/.devkit/registry/core/\n',
      );
      write('$project/lib/core/old_name.dart', 'class Moved {}\n');
      write('$project/lib/core/removed.dart', 'class Removed {}\n');
      commitBaseline();
      final base = git(['rev-parse', 'HEAD']);
      const snapshot = 'base_graph';
      await cli(0, ['core', 'index', snapshot, '--include-graph']);
      git([
        'mv',
        '$project/lib/core/old_name.dart',
        '$project/lib/core/renamed.dart',
      ]);
      File(absolute('$project/lib/core/removed.dart')).deleteSync();
      write('$project/lib/core/base.dart', 'class Base { final value = 1; }\n');
      write('$project/lib/unindexed.dart', 'class OutsideConfiguredRoots {}\n');

      final report = await impact(4);
      expect(report['status'], 'partial');
      expect(report['change_set'], {
        'source': 'git_worktree',
        'status': 'available',
        'path_count': 5,
      });
      expect(report['changed_paths'], [
        indexed('base'),
        {
          'path': 'lib/core/old_name.dart',
          'status': 'removed',
          'libraries': [],
        },
        {'path': 'lib/core/removed.dart', 'status': 'removed', 'libraries': []},
        indexed('renamed'),
        {'path': 'lib/unindexed.dart', 'status': 'unindexed', 'libraries': []},
      ]);
      expect(report['changed_libraries'], [node('base'), node('renamed')]);
      expect(report['direct'], [node('working')]);
      expect(report['transitive'], [node('direct'), node('screen')]);

      final sources = [
        {
          'path': 'lib/core/base.dart',
          'status': 'indexed',
          'declarations': [declaration('base', 'Base', 1)],
        },
        {
          'path': 'lib/core/renamed.dart',
          'status': 'indexed',
          'declarations': [declaration('renamed', 'Moved', 1)],
        },
        {
          'path': 'lib/unindexed.dart',
          'status': 'unindexed',
          'declarations': [],
        },
      ];
      git(['add', '.']);
      git(['commit', '-qm', 'Move and remove fixture sources']);
      final committed = await impact(4, base: base, baseSnapshot: snapshot);
      expect(
        committed['historical_impact'],
        containsPair('status', 'resolved'),
      );
      final committedEvidence = declarationEvidence(
        await impact(
          4,
          base: base,
          baseSnapshot: snapshot,
          includeDeclarations: true,
        ),
        committed,
      );
      expect(committedEvidence['status'], 'partial');
      expect(committedEvidence['sources'], sources);
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
    timeout: const Timeout(Duration(minutes: 1)),
  );

  test('reports unavailable Git evidence without inferring impact', () async {
    Directory(absolute(project)).createSync(recursive: true);

    final report = await impact(4);
    expect(report['status'], 'unavailable');
    expect(
      report['change_set'],
      allOf(
        containsPair('source', 'git_worktree'),
        containsPair('status', 'unavailable'),
      ),
    );
    for (final field in [
      'changed_paths',
      'changed_libraries',
      'direct',
      'transitive',
    ]) {
      expect(report[field], isEmpty, reason: field);
    }
    final evidence = declarationEvidence(
      await impact(4, includeDeclarations: true),
      report,
    );
    expect(evidence['status'], 'unavailable');
    expect(evidence['sources'], isEmpty);
  });
}

bool _gitAvailable() {
  try {
    return Process.runSync('git', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
