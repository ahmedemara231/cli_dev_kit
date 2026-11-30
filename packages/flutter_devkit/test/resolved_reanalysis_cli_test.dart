import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const barrel = 'lib/core/barrel.dart';
  const cold = 'lib/core/cold.dart';
  const retired = 'lib/core/retired.dart';
  const screen = 'lib/core/screen.dart';
  const state = 'lib/core/state.dart';
  const selected = [barrel, screen, state];
  const baseConfig = '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/core]
''';
  const command = ['index', 'reanalyze', 'refresh', 'graph'];

  test(
    'reanalyzes only affected files at the observed clean revision',
    () async {
      final scratch = Directory.systemTemp.createTempSync('devkit-reanalysis-');
      addTearDown(() => scratch.deleteSync(recursive: true));
      final project = Directory(p.join(scratch.path, 'project'))..createSync();
      final executable = p.join(scratch.path, 'devkit.dill');
      final compiled = await Process.run(Platform.resolvedExecutable, [
        'compile',
        'kernel',
        'bin/devkit.dart',
        '-o',
        executable,
      ]);
      expect(
        compiled.exitCode,
        0,
        reason: '${compiled.stdout}\n${compiled.stderr}',
      );

      final gitEnvironment = {
        for (final entry in Platform.environment.entries)
          if (!entry.key.toUpperCase().startsWith('GIT_'))
            entry.key: entry.value,
        'GIT_CONFIG_NOSYSTEM': '1',
        'GIT_CONFIG_GLOBAL': Platform.isWindows ? 'NUL' : '/dev/null',
        'GIT_CEILING_DIRECTORIES': scratch.resolveSymbolicLinksSync(),
      };

      File file(String path) =>
          File(p.joinAll([project.path, ...path.split('/')]));

      File write(String path, String contents) => file(path)
        ..createSync(recursive: true)
        ..writeAsStringSync(contents);

      String git(List<String> arguments) {
        final result = Process.runSync(
          'git',
          arguments,
          workingDirectory: project.path,
          environment: gitEnvironment,
          includeParentEnvironment: false,
        );
        expect(result.exitCode, 0, reason: result.stderr as String);
        return (result.stdout as String).trim();
      }

      Future<Map<String, dynamic>> cli(
        List<String> arguments, {
        int exitCode = 0,
      }) async {
        final result = await Process.run(
          Platform.resolvedExecutable,
          [
            executable,
            '--project',
            project.path,
            '--json',
            '--offline',
            '--no-ai',
            ...arguments,
          ],
          environment: gitEnvironment,
          includeParentEnvironment: false,
        );
        expect(result.stderr, isEmpty);
        expect(result.exitCode, exitCode, reason: result.stdout as String);
        final document =
            jsonDecode(result.stdout as String) as Map<String, dynamic>;
        expect(document['exit_code'], exitCode);
        return document['data'] as Map<String, dynamic>;
      }

      write(
        '.gitignore',
        '/.dart_tool/\n/.devkit/\n/devkit.yaml\n/$barrel\n/$cold\n/$retired\n',
      );
      final config = write('devkit.yaml', baseConfig);
      write(
        'pubspec.yaml',
        'name: reanalysis_fixture\nenvironment:\n  sdk: ^3.13.0\n',
      );
      write(
        '.dart_tool/package_config.json',
        jsonEncode({
          'configVersion': 2,
          'packages': [
            {
              'name': 'reanalysis_fixture',
              'rootUri': '../',
              'packageUri': 'lib/',
              'languageVersion': '3.13',
            },
          ],
        }),
      );
      const barrelText = "export 'state.dart';\n";
      final barrelFile = write(barrel, barrelText);
      final coldFile = write(cold, 'class Cold {}\n');
      final retiredFile = write(retired, 'class Retired {}\n');
      write(screen, "import 'barrel.dart';\nclass Screen extends State {}\n");
      final stateFile = write(state, 'class State {}\n');
      git(['init', '-q']);
      git(['config', 'user.email', 'fixture@example.invalid']);
      git(['config', 'user.name', 'Fixture']);
      git(['config', 'commit.gpgsign', 'false']);
      git(['config', 'core.autocrlf', 'false']);
      git(['add', '.']);
      git(['add', '-f', retired]);
      git(['commit', '-qm', 'Baseline']);
      final base = git(['rev-parse', 'HEAD']);

      await cli(['index', '--snapshot', 'base', '--include-git']);
      await cli(['index', '--rebuild', '--snapshot', 'graph']);
      const revised = 'class State { int count = 0; }\n';
      stateFile.writeAsStringSync(revised);
      retiredFile.deleteSync();
      git(['add', '-A']);
      git(['commit', '-qm', 'Change state and retire unrelated library']);
      final head = git(['rev-parse', 'HEAD']);
      await cli(['index', 'refresh', 'base', '--snapshot', 'refresh']);
      final records = {
        for (final path in [
          '.devkit/registry/index/base.json',
          '.devkit/registry/core/graph.json',
          '.devkit/registry/index-refresh/refresh.json',
        ])
          path: file(path).readAsBytesSync(),
      };

      // This ignored source now fails analysis, and its old fingerprint no longer matches.
      const coldContent = 'class Cold {\n';
      coldFile.writeAsStringSync(coldContent);
      expect(git(['status', '--porcelain']), isEmpty);
      final result = await cli(command);
      expect(result['mode'], 'resolved_reanalysis');
      expect(result['status'], 'available');
      expect(result['selected_paths'], selected);
      expect(result['blocked_reasons'], isEmpty);
      final plan = result['plan'] as Map;
      expect(plan['base_head'], base);
      expect(plan['head'], head);
      expect(plan['changed_paths'], [state]);
      expect(plan['removed_paths'], [retired]);
      final analysis = result['analysis'] as Map;
      expect(analysis['resolved_paths'], selected);
      expect(analysis['counts'], {
        'libraries': 3,
        'source_files': 3,
        'public_declarations': 2,
      });
      expect(analysis['finding_counts'], isEmpty);

      Future<Map<String, dynamic>> expectBlocked(String reason) async {
        final blocked = await cli(command, exitCode: 4);
        expect(blocked['status'], 'partial');
        expect(blocked['blocked_reasons'], contains(reason));
        expect(blocked, isNot(contains('analysis')));
        return blocked;
      }

      config.writeAsStringSync(baseConfig.replaceFirst('[lib/core]', '[lib]'));
      expect(git(['status', '--porcelain']), isEmpty);
      await expectBlocked('current_scope_mismatch');
      config.writeAsStringSync(baseConfig);

      git(['checkout', '--detach', '-q', base]);
      expect(git(['status', '--porcelain']), isEmpty);
      await expectBlocked('current_revision_mismatch');
      git(['checkout', '--detach', '-q', head]);

      const modifiedBarrel = '$barrelText// Change ignored dependency\n';
      barrelFile.writeAsStringSync(modifiedBarrel);
      const restoredRetired = 'class RestoredRetired {}\n';
      retiredFile.writeAsStringSync(restoredRetired);
      expect(git(['status', '--porcelain']), isEmpty);
      final stale = await expectBlocked('source_fingerprint_mismatch');
      expect(stale['fingerprint_mismatches'], [
        {'path': barrel, 'status': 'changed'},
        {'path': retired, 'status': 'expected_removed'},
      ]);
      expect(git(['rev-parse', 'HEAD']), head);
      expect(stateFile.readAsStringSync(), revised);
      expect(coldFile.readAsStringSync(), coldContent);
      expect(barrelFile.readAsStringSync(), modifiedBarrel);
      expect(retiredFile.readAsStringSync(), restoredRetired);
      for (final entry in records.entries) {
        expect(file(entry.key).readAsBytesSync(), entry.value);
      }
    },
    timeout: const Timeout(Duration(minutes: 2)),
    skip: _gitAvailable() ? false : 'Git is unavailable.',
  );
}

bool _gitAvailable() {
  try {
    return Process.runSync('git', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
