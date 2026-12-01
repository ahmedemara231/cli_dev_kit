import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test(
    'binds a graph capture to exact source bytes and a clean Git revision',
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
        final document = jsonDecode(result.stdout as String) as Map;
        expect(document['exit_code'], exitCode);
        return (document['data'] as Map).cast<String, dynamic>();
      }

      const coreRegistry = '.devkit/registry/core';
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
        '/.dart_tool/\n/.devkit/\n/devkit.yaml\n/$ignoredPath\n'
            '/lib/core/added.dart\n',
      );
      final config = write('devkit.yaml', baseConfig);
      write(
        'pubspec.yaml',
        'name: bound_graph_fixture\nenvironment:\n  sdk: ^3.13.0\n',
      );
      write(
        '.dart_tool/package_config.json',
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
      final capturedGraph = await graph('bound');
      final metadata = capturedGraph['snapshot'] as Map;
      expect(metadata['schema_version'], 2);
      expect(metadata['source_baseline'], binding);
      expect(metadata['git'], {'status': 'clean', 'head': head});

      await cli(['index', '--rebuild', '--snapshot', 'unbound']);
      final unboundGraph = await graph('unbound');
      expect(unboundGraph['snapshot'], isNot(contains('source_baseline')));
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
      }) async {
        final result = await cli(capture(id, source), exitCode: 4);
        expect(result['blocked_reasons'], contains(reason));
        expect(file('$coreRegistry/$id.json').existsSync(), isFalse);
      }

      await expectBlocked(
        'no_git',
        'baseline_revision_unavailable',
        source: 'without_git',
      );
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
      ignored.deleteSync();
      expect(await graph('bound'), capturedGraph);
      expect(bound.readAsBytesSync(), boundBytes);
      expect(baseline.readAsBytesSync(), baselineBytes);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
