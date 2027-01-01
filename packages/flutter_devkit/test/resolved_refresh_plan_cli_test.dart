import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/core_snapshots.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:flutter_devkit/src/source_fingerprints.dart';
import 'package:flutter_devkit/src/source_snapshots.dart';
import 'package:test/test.dart';

void main() {
  const roots = ['lib/core'];
  const base = '1111111111111111111111111111111111111111';
  const head = '2222222222222222222222222222222222222222';
  const changed = 'lib/core/state_part.dart';
  const removed = 'lib/core/gone.dart';
  const added = 'lib/core/new_file.dart';
  const library = 'package:fixture/core';
  const initialFiles = {
    'lib/core/barrel.dart': "export 'state.dart';\nexport 'gone.dart';\n",
    removed: 'class Gone {}\n',
    'lib/core/screen.dart':
        "import 'barrel.dart';\nclass Screen extends State {}\n",
    'lib/core/state.dart': "part 'state_part.dart';\n",
    changed: "part of 'state.dart';\nclass State {}\n",
  };

  late Directory directory;
  late Project project;
  late SourceSnapshots sources;
  late File baselineFile;

  File write(String relative, String contents) =>
      File(project.resolve(relative))
        ..createSync(recursive: true)
        ..writeAsStringSync(contents);

  File save(Map<String, String> files) {
    final entry = files.entries.single;
    return write(entry.key, entry.value);
  }

  Map<String, Object?> unit(
    String name, {
    String? source,
    List<String> imports = const [],
    List<String> exports = const [],
  }) => {
    'source': source ?? 'lib/core/$name.dart',
    'library_uri': '$library/$name.dart',
    'library_dependencies': imports,
    'library_exports': exports,
  };

  File saveGraph(
    String id, {
    List<String> graphRoots = roots,
    String graphHead = base,
    String gitStatus = 'clean',
    bool mapChanged = true,
    List<Map<String, Object?>> findings = const [],
    Map<String, Object?>? sourceBaseline,
  }) => save(
    CoreSnapshots(project).create(
      id,
      {
        'roots': graphRoots,
        'symbols': [],
        'roles': [],
        'findings': findings,
        'limitations': [],
        'library_units': [
          unit(
            'barrel',
            exports: ['$library/state.dart', '$library/gone.dart'],
          ),
          unit('gone'),
          unit('screen', imports: ['$library/barrel.dart']),
          unit('state'),
          if (mapChanged) unit('state', source: changed),
        ],
      },
      includeGraph: true,
      git: {'status': gitStatus, 'head': graphHead},
      sourceBaseline: sourceBaseline,
    ),
  );

  File saveRefresh(
    String id, {
    bool includeAdded = false,
    String recordedHead = head,
    String changedEvidence = 'observed',
  }) {
    final baseline = sources.inspect('base');
    final rows = (baseline['paths'] as List).cast<Map<String, Object?>>();
    Map<String, Object?> fingerprint(
      String path,
      String contents, {
      String evidence = 'observed',
    }) {
      final bytes = utf8.encode(contents);
      return {
        'path': path,
        'sha256': sha256.convert(bytes).toString(),
        'bytes': bytes.length,
        'evidence': evidence,
      };
    }

    final paths = [
      for (final row in rows)
        if (row['path'] == changed)
          fingerprint(
            changed,
            "part of 'state.dart';\nclass State { int n = 1; }\n",
            evidence: changedEvidence,
          )
        else if (row['path'] != removed)
          {
            for (final key in ['path', 'sha256', 'bytes']) key: row[key],
            'evidence': 'carried',
          },
      if (includeAdded) fingerprint(added, 'class NewFile {}\n'),
    ]..sort((a, b) => (a['path'] as String).compareTo(b['path'] as String));
    return save(
      sources.createRefresh(id, {
        'status': 'available',
        'comparison': <String, Object?>{
          'snapshot': baseline['snapshot'],
          'change_set': <String, Object?>{'base': base, 'head': recordedHead},
          'current_roots': roots,
        },
        'proposed_paths': paths,
      }),
    );
  }

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('devkit-resolved-refresh-');
    project = Project.find(path: directory.path);
    sources = SourceSnapshots(project);
    for (final entry in initialFiles.entries) {
      write(entry.key, entry.value);
    }
    final inventory = await SourceFingerprints(project).initial(roots);
    baselineFile = save(
      sources.create('base', inventory, git: {'status': 'clean', 'head': base}),
    );
    saveRefresh('refresh');
  });
  tearDown(() => directory.deleteSync(recursive: true));

  Future<Map<String, dynamic>> plan(
    String graph, {
    String refresh = 'refresh',
    int exitCode = 0,
    String? hiddenMarker,
  }) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      directory.path,
      '--json',
      '--offline',
      '--no-ai',
      'index',
      'plan-resolved-refresh',
      refresh,
      graph,
    ]);
    expect(errors.toString(), isEmpty);
    final document = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(code, exitCode, reason: output.toString());
    expect(document['exit_code'], exitCode);
    if (hiddenMarker != null) {
      expect(output.toString(), isNot(contains(hiddenMarker)));
    }
    return document['data'] as Map<String, dynamic>;
  }

  Map<String, Object?> node(String name, {List<String>? paths}) => {
    'id': '$library/$name.dart',
    'sources': paths ?? ['lib/core/$name.dart'],
  };

  test('requires a bound graph to match the exact recorded baseline', () async {
    final binding = {
      'id': 'base',
      'sha256': sha256.convert(baselineFile.readAsBytesSync()).toString(),
      'head': base,
    };
    saveGraph('bound', sourceBaseline: binding);
    final matched = await plan('bound');
    expect((matched['graph_snapshot'] as Map)['source_baseline'], binding);
    saveGraph('wrong', sourceBaseline: {...binding, 'sha256': 'a' * 64});
    final blocked = await plan('wrong', exitCode: 4);
    expect(blocked['status'], 'unavailable');
    expect(blocked['blocked_reasons'], ['graph_source_baseline_mismatch']);
    expect(blocked, isNot(contains('affected_libraries')));
  });

  test('plans resolved invalidation from the exact stored revision and source membership', () async {
    final graph = saveGraph('graph');
    final refreshFile = File(
      project.resolve('.devkit/registry/index-refresh/refresh.json'),
    );
    final originalGraph = graph.readAsBytesSync();
    final originalBase = baselineFile.readAsBytesSync();
    final originalRefresh = refreshFile.readAsBytesSync();
    Directory(project.resolve('lib')).deleteSync(recursive: true);
    const broken = 'profile: [unshared_current_configuration';
    final config = write('devkit.yaml', broken);

    final result = await plan(
      'graph',
      hiddenMarker: 'unshared_current_configuration',
    );
    expect(result['status'], 'available');
    expect(result['mode'], 'resolved_refresh_plan');
    expect(result['base_head'], base);
    expect(result['head'], head);
    expect(result['roots'], roots);
    expect(result['blocked_reasons'], isEmpty);
    expect(
      result['base_snapshot'],
      containsPair('sha256', sha256.convert(originalBase).toString()),
    );
    expect(result['refresh'], {
      'id': 'refresh',
      'schema_version': 1,
      'sha256': sha256.convert(originalRefresh).toString(),
    });
    expect(
      result['graph_snapshot'],
      containsPair('sha256', sha256.convert(originalGraph).toString()),
    );
    expect(result['added_paths'], isEmpty);
    expect(result['changed_paths'], [changed]);
    expect(result['removed_paths'], [removed]);
    expect(result['unmapped_paths'], isEmpty);
    expect(result['affected_libraries'], [
      node('gone'),
      node('state', paths: ['lib/core/state.dart', changed]),
    ]);
    expect(result['direct_dependents'], [node('barrel')]);
    expect(result['transitive_dependents'], [node('screen')]);
    expect(graph.readAsBytesSync(), originalGraph);
    expect(baselineFile.readAsBytesSync(), originalBase);
    expect(refreshFile.readAsBytesSync(), originalRefresh);
    expect(config.readAsStringSync(), broken);
    expect(Directory(project.resolve('lib')).existsSync(), isFalse);
  });

  test('plans observed additions and retains known candidates under partial coverage', () async {
    const hidden = 'unshared_graph_finding';
    saveGraph('complete');
    saveGraph('unmapped', mapChanged: false);
    saveGraph(
      'partial',
      findings: [
        {'source': 'lib/core/$hidden.dart', 'status': 'analysis_errors'},
      ],
    );
    saveRefresh('with_addition', includeAdded: true);

    final withAddition = await plan('complete', refresh: 'with_addition');
    expect(withAddition['status'], 'available');
    expect(withAddition['blocked_reasons'], isEmpty);
    expect(withAddition['added_paths'], [added]);
    expect(withAddition['unmapped_paths'], isEmpty);
    expect(withAddition['affected_libraries'], [
      node('gone'),
      node('state', paths: ['lib/core/state.dart', changed]),
    ]);

    final unmapped = await plan('unmapped', exitCode: 4);
    expect(unmapped['unmapped_paths'], [changed]);
    expect(unmapped['affected_libraries'], [node('gone')]);

    final withFinding = await plan(
      'partial',
      exitCode: 4,
      hiddenMarker: hidden,
    );
    expect(
      withFinding['affected_libraries'],
      withAddition['affected_libraries'],
    );
    for (final result in [unmapped, withFinding]) {
      expect(result['status'], 'partial');
      expect(result['blocked_reasons'], isNotEmpty);
    }
    for (final result in [withAddition, unmapped, withFinding]) {
      expect(result['changed_paths'], [changed]);
      expect(result['removed_paths'], [removed]);
      expect(result['direct_dependents'], [node('barrel')]);
      expect(result['transitive_dependents'], [node('screen')]);
    }
  });

  test(
    'withholds candidates for incompatible provenance, roots and digest',
    () async {
      saveGraph('wrong_revision', graphHead: head);
      saveGraph('dirty', gitStatus: 'dirty');
      saveGraph('wrong_roots', graphRoots: ['lib']);
      saveGraph('compatible');
      saveRefresh('conflicting_revision', recordedHead: base);
      saveRefresh('conflicting_carry', changedEvidence: 'carried');

      void expectUnavailable(Map<String, dynamic> result, String reason) {
        expect(result['status'], 'unavailable');
        expect(result['blocked_reasons'], contains(reason));
        for (final key in [
          'added_paths',
          'changed_paths',
          'removed_paths',
          'unmapped_paths',
          'affected_libraries',
          'direct_dependents',
          'transitive_dependents',
        ]) {
          expect(result, isNot(contains(key)));
        }
      }

      for (final (graph, reason) in [
        ('wrong_revision', 'graph_revision_mismatch'),
        ('dirty', 'graph_revision_mismatch'),
        ('wrong_roots', 'scope_mismatch'),
      ]) {
        expectUnavailable(await plan(graph, exitCode: 4), reason);
      }
      expectUnavailable(
        await plan('compatible', refresh: 'conflicting_revision', exitCode: 4),
        'same_revision_fingerprint_conflict',
      );
      expectUnavailable(
        await plan('compatible', refresh: 'conflicting_carry', exitCode: 4),
        'carried_fingerprint_mismatch',
      );
      baselineFile.writeAsStringSync('\n', mode: FileMode.append);
      expectUnavailable(
        await plan('compatible', exitCode: 4),
        'base_digest_mismatch',
      );
    },
  );
}
