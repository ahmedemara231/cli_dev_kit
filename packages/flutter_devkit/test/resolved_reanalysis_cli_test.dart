import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const barrel = 'lib/core/barrel.dart';
  const cold = 'lib/core/cold.dart';
  const retired = 'lib/core/retired.dart';
  const screen = 'lib/core/screen.dart';
  const state = 'lib/core/state.dart';
  const selected = [barrel, screen, state];
  const graphRecord = '.devkit/registry/core/graph.json';
  const resolvedRegistry = '.devkit/registry/index-resolved';
  const baseConfig = '''
schema_version: 1
profile: minimal
infrastructure_roots: [lib/core]
''';
  const command = ['index', 'reanalyze', 'refresh', 'graph'];
  const previewCommand = [...command, '--preview-graph'];
  const saveCommand = [...command, '--snapshot', 'merged'];
  const inspectCommand = ['index', 'inspect-resolved-refresh', 'merged'];

  test(
    'reanalyzes affected files and saves the merged graph at the clean revision',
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
        String? hiddenMarker,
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
        if (hiddenMarker != null) {
          expect(result.stdout, isNot(contains(hiddenMarker)));
        }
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
      const barrelText = '''
export 'state.dart'
    if (devkit.fixture.export_alt) 'package:reanalysis_fixture/core/state.dart';
''';
      const originalCold = '''
import 'dart:async' if (devkit.fixture.cold_alt) 'dart:collection';
class Cold {}
''';
      final barrelFile = write(barrel, barrelText);
      final coldFile = write(cold, originalCold);
      final retiredFile = write(retired, '''
import 'dart:math' if (devkit.fixture.retired_alt) 'dart:convert';
class Retired {}
''');
      write(screen, "import 'barrel.dart';\nclass Screen extends State {}\n");
      final stateFile = write(state, '''
import 'dart:convert' if (devkit.fixture.old_state_alt) 'dart:async';
class State {}
''');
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
      await cli([
        'index',
        '--rebuild',
        '--snapshot',
        'graph',
        '--source-baseline',
        'base',
      ]);
      await cli(['index', '--rebuild', '--snapshot', 'unbound']);
      const revised = '''
import 'dart:typed_data' if (devkit.fixture.new_state_alt) 'dart:collection';
class State { int count = 0; }
''';
      stateFile.writeAsStringSync(revised);
      retiredFile.deleteSync();
      git(['add', '-A']);
      git(['commit', '-qm', 'Change state and retire unrelated library']);
      final head = git(['rev-parse', 'HEAD']);
      await cli(['index', 'refresh', 'base', '--snapshot', 'refresh']);
      await cli(['index', '--snapshot', 'next', '--include-git']);
      const refreshPath = '.devkit/registry/index-refresh/refresh.json';
      const nextPath = '.devkit/registry/index/next.json';
      final records = {
        for (final path in [
          '.devkit/registry/index/base.json',
          graphRecord,
          refreshPath,
          nextPath,
        ])
          path: file(path).readAsBytesSync(),
      };

      final rebuilt = await cli(['core', 'graph']);
      final preview = await cli(previewCommand);
      expect(preview['mode'], 'resolved_graph_preview');
      expect(preview['status'], 'available');
      expect(preview['selected_paths'], selected);
      expect(preview['blocked_reasons'], isEmpty);
      final proposal = preview['proposal'] as Map;
      expect(proposal['graph'], rebuilt);
      expect(proposal['unit_evidence'], [
        for (final source in [barrel, cold, screen, state])
          {
            'source': source,
            'library_uri':
                'package:reanalysis_fixture/${p.posix.relative(source, from: 'lib')}',
            'evidence': source == cold ? 'carried' : 'resolved',
          },
      ]);
      final directives = (rebuilt['conditional_directives'] as List)
          .cast<Map>();
      expect(directives.map((entry) => entry['source']), [barrel, cold, state]);
      expect(directives.last['default_target'], 'dart:typed_data');
      expect(directives.last['alternatives'], [
        {
          'condition': 'devkit.fixture.new_state_alt',
          'target': 'dart:collection',
          'has_comparison': false,
        },
      ]);

      const mergedPath = '$resolvedRegistry/merged.json';
      final merged = file(mergedPath);
      final dryRun = await cli(['--dry-run', ...saveCommand]);
      expect(dryRun['snapshot'], 'merged');
      expect(dryRun['dry_run'], isTrue);
      expect(dryRun['files'], [mergedPath]);
      expect(dryRun['proposal'], proposal);
      expect(merged.existsSync(), isFalse);

      final saved = await cli(saveCommand);
      final mergedBytes = merged.readAsBytesSync();
      final mergedDigest = sha256.convert(mergedBytes).toString();
      expect(saved['dry_run'], isFalse);
      expect(saved['snapshot'], 'merged');
      expect(saved['files'], dryRun['files']);
      expect(saved['sha256'], {mergedPath: mergedDigest});
      expect(saved['sha256'], dryRun['sha256']);
      expect(saved['proposal'], proposal);
      await cli(saveCommand, exitCode: 2);
      expect(merged.readAsBytesSync(), mergedBytes);
      records[mergedPath] = mergedBytes;

      const protectedPath = '$resolvedRegistry/protected.json';
      config.writeAsStringSync(
        '$baseConfig'
        'protected_paths: [$protectedPath]\n',
      );
      final changedConfig = await cli([
        ...command,
        '--snapshot',
        'protected',
      ], exitCode: 4);
      expect(changedConfig['blocked_reasons'], ['analyzer_inputs_changed']);
      await cli([
        'index',
        'reanalyze',
        'refresh',
        'unbound',
        '--snapshot',
        'protected',
      ], exitCode: 2);
      expect(file(protectedPath).existsSync(), isFalse);
      config.writeAsStringSync(baseConfig);

      final historical = await cli(inspectCommand);
      expect(historical['status'], 'available');
      expect(historical['snapshot'], {
        'id': 'merged',
        'schema_version': 1,
        'sha256': mergedDigest,
      });
      final sourcePlan = preview['plan'] as Map;
      for (final key in [
        'refresh',
        'base_snapshot',
        'graph_snapshot',
        'head',
        'roots',
        'removed_paths',
      ]) {
        expect(historical[key], sourcePlan[key], reason: key);
      }
      expect(historical['selected_paths'], selected);
      expect(historical['graph'], rebuilt);
      expect(historical['unit_evidence'], proposal['unit_evidence']);

      const rejectedMarker = 'unshared_malformed_resolved_snapshot';
      final malformed = jsonDecode(utf8.decode(mergedBytes)) as Map;
      final malformedUnit = (malformed['library_units'] as List).first as Map;
      malformedUnit['source'] = '../$rejectedMarker.dart';
      write('$resolvedRegistry/malformed.json', jsonEncode(malformed));
      await cli(
        ['index', 'inspect-resolved-refresh', 'malformed'],
        exitCode: 2,
        hiddenMarker: rejectedMarker,
      );

      final legacyRecord =
          jsonDecode(utf8.decode(records[graphRecord]!)) as Map;
      expect(legacyRecord['schema_version'], 2);
      final legacyReport = legacyRecord['report'] as Map;
      expect(legacyReport.remove('conditional_directives'), hasLength(4));
      write('.devkit/registry/core/legacy.json', jsonEncode(legacyRecord));
      final unavailable = await cli([
        'index',
        'reanalyze',
        'refresh',
        'legacy',
        '--preview-graph',
      ], exitCode: 4);
      expect(unavailable['status'], 'partial');
      expect(
        unavailable['blocked_reasons'],
        contains('base_conditional_evidence_unavailable'),
      );
      expect(unavailable, isNot(contains('proposal')));

      final duplicateRecord =
          jsonDecode(utf8.decode(records[graphRecord]!)) as Map;
      final savedGraph = duplicateRecord['graph'] as Map;
      final units = (savedGraph['library_units'] as List).cast<Map>();
      final coldUnit = units.singleWhere((row) => row['source'] == cold);
      units.add({
        ...coldUnit,
        'library_uri': 'package:reanalysis_fixture/core/%63old.dart',
      });
      write(
        '.devkit/registry/core/duplicate.json',
        jsonEncode(duplicateRecord),
      );
      final duplicate = await cli([
        'index',
        'reanalyze',
        'refresh',
        'duplicate',
        '--preview-graph',
      ], exitCode: 4);
      expect(duplicate['blocked_reasons'], [
        'proposed_duplicate_unit_identity',
      ]);
      expect(duplicate, isNot(contains('proposal')));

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

      Future<Map<String, dynamic>> expectBlocked(
        String reason, {
        List<String> arguments = command,
      }) async {
        final blocked = await cli(arguments, exitCode: 4);
        expect(blocked['status'], 'partial');
        expect(blocked['blocked_reasons'], contains(reason));
        expect(blocked, isNot(contains('analysis')));
        return blocked;
      }

      final staleCarry = await expectBlocked(
        'source_fingerprint_mismatch',
        arguments: previewCommand,
      );
      expect(staleCarry['mode'], 'resolved_graph_preview');
      expect(staleCarry['fingerprint_mismatches'], [
        {'path': cold, 'status': 'changed'},
      ]);
      expect(staleCarry, isNot(contains('proposal')));
      final blockedSave = await expectBlocked(
        'source_fingerprint_mismatch',
        arguments: [...command, '--snapshot', 'blocked'],
      );
      expect(blockedSave, isNot(contains('proposal')));
      expect(file('$resolvedRegistry/blocked.json').existsSync(), isFalse);

      config.writeAsStringSync(baseConfig.replaceFirst('[lib/core]', '[lib]'));
      expect(git(['status', '--porcelain']), isEmpty);
      await expectBlocked('current_scope_mismatch');
      config.writeAsStringSync(baseConfig);

      git(['checkout', '--detach', '-q', base]);
      expect(git(['status', '--porcelain']), isEmpty);
      await expectBlocked('current_revision_mismatch');
      const brokenMarker = 'unshared_historical_current_config';
      config.writeAsStringSync('profile: [$brokenMarker\n');
      expect(await cli(inspectCommand, hiddenMarker: brokenMarker), historical);

      List<String> compareBaseline(String id) => [
        ...inspectCommand,
        '--check-baseline',
        id,
      ];
      final matched = await cli(
        compareBaseline('next'),
        hiddenMarker: brokenMarker,
      );
      final comparison = matched.remove('baseline_comparison') as Map;
      expect(matched, historical);
      expect(comparison['status'], 'compatible');
      expect(comparison['blocked_reasons'], isEmpty);
      const deltaFields = [
        'missing_paths',
        'unexpected_paths',
        'changed_paths',
      ];
      for (final field in deltaFields) {
        expect(comparison[field], isEmpty, reason: field);
      }
      final candidate = comparison['candidate'] as Map;
      expect(candidate['id'], 'next');
      expect(
        candidate['sha256'],
        sha256.convert(records[nextPath]!).toString(),
      );
      expect(candidate['git'], {'status': 'clean', 'head': head});

      final old = await cli(compareBaseline('base'), exitCode: 4);
      expect(old['graph'], historical['graph']);
      final wrongHead = old['baseline_comparison'] as Map;
      expect(wrongHead['status'], 'incompatible');
      expect(
        wrongHead['blocked_reasons'],
        contains('baseline_revision_mismatch'),
      );
      for (final field in deltaFields) {
        expect(wrongHead, isNot(contains(field)));
      }

      final refreshFile = file(refreshPath);
      final refreshBytes = records[refreshPath]!;
      refreshFile.writeAsBytesSync([...refreshBytes, 10]);
      try {
        final replaced = await cli(compareBaseline('next'), exitCode: 4);
        expect(replaced['graph'], historical['graph']);
        final invalid = replaced['baseline_comparison'] as Map;
        expect(invalid['status'], 'unavailable');
        expect(
          invalid['blocked_reasons'],
          contains('source_refresh_digest_mismatch'),
        );
        for (final field in deltaFields) {
          expect(invalid, isNot(contains(field)));
        }
      } finally {
        refreshFile.writeAsBytesSync(refreshBytes);
      }

      config.writeAsStringSync(baseConfig);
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
      expect(coldFile.readAsStringSync(), coldContent);
      coldFile.writeAsStringSync(originalCold);
      final stalePreview = await expectBlocked(
        'source_fingerprint_mismatch',
        arguments: previewCommand,
      );
      expect(stalePreview['mode'], 'resolved_graph_preview');
      expect(
        stalePreview['fingerprint_mismatches'],
        stale['fingerprint_mismatches'],
      );
      expect(stalePreview, isNot(contains('proposal')));
      expect(git(['rev-parse', 'HEAD']), head);
      expect(stateFile.readAsStringSync(), revised);
      expect(coldFile.readAsStringSync(), originalCold);
      expect(barrelFile.readAsStringSync(), modifiedBarrel);
      expect(retiredFile.readAsStringSync(), restoredRetired);

      barrelFile.writeAsStringSync(barrelText);
      retiredFile.deleteSync();
      stateFile.writeAsStringSync(
        revised.replaceFirst("'dart:typed_data'", "'dart:async'"),
      );
      git(['add', '--', state]);
      git(['commit', '-qm', 'Update state from the resolved refresh baseline']);
      final third = git(['rev-parse', 'HEAD']);
      await cli(['index', 'refresh', 'next', '--snapshot', 'later']);
      const laterPath = '.devkit/registry/index-refresh/later.json';
      records[laterPath] = file(laterPath).readAsBytesSync();

      const chainedPlanCommand = [
        'index',
        'plan-resolved-refresh',
        'later',
        '--resolved-base',
        'merged',
      ];
      config.writeAsStringSync('profile: [$brokenMarker\n');
      List<String> registryEntries() =>
          Directory(file('.devkit/registry').path)
              .listSync(recursive: true, followLinks: false)
              .map((entry) => entry.path)
              .toList()
            ..sort();
      final beforePlanning = registryEntries();
      final chained = await cli(chainedPlanCommand, hiddenMarker: brokenMarker);
      expect(chained['status'], 'available');
      expect(chained['blocked_reasons'], isEmpty);
      expect(chained['base_head'], head);
      expect(chained['head'], third);
      expect(chained['graph_snapshot'], {
        'id': 'merged',
        'sha256': mergedDigest,
        'schema_version': 1,
        'kind': 'resolved_refresh',
        'head': head,
      });
      expect(chained['base_compatibility'], comparison);
      expect(chained['changed_paths'], [state]);
      expect(chained['added_paths'], isEmpty);
      expect(chained['removed_paths'], isEmpty);
      Map<String, Object?> node(String source) => {
        'id':
            'package:reanalysis_fixture/${p.posix.relative(source, from: 'lib')}',
        'sources': [source],
      };
      expect(chained['affected_libraries'], [node(state)]);
      expect(chained['direct_dependents'], [node(barrel)]);
      expect(chained['transitive_dependents'], [node(screen)]);
      expect(registryEntries(), beforePlanning);

      config.writeAsStringSync(baseConfig);
      const chainedReanalysis = [
        'index',
        'reanalyze',
        'later',
        '--resolved-base',
        'merged',
      ];
      const chainedPath = '$resolvedRegistry/chained.json';
      final fullThirdGraph = await cli(['core', 'graph']);
      expect(fullThirdGraph, isNot(equals(rebuilt)));
      final chainedPreview = await cli([
        ...chainedReanalysis,
        '--preview-graph',
      ]);
      expect(chainedPreview['status'], 'available');
      expect(chainedPreview['plan'], chained);
      expect(chainedPreview['selected_paths'], selected);
      final chainedProposal = chainedPreview['proposal'] as Map;
      expect(chainedProposal['graph'], fullThirdGraph);
      expect(chainedProposal['unit_evidence'], proposal['unit_evidence']);
      expect(registryEntries(), beforePlanning);

      final chainedSave = await cli([
        ...chainedReanalysis,
        '--snapshot',
        'chained',
      ]);
      final chainedBytes = file(chainedPath).readAsBytesSync();
      final chainedDigest = sha256.convert(chainedBytes).toString();
      records[chainedPath] = chainedBytes;
      expect(chainedSave['files'], [chainedPath]);
      expect(chainedSave['sha256'], {chainedPath: chainedDigest});
      expect(chainedSave['proposal'], chainedProposal);
      final savedChain = await cli([
        'index',
        'inspect-resolved-refresh',
        'chained',
      ]);
      final chainSnapshot = savedChain['snapshot'] as Map;
      expect(chainSnapshot['id'], 'chained');
      expect(chainSnapshot['sha256'], chainedDigest);
      expect(savedChain['graph_snapshot'], chained['graph_snapshot']);
      expect(savedChain['base_snapshot'], chained['base_snapshot']);
      expect(savedChain['head'], third);
      expect(savedChain['graph'], fullThirdGraph);
      expect(savedChain['unit_evidence'], chainedProposal['unit_evidence']);
      expect(file(mergedPath).readAsBytesSync(), mergedBytes);
      final beforeRefusal = registryEntries();

      refreshFile.writeAsBytesSync([...refreshBytes, 10]);
      try {
        final blocked = await cli(chainedPlanCommand, exitCode: 4);
        expect(
          blocked['blocked_reasons'],
          contains('resolved_base_incompatible'),
        );
        final incompatible = blocked['base_compatibility'] as Map;
        expect(incompatible['status'], 'unavailable');
        expect(
          incompatible['blocked_reasons'],
          contains('source_refresh_digest_mismatch'),
        );
        for (final field in [
          'affected_libraries',
          'direct_dependents',
          'transitive_dependents',
        ]) {
          expect(blocked, isNot(contains(field)));
        }
        final blockedChainedSave = await cli([
          ...chainedReanalysis,
          '--snapshot',
          'blocked_chained',
        ], exitCode: 4);
        expect(blockedChainedSave, isNot(contains('proposal')));
        final blockedChainedPlan = blockedChainedSave['plan'] as Map;
        expect(
          blockedChainedPlan['blocked_reasons'],
          contains('resolved_base_incompatible'),
        );
        expect(
          file('$resolvedRegistry/blocked_chained.json').existsSync(),
          isFalse,
        );
      } finally {
        refreshFile.writeAsBytesSync(refreshBytes);
      }
      expect(git(['rev-parse', 'HEAD']), third);
      expect(git(['status', '--porcelain']), isEmpty);
      expect(registryEntries(), beforeRefusal);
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
