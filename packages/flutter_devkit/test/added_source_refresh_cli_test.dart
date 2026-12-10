import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test(
    'refreshes tracked source additions, Dart parts, and removals',
    () async {
      const package = 'added_source_fixture';
      const cold = 'lib/core/cold.dart';
      const helper = 'lib/core/helper.dart';
      const reader = 'lib/core/reader.dart';
      const part = 'lib/core/reader_part.dart';
      const retired = 'lib/core/retired.dart';
      const screen = 'lib/core/screen.dart';
      const unexpected = 'lib/core/local_unrecorded.dart';
      const linkedDirectory = 'lib/core/local_link';
      const lockfile = 'pubspec.lock';
      const selected = [helper, reader, part, screen];
      const registry = '.devkit/registry/index-resolved';
      final scratch = Directory.systemTemp.createTempSync('devkit-add-source-');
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

      String commit(String message) {
        git(['add', '-A']);
        git(['commit', '-qm', message]);
        return git(['rev-parse', 'HEAD']);
      }

      Future<Map<String, dynamic>> cli(
        List<String> arguments, {
        int exitCode = 0,
        Map<String, String> extraEnvironment = const {},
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
          environment: {...gitEnvironment, ...extraEnvironment},
          includeParentEnvironment: false,
        );
        expect(result.stderr, isEmpty);
        expect(result.exitCode, exitCode, reason: result.stdout as String);
        final document = jsonDecode(result.stdout as String) as Map;
        expect(document['exit_code'], exitCode);
        return (document['data'] as Map).cast<String, dynamic>();
      }

      write(
        '.gitignore',
        '/.dart_tool/\n/.devkit/\n/$unexpected\n/$linkedDirectory\n/$lockfile\n',
      );
      write('devkit.yaml', '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/core]
''');
      write('pubspec.yaml', 'name: $package\nenvironment:\n  sdk: ^3.13.0\n');
      write(
        '.dart_tool/package_config.json',
        jsonEncode({
          'configVersion': 2,
          'packages': [
            {
              'name': package,
              'rootUri': '../',
              'packageUri': 'lib/',
              'languageVersion': '3.13',
            },
          ],
        }),
      );
      write(cold, 'class Cold {}\n');
      write(reader, 'class Reader {}\n');
      write(retired, 'class Retired {}\n');
      write(screen, "import 'reader.dart';\nclass Screen extends Reader {}\n");
      git(['init', '-q']);
      git(['config', 'user.email', 'fixture@example.invalid']);
      git(['config', 'user.name', 'Fixture']);
      git(['config', 'commit.gpgsign', 'false']);
      git(['config', 'core.autocrlf', 'false']);
      final base = commit('Capture existing libraries');
      await cli(['index', '--snapshot', 'base', '--include-git']);
      final capture = await cli([
        'index',
        '--rebuild',
        '--snapshot',
        'graph',
        '--source-baseline',
        'base',
      ]);
      final analyzerInputs = capture['analyzer_inputs'] as Map;

      write(
        reader,
        "part 'reader_part.dart';\nclass Reader extends ReaderPart {}\n",
      );
      write(part, "part of 'reader.dart';\nclass ReaderPart {}\n");
      write(helper, 'class Helper {}\n');
      file(retired).deleteSync();
      final head = commit('Add an independent library and a part');
      await cli(['index', 'refresh', 'base', '--snapshot', 'refresh']);

      final plan = await cli([
        'index',
        'plan-resolved-refresh',
        'refresh',
        'graph',
      ]);
      expect(plan['status'], 'available');
      expect(plan['blocked_reasons'], isEmpty);
      expect(plan['base_head'], base);
      expect(plan['head'], head);
      expect(plan['added_paths'], [helper, part]);
      expect(plan['changed_paths'], [reader]);
      expect(plan['removed_paths'], [retired]);

      const command = ['index', 'reanalyze', 'refresh', 'graph'];
      final preview = await cli([...command, '--preview-graph']);
      expect(preview['plan'], plan);
      expect(preview['analyzer_inputs'], analyzerInputs);
      expect(preview['selected_paths'], selected);
      expect(preview['analysis'], containsPair('resolved_paths', selected));
      final proposal = preview['proposal'] as Map;
      final rebuilt = await cli(['core', 'graph']);
      expect(proposal['graph'], rebuilt);
      final units = (proposal['unit_evidence'] as List).cast<Map>();
      String library(String path) =>
          'package:$package/${p.posix.relative(path, from: 'lib')}';
      expect(units, [
        for (final path in [cold, ...selected])
          {
            'source': path,
            'library_uri': library(path == part ? reader : path),
            'evidence': path == cold ? 'carried' : 'resolved',
          },
      ]);

      const savedPath = '$registry/advanced.json';
      final saved = await cli([...command, '--snapshot', 'advanced']);
      final savedBytes = file(savedPath).readAsBytesSync();
      expect(saved['analyzer_inputs'], analyzerInputs);
      expect(saved['sha256'], {
        savedPath: sha256.convert(savedBytes).toString(),
      });
      final inspected = await cli([
        'index',
        'inspect-resolved-refresh',
        'advanced',
      ]);
      expect(inspected['graph'], rebuilt);
      expect(inspected['analyzer_inputs'], analyzerInputs);
      expect(inspected, isNot(contains('analyzer_input_comparison')));
      expect(inspected['unit_evidence'], units);
      expect(inspected['removed_paths'], [retired]);
      const checkSaved = [
        'index',
        'inspect-resolved-refresh',
        'advanced',
        '--check-analyzer-inputs',
      ];
      final matching = await cli(checkSaved);
      expect(
        matching['analyzer_input_comparison'],
        containsPair('status', 'matching'),
      );
      expect(matching['snapshot'], inspected['snapshot']);

      final extraFile = write(unexpected, 'class Unrecorded {}\n');
      try {
        expect(git(['status', '--porcelain']), isEmpty);
        final selectedOnly = await cli(command);
        expect(selectedOnly['status'], 'available');
        expect(selectedOnly['selected_paths'], selected);
        for (final suffix in const [
          ['--preview-graph'],
          ['--snapshot', 'blocked_membership'],
        ]) {
          final refused = await cli([...command, ...suffix], exitCode: 4);
          expect(
            refused['blocked_reasons'],
            contains('source_fingerprint_mismatch'),
          );
          expect(refused['fingerprint_mismatches'], [
            {'path': unexpected, 'status': 'unexpected_source'},
          ]);
          expect(refused, isNot(contains('proposal')));
        }
        expect(file('$registry/blocked_membership.json').existsSync(), isFalse);
      } finally {
        extraFile.deleteSync();
      }

      if (Platform.isLinux) {
        final outside = Directory(p.join(scratch.path, 'external'))
          ..createSync();
        final link = Link(file(linkedDirectory).path)..createSync(outside.path);
        try {
          expect(git(['status', '--porcelain']), isEmpty);
          final refused = await cli([
            ...command,
            '--snapshot',
            'blocked_link',
          ], exitCode: 4);
          expect(
            refused['blocked_reasons'],
            contains('source_inventory_incomplete'),
          );
          expect(refused['scope_findings'], [
            {'path': linkedDirectory, 'status': 'unsafe'},
          ]);
          expect(refused, isNot(contains('proposal')));
          expect(file('$registry/blocked_link.json').existsSync(), isFalse);
        } finally {
          link.deleteSync();
        }
      }

      await cli(['index', '--snapshot', 'next', '--include-git']);
      write(helper, 'class Helper { int count = 1; }\n');
      final nextHead = commit('Change the captured helper');
      await cli(['index', 'refresh', 'next', '--snapshot', 'next_refresh']);
      const chain = [
        'index',
        'reanalyze',
        'next_refresh',
        '--resolved-base',
        'advanced',
      ];
      final ignoredLock = write(lockfile, 'packages: {}\n');
      try {
        expect(git(['status', '--porcelain']), isEmpty);
        final drift = await cli(checkSaved, exitCode: 4);
        final comparison = drift['analyzer_input_comparison'] as Map;
        expect(comparison['status'], 'changed');
        expect(comparison['added_paths'], [lockfile]);
        expect(drift['analyzer_inputs'], analyzerInputs);
        expect(drift['graph'], inspected['graph']);

        final selectedOnly = await cli(chain);
        expect(selectedOnly['status'], 'available');
        expect(selectedOnly['selected_paths'], [helper]);
        expect(selectedOnly, isNot(contains('analyzer_inputs')));

        for (final suffix in const [
          ['--preview-graph'],
          ['--snapshot', 'drifted_inputs'],
        ]) {
          final refused = await cli([...chain, ...suffix], exitCode: 4);
          expect(
            refused['blocked_reasons'],
            contains('analyzer_inputs_changed'),
          );
          expect(refused, isNot(contains('proposal')));
        }
        expect(file('$registry/drifted_inputs.json').existsSync(), isFalse);
        expect(
          await cli(['index', 'inspect-resolved-refresh', 'advanced']),
          inspected,
        );
      } finally {
        ignoredLock.deleteSync();
      }
      final wrongType = Directory(ignoredLock.path)..createSync();
      try {
        final unreadable = await cli(checkSaved, exitCode: 4);
        final comparison = unreadable['analyzer_input_comparison'] as Map;
        expect(comparison['status'], 'unavailable');
        expect(comparison['unavailable_paths'], [lockfile]);

        final refused = await cli([...chain, '--preview-graph'], exitCode: 4);
        expect(
          refused['blocked_reasons'],
          contains('analyzer_inputs_unavailable'),
        );
        expect(refused, isNot(contains('proposal')));
      } finally {
        wrongType.deleteSync();
      }

      if (Platform.isLinux || Platform.isMacOS) {
        // Change an ignored input during the third Git guard, before saving.
        final gitPath = await Process.run('sh', ['-c', 'command -v git']);
        expect(gitPath.exitCode, 0);
        final shimDir = Directory(p.join(scratch.path, 'shim'))..createSync();
        final shim = File(p.join(shimDir.path, 'git'))
          ..writeAsStringSync(r'''#!/bin/sh
if [ "$4" = status ]; then
  count=0
  if [ -f "$DEVKIT_TEST_STATUS_COUNT" ]; then
    read -r count < "$DEVKIT_TEST_STATUS_COUNT"
  fi
  count=$((count + 1))
  printf '%s\n' "$count" > "$DEVKIT_TEST_STATUS_COUNT"
  if [ "$count" -eq 3 ]; then
    printf 'packages: {}\n' > pubspec.lock
  fi
fi
exec "$DEVKIT_TEST_REAL_GIT" "$@"
''');
        final chmod = await Process.run('chmod', ['+x', shim.path]);
        expect(chmod.exitCode, 0, reason: chmod.stderr as String);
        try {
          final refused = await cli(
            [...chain, '--snapshot', 'late_drift'],
            exitCode: 4,
            extraEnvironment: {
              'PATH': '${shimDir.path}:${gitEnvironment['PATH']}',
              'DEVKIT_TEST_REAL_GIT': (gitPath.stdout as String).trim(),
              'DEVKIT_TEST_STATUS_COUNT': p.join(shimDir.path, 'status-count'),
            },
          );
          expect(ignoredLock.readAsStringSync(), 'packages: {}\n');
          expect(git(['status', '--porcelain']), isEmpty);
          expect(
            refused['blocked_reasons'],
            contains('analyzer_inputs_changed'),
          );
          expect(refused, isNot(contains('proposal')));
          expect(file('$registry/late_drift.json').existsSync(), isFalse);
        } finally {
          if (ignoredLock.existsSync()) ignoredLock.deleteSync();
        }
      }

      const chainPath = '$registry/chained.json';
      final chained = await cli([...chain, '--snapshot', 'chained']);
      final chainBytes = file(chainPath).readAsBytesSync();
      expect(chained['analyzer_inputs'], analyzerInputs);
      expect(chained['sha256'], {
        chainPath: sha256.convert(chainBytes).toString(),
      });
      final chainInspection = await cli([
        'index',
        'inspect-resolved-refresh',
        'chained',
      ]);
      expect(chainInspection['analyzer_inputs'], analyzerInputs);
      expect(chainInspection['head'], nextHead);
      expect(chainInspection['selected_paths'], [helper]);

      await cli(['index', '--snapshot', 'final_base', '--include-git']);
      const malformed = 'lib/core/malformed.dart';
      write(malformed, 'class Malformed {\n');
      final malformedHead = commit('Add an unresolved source');
      await cli(['index', 'refresh', 'final_base', '--snapshot', 'malformed']);
      final refused = await cli([
        'index',
        'reanalyze',
        'malformed',
        '--resolved-base',
        'chained',
        '--snapshot',
        'invalid',
      ], exitCode: 4);
      final refusedPlan = refused['plan'] as Map;
      expect(refusedPlan['status'], 'available');
      expect(refusedPlan['head'], malformedHead);
      expect(refusedPlan['added_paths'], [malformed]);
      expect(refused['selected_paths'], [malformed]);
      expect(refused['blocked_reasons'], contains('scoped_analysis_partial'));
      expect(refused, isNot(contains('proposal')));
      expect(file('$registry/invalid.json').existsSync(), isFalse);
      expect(file(savedPath).readAsBytesSync(), savedBytes);
      expect(file(chainPath).readAsBytesSync(), chainBytes);
      expect(git(['status', '--porcelain']), isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 3)),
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
