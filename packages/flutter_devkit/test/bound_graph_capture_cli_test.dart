import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test(
    'binds a graph capture to source bytes, Git revision and analyzer inputs',
    () async {
      final scratch = Directory.systemTemp.createTempSync(
        'devkit-bound-graph-',
      );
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

      const coreRegistry = '.devkit/registry/core';
      const packageConfig = '.dart_tool/package_config.json';
      const lockfile = 'pubspec.lock';
      const trackedPath = 'lib/core/tracked.dart';
      const ignoredPath = 'lib/core/local.dart';
      const trackedText = 'class Tracked {}\n';
      const ignoredText = 'class Local {}\n';
      const baseConfig = '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/core]
''';
      write(
        '.gitignore',
        '/.dart_tool/\n/.devkit/\n/devkit.yaml\n/$lockfile\n/$ignoredPath\n'
            '/lib/core/added.dart\n/analysis_options.yaml\n/rules/\n',
      );
      final config = write('devkit.yaml', baseConfig);
      write(
        'pubspec.yaml',
        'name: bound_graph_fixture\nenvironment:\n  sdk: ^3.13.0\n',
      );
      write(
        packageConfig,
        jsonEncode({
          'configVersion': 2,
          'packages': [
            {
              'name': 'bound_graph_fixture',
              'rootUri': '../',
              'packageUri': 'lib/',
              'languageVersion': '3.13',
            },
          ],
        }),
      );
      final tracked = write(trackedPath, trackedText);
      final ignored = write(ignoredPath, ignoredText);
      git(['init', '-q']);
      git(['config', 'user.email', 'fixture@example.invalid']);
      git(['config', 'user.name', 'Fixture']);
      git(['config', 'commit.gpgsign', 'false']);
      git(['config', 'core.autocrlf', 'false']);
      git(['add', '.']);
      git(['commit', '-qm', 'Baseline']);
      final head = git(['rev-parse', 'HEAD']);

      await cli(['index', '--snapshot', 'baseline', '--include-git']);
      await cli(['index', '--snapshot', 'without_git']);
      final baseline = file('.devkit/registry/index/baseline.json');
      final baselineBytes = baseline.readAsBytesSync();
      final binding = {
        'id': 'baseline',
        'sha256': sha256.convert(baselineBytes).toString(),
        'head': head,
      };
      List<String> capture(String id, [String baseline = 'baseline']) => [
        'index',
        '--rebuild',
        '--snapshot',
        id,
        '--source-baseline',
        baseline,
      ];
      Future<Map<String, dynamic>> graph(String id) =>
          cli(['core', 'graph', '--snapshot', id]);

      const boundPath = '$coreRegistry/bound.json';
      final bound = file(boundPath);
      final preview = await cli([...capture('bound'), '--dry-run']);
      expect(preview['dry_run'], isTrue);
      expect(bound.existsSync(), isFalse);
      final applied = await cli(capture('bound'));
      expect(applied['dry_run'], isFalse);
      expect(applied['files'], [boundPath]);
      final boundBytes = bound.readAsBytesSync();
      expect(applied['sha256'], {
        boundPath: sha256.convert(boundBytes).toString(),
      });
      expect(applied['sha256'], preview['sha256']);
      Map<String, Object?> present(String path, String kind) {
        final bytes = file(path).readAsBytesSync();
        return {
          'path': path,
          'kind': kind,
          'status': 'present',
          'sha256': sha256.convert(bytes).toString(),
          'bytes': bytes.length,
        };
      }

      final analyzerInputs = {
        'status': 'available',
        'paths': [
          present(packageConfig, 'package_configuration'),
          {
            'path': 'analysis_options.yaml',
            'kind': 'analysis_options',
            'status': 'absent',
          },
          present('devkit.yaml', 'devkit_configuration'),
          {'path': lockfile, 'kind': 'dependency_lock', 'status': 'absent'},
          present('pubspec.yaml', 'package_manifest'),
        ],
      };
      expect(preview['analyzer_inputs'], analyzerInputs);
      expect(applied['analyzer_inputs'], analyzerInputs);
      final stored = jsonDecode(utf8.decode(boundBytes)) as Map;
      expect((stored['report'] as Map)['analyzer_inputs'], analyzerInputs);
      final capturedGraph = await graph('bound');
      expect(capturedGraph['analyzer_inputs'], analyzerInputs);
      expect(capturedGraph, isNot(contains('analyzer_input_comparison')));
      final metadata = capturedGraph['snapshot'] as Map;
      expect(metadata['schema_version'], 2);
      expect(metadata['source_baseline'], binding);
      expect(metadata['git'], {'status': 'clean', 'head': head});

      await cli(['core', 'graph', '--check-analyzer-inputs'], exitCode: 2);
      const checkBoundGraph = [
        'core',
        'graph',
        '--snapshot',
        'bound',
        '--check-current',
        '--check-analyzer-inputs',
      ];
      final matching = await cli(checkBoundGraph);
      expect(
        matching['analyzer_input_comparison'],
        containsPair('status', 'matching'),
      );
      expect(matching['analyzer_inputs'], analyzerInputs);

      final packageConfigFile = file(packageConfig);
      final originalPackageConfig = packageConfigFile.readAsStringSync();
      packageConfigFile.writeAsStringSync('$originalPackageConfig\n');
      try {
        expect(git(['status', '--porcelain']), isEmpty);
        final drift = await cli(checkBoundGraph, exitCode: 4);
        expect(
          drift['git_comparison'],
          containsPair('status', 'same_revision_clean'),
        );
        final comparison = drift['analyzer_input_comparison'] as Map;
        expect(comparison['status'], 'changed');
        expect(comparison['changed_paths'], [packageConfig]);
        expect(comparison['added_paths'], isEmpty);
        expect(comparison['removed_paths'], isEmpty);
        expect(comparison['unavailable_paths'], isEmpty);
        expect(drift['snapshot'], metadata);
        expect(drift['analyzer_inputs'], analyzerInputs);
        expect(drift['nodes'], capturedGraph['nodes']);
      } finally {
        packageConfigFile.writeAsStringSync(originalPackageConfig);
      }

      await cli(['index', '--rebuild', '--snapshot', 'unbound']);
      final unboundGraph = await graph('unbound');
      expect(unboundGraph['snapshot'], isNot(contains('source_baseline')));
      expect(unboundGraph, isNot(contains('analyzer_inputs')));
      final unboundComparison = await cli([
        'core',
        'graph',
        '--snapshot',
        'unbound',
        '--check-analyzer-inputs',
      ], exitCode: 4);
      expect(unboundComparison['analyzer_input_comparison'], {
        'status': 'unavailable',
        'reason': 'captured_inputs_unavailable',
      });
      expect(unboundComparison['snapshot'], unboundGraph['snapshot']);
      for (final field in [
        'roots',
        'nodes',
        'edges',
        'conditional_directives',
      ]) {
        expect(capturedGraph[field], unboundGraph[field]);
      }

      Future<void> expectBlocked(
        String id,
        String reason, {
        String source = 'baseline',
        Map<String, String> extraEnvironment = const {},
      }) async {
        final result = await cli(
          capture(id, source),
          exitCode: 4,
          extraEnvironment: extraEnvironment,
        );
        expect(result['blocked_reasons'], contains(reason));
        expect(file('$coreRegistry/$id.json').existsSync(), isFalse);
      }

      await expectBlocked(
        'no_git',
        'baseline_revision_unavailable',
        source: 'without_git',
      );

      // Keep Git and the indexed Dart files unchanged while the analyzer's
      // root options refer to a second include relative to its own directory.
      const rootOptions = 'analysis_options.yaml';
      const teamOptions = 'rules/team.yaml';
      const sharedOptions = 'rules/shared.yaml';
      write(rootOptions, 'include: $teamOptions\n');
      write(teamOptions, 'include: shared.yaml\n');
      final shared = write(
        sharedOptions,
        'analyzer:\n  errors:\n    dead_code: info\n',
      );
      final includedInputs = {
        'status': 'available',
        'paths': [
          for (final row in (analyzerInputs['paths'] as List).cast<Map>())
            if (row['path'] == rootOptions)
              {
                ...present(rootOptions, 'analysis_options'),
                'includes': [teamOptions],
              }
            else
              row,
          present(sharedOptions, 'analysis_options_include'),
          {
            ...present(teamOptions, 'analysis_options_include'),
            'includes': [sharedOptions],
          },
        ],
      };
      final included = await cli(capture('included'));
      expect(included['analyzer_inputs'], includedInputs);
      final includedFile = file('$coreRegistry/included.json');
      final includedBytes = includedFile.readAsBytesSync();
      final historical = await graph('included');
      expect(historical['analyzer_inputs'], includedInputs);
      expect((historical['snapshot'] as Map)['source_baseline'], binding);
      const checkIncluded = [
        'core',
        'graph',
        '--snapshot',
        'included',
        '--check-current',
        '--check-analyzer-inputs',
      ];
      expect(
        (await cli(checkIncluded))['analyzer_input_comparison'],
        containsPair('status', 'matching'),
      );
      for (final missing in [false, true]) {
        if (missing) {
          shared.deleteSync();
        } else {
          shared.writeAsStringSync(
            'analyzer:\n  errors:\n    dead_code: error\n',
          );
        }
        final checked = await cli(checkIncluded, exitCode: 4);
        expect(
          checked['git_comparison'],
          containsPair('status', 'same_revision_clean'),
        );
        expect(checked['analyzer_input_comparison'], {
          'status': missing ? 'unavailable' : 'changed',
          'added_paths': [],
          'removed_paths': [],
          'changed_paths': [if (!missing) sharedOptions],
          'unavailable_paths': [if (missing) sharedOptions],
        });
        expect(checked['analyzer_inputs'], includedInputs);
        expect(checked['snapshot'], historical['snapshot']);
        expect(checked['nodes'], historical['nodes']);
      }
      await expectBlocked('missing_include', 'analyzer_inputs_unavailable');
      expect(await graph('included'), historical);
      expect(includedFile.readAsBytesSync(), includedBytes);
      file(teamOptions).deleteSync();
      file(rootOptions).deleteSync();

      final unsafeLock = Directory(file(lockfile).path)..createSync();
      expect(git(['status', '--porcelain']), isEmpty);
      await expectBlocked(
        'unsafe_analyzer_input',
        'analyzer_inputs_unavailable',
      );
      unsafeLock.deleteSync();

      if (Platform.isLinux || Platform.isMacOS) {
        // Mutate an ignored input at the Git guard between observations.
        // This avoids timing a concurrent edit against analyzer resolution.
        final gitPath = await Process.run('sh', ['-c', 'command -v git']);
        expect(gitPath.exitCode, 0);
        final shimDir = Directory(p.join(scratch.path, 'shim'))..createSync();
        final shim = File(p.join(shimDir.path, 'git'))
          ..writeAsStringSync(r'''#!/bin/sh
if [ "$4" = status ] && [ ! -e pubspec.lock ]; then
  printf 'packages: {}\n' > pubspec.lock
fi
exec "$DEVKIT_TEST_REAL_GIT" "$@"
''');
        final chmod = await Process.run('chmod', ['+x', shim.path]);
        expect(chmod.exitCode, 0, reason: chmod.stderr as String);
        await expectBlocked(
          'changed_analyzer_input',
          'analyzer_inputs_changed',
          extraEnvironment: {
            'PATH': '${shimDir.path}:${gitEnvironment['PATH']}',
            'DEVKIT_TEST_REAL_GIT': (gitPath.stdout as String).trim(),
          },
        );
        expect(file(lockfile).readAsStringSync(), 'packages: {}\n');
        expect(git(['status', '--porcelain']), isEmpty);
        file(lockfile).deleteSync();
      }

      ignored.writeAsStringSync('class ChangedLocal {}\n');
      expect(git(['status', '--porcelain']), isEmpty);
      await expectBlocked('changed_bytes', 'source_fingerprint_mismatch');
      ignored.writeAsStringSync(ignoredText);

      final added = write('lib/core/added.dart', 'class Added {}\n');
      expect(git(['status', '--porcelain']), isEmpty);
      await expectBlocked('added_member', 'source_fingerprint_mismatch');
      added.deleteSync();

      tracked.writeAsStringSync('class DirtyTracked {}\n');
      expect(git(['status', '--porcelain']), isNotEmpty);
      await expectBlocked('dirty_revision', 'current_revision_mismatch');
      tracked.writeAsStringSync(trackedText);

      config.writeAsStringSync(baseConfig.replaceFirst('[lib/core]', '[lib]'));
      await expectBlocked('wrong_scope', 'scope_mismatch');
      config.writeAsStringSync(baseConfig);
      git(['commit', '--allow-empty', '-qm', 'Advance clean revision']);
      expect(git(['status', '--porcelain']), isEmpty);
      await expectBlocked('different_revision', 'current_revision_mismatch');

      config.writeAsStringSync('invalid: [\n');
      file(packageConfig).writeAsStringSync('ignored package config changed\n');
      ignored.deleteSync();
      expect(await graph('bound'), capturedGraph);
      expect(bound.readAsBytesSync(), boundBytes);
      expect(baseline.readAsBytesSync(), baselineBytes);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
