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
    root = Directory.systemTemp.createTempSync('devkit-changed-validation-');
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

  void git(List<String> arguments) {
    final result = Process.runSync(
      'git',
      arguments,
      workingDirectory: root.path,
      environment: gitEnvironment,
      includeParentEnvironment: false,
    );
    expect(result.exitCode, 0, reason: result.stderr as String);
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

  Future<Map<String, dynamic>> validate(
    String project,
    List<String> flags,
    int expected,
  ) async {
    final result = await Process.run(
      Platform.resolvedExecutable,
      [
        executable,
        '--project',
        absolute(project),
        '--json',
        '--offline',
        '--no-ai',
        'validate',
        ...flags,
      ],
      environment: gitEnvironment,
      includeParentEnvironment: false,
    );
    expect(result.stderr, isEmpty);
    final report = jsonDecode(result.stdout as String) as Map<String, dynamic>;
    expect(result.exitCode, expected, reason: report.toString());
    expect(report['exit_code'], expected);
    return report['data'] as Map<String, dynamic>;
  }

  List<Map> findings(Map<String, dynamic> report) =>
      (report['findings'] as List).cast<Map>();

  Iterable<(Object?, Object?)> failures(Map<String, dynamic> report) =>
      findings(report)
          .where((finding) => finding['status'] == 'failed')
          .map((finding) => (finding['id'], finding['path']));

  void configure(String project) => write('$project/devkit.yaml', r'''
schema_version: 1
profile: minimal
rules:
  - id: PROTECTED
    severity: error
    enforcement: deterministic
    validator: protected_paths
    scope: [lib/protected/**]
    exceptions: [lib/protected/exception.dart]
    config:
      paths: [lib/**, lib/protected/**]
  - id: NAMING
    severity: error
    enforcement: deterministic
    validator: file_name_pattern
    scope: ['lib/**/*.dart']
    config:
      regex: '^[a-z][a-z_]*\.dart$'
  - id: IMPORTS
    severity: error
    enforcement: deterministic
    validator: forbidden_imports
    scope: [lib/**]
    config:
      uris: ['dart:io']
  - id: EXPORTS
    severity: error
    enforcement: deterministic
    validator: forbidden_exports
    scope: [lib/**]
    config:
      uri_prefixes: ['dart:async']
  - id: INHERITANCE
    severity: error
    enforcement: deterministic
    validator: forbidden_inheritance
    scope: [lib/**]
    config:
      types: [Blocked]
  - id: FORBIDDEN
    severity: error
    enforcement: deterministic
    validator: forbidden_paths
    config:
      paths: [lib/**/BadName.dart, lib/protected/Removed.dart, lib/protected/RenameMe.dart]
  - id: REQUIRED
    severity: error
    enforcement: deterministic
    validator: required_paths
    config:
      paths: [docs/policy.txt]
''');

  const project = 'packages/app';
  const changed = ['--changed-only'];
  const forbiddenImport = "import 'dart:io';\n";
  const forbiddenExport = "export 'dart:async';\n";
  const forbiddenInheritance = 'class Example extends Blocked {}\n';

  test(
    'uses Git changes within a nested project and preserves the index',
    () async {
      configure(project);
      write('$project/docs/policy.txt', 'Policy\n');
      write(
        '$project/lib/legacy/BadName.dart',
        forbiddenImport + forbiddenExport + forbiddenInheritance,
      );
      write(
        '$project/lib/protected/RenameMe.dart',
        '${forbiddenImport}int renamed = 1;\n',
      );
      write(
        '$project/lib/protected/Removed.dart',
        '${forbiddenImport}int removed = 1;\n',
      );
      write('$project/lib/protected/modified.dart', 'int staged = 0;\n');
      write('$project/lib/protected/exception.dart', 'int excepted = 0;\n');
      write('$project/lib/outside_scope.dart', 'int outside = 0;\n');
      write('packages/other/lib/protected/BadName.dart', 'int other = 0;\n');
      commitBaseline();

      Directory(absolute('$project/lib/renamed')).createSync();
      git([
        'mv',
        '$project/lib/protected/RenameMe.dart',
        '$project/lib/renamed/safe.dart',
      ]);
      write('$project/lib/renamed/safe.dart', 'int renamed = 2;\n');
      File(absolute('$project/lib/protected/Removed.dart')).deleteSync();
      write('$project/lib/protected/modified.dart', 'int staged = 1;\n');
      git(['add', '$project/lib/protected/modified.dart']);
      write('$project/lib/protected/exception.dart', 'int excepted = 1;\n');
      write('$project/lib/outside_scope.dart', 'int outside = 1;\n');
      write(
        '$project/lib/added/BadName.dart',
        forbiddenImport + forbiddenExport + forbiddenInheritance,
      );
      write('packages/other/lib/protected/BadName.dart', forbiddenImport);

      final index = File(absolute('.git/index'));
      final before = index.readAsBytesSync();
      final report = await validate(project, ['--fast', ...changed], 3);
      expect(report['mode'], 'fast');
      expect(
        report['change_set'],
        allOf(
          containsPair('source', 'git_worktree'),
          containsPair('status', 'available'),
          containsPair('path_count', 7),
        ),
      );
      expect(
        failures(report),
        unorderedEquals([
          ('PROTECTED', 'lib/protected/RenameMe.dart'),
          ('PROTECTED', 'lib/protected/Removed.dart'),
          ('PROTECTED', 'lib/protected/modified.dart'),
          ('NAMING', 'lib/added/BadName.dart'),
          ('IMPORTS', 'lib/added/BadName.dart'),
          ('EXPORTS', 'lib/added/BadName.dart'),
          ('INHERITANCE', 'lib/added/BadName.dart'),
          ('FORBIDDEN', 'lib/added/BadName.dart'),
        ]),
      );
      expect(
        findings(report)
            .singleWhere((finding) => finding['id'] == 'REQUIRED')['status'],
        'passed',
      );
      expect(index.readAsBytesSync(), before);
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test(
    'reports clean scoped checks as not applicable and checks required paths',
    () async {
      configure(project);
      write(
        '$project/lib/legacy/BadName.dart',
        forbiddenImport + forbiddenExport + forbiddenInheritance,
      );
      commitBaseline();

      final report = await validate(project, changed, 3);
      expect(
        report['change_set'],
        allOf(
          containsPair('status', 'available'),
          containsPair('path_count', 0),
        ),
      );
      expect(failures(report), [('REQUIRED', 'docs/policy.txt')]);
      final byRule = {
        for (final finding in findings(report))
          finding['id']: finding['status'],
      };
      for (final rule in [
        'NAMING',
        'IMPORTS',
        'EXPORTS',
        'INHERITANCE',
        'FORBIDDEN',
      ]) {
        expect(byRule[rule], 'not_applicable', reason: rule);
      }
      expect(byRule['PROTECTED'], 'passed');
    },
    skip: gitAvailable ? false : 'Git is unavailable.',
  );

  test(
    'reports missing Git evidence without expanding to the full project',
    () async {
      configure(project);
      write('$project/docs/policy.txt', 'Policy\n');
      write(
        '$project/lib/legacy/BadName.dart',
        forbiddenImport + forbiddenExport + forbiddenInheritance,
      );

      final changedReport = await validate(project, changed, 4);
      expect(
        changedReport['change_set'],
        allOf(
          containsPair('source', 'git_worktree'),
          containsPair('status', 'unavailable'),
        ),
      );
      expect(failures(changedReport), isEmpty);

      final baseline = await validate(project, [], 3);
      expect(baseline.containsKey('change_set'), isFalse);
      expect(
        findings(baseline)
            .singleWhere((finding) => finding['id'] == 'PROTECTED')['status'],
        'pending',
      );
      expect(
        failures(baseline),
        contains(('IMPORTS', 'lib/legacy/BadName.dart')),
      );
    },
  );

  test(
    'keeps partial change evidence alongside known protected failures',
    () async {
      configure(project);
      write('$project/docs/policy.txt', 'Policy\n');
      final protected = write(
        '$project/lib/protected/core.dart',
        'int core = 0;\n',
      );
      commitBaseline();

      write('$project/lib/odd:name.dart', forbiddenImport);
      final incomplete = await validate(project, changed, 4);
      expect(incomplete['change_set'], containsPair('status', 'partial'));
      expect(failures(incomplete), isEmpty);
      expect(jsonEncode(incomplete), isNot(contains('odd:name.dart')));

      protected.writeAsStringSync('int core = 1;\n');
      final knownFailure = await validate(project, changed, 3);
      expect(knownFailure['change_set'], containsPair('status', 'partial'));
      expect(failures(knownFailure), [
        ('PROTECTED', 'lib/protected/core.dart'),
      ]);
    },
    skip: !gitAvailable || Platform.isWindows
        ? 'Requires Git and a POSIX filename rejected by portable validation.'
        : false,
  );

  test('rejects combining deep and changed-only validation', () async {
    configure(project);
    await validate(project, ['--deep', ...changed], 2);
  });
}

bool _gitAvailable() {
  try {
    return Process.runSync('git', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
