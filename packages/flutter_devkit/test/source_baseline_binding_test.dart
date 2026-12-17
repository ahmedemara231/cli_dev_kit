import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/analyzer_inputs.dart';
import 'package:flutter_devkit/src/core_snapshots.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:flutter_devkit/src/resolved_graph_snapshots.dart';
import 'package:test/test.dart';

typedef _Row = Map<String, Object?>;

void main() {
  const source = 'lib/core/state.dart';
  const library = 'package:fixture/core/state.dart';
  final baseHead = '1' * 40;
  final head = '2' * 40;
  final git = {'status': 'clean', 'head': baseHead};
  final reference = {'id': 'source_base', 'sha256': 'a' * 64, 'head': baseHead};
  final unit = {
    'source': source,
    'library_uri': library,
    'library_dependencies': ['dart:core'],
    'library_exports': <String>[],
  };
  final report = {
    'roots': ['lib/core'],
    'symbols': <_Row>[],
    'roles': <_Row>[],
    'findings': <_Row>[],
    'limitations': <String>[],
    'library_units': [unit],
  };
  final bindingDiagnostic = isA<FormatException>().having(
    (error) => error.message,
    'message',
    'Invalid core snapshot source baseline binding.',
  );
  late Project project;
  late CoreSnapshots core;

  setUp(() {
    final root = Directory.systemTemp.createTempSync('devkit-source-binding');
    addTearDown(() => root.deleteSync(recursive: true));
    project = Project.find(path: root.path);
    core = CoreSnapshots(project);
  });

  File save(Map<String, String> files) {
    final entry = files.entries.single;
    final file = File(project.resolve(entry.key));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(entry.value);
  }

  Map<String, String> bound(String id) => core.create(
    id,
    report,
    includeGraph: true,
    git: git,
    sourceBaseline: reference,
  );

  test('captures explicit source provenance without changing legacy bytes', () {
    for (final includeGraph in [false, true]) {
      final legacy = core.create(
        'legacy',
        report,
        includeGraph: includeGraph,
        git: git,
      );
      expect(
        core.create(
          'legacy',
          {
            ...report,
            'source_baseline': {'arbitrary': 'value'},
            'analyzer_inputs': {'arbitrary': 'value'},
          },
          includeGraph: includeGraph,
          git: git,
        ),
        legacy,
      );
      save(legacy);
      expect(
        core.graph('legacy')['snapshot'],
        isNot(contains('source_baseline')),
      );
      expect(core.graph('legacy'), isNot(contains('analyzer_inputs')));
    }

    final file = save(bound('bound'));
    final stored = jsonDecode(file.readAsStringSync()) as Map;
    expect(stored['schema_version'], 2);
    expect((stored['report'] as Map)['source_baseline'], reference);
    final graph = core.graph('bound');
    expect(graph['status'], 'available');
    expect(graph['snapshot'], containsPair('source_baseline', reference));
    expect(core.file('bound', source)['snapshot'], graph['snapshot']);
    expect(core.lookup('bound', 'missing')['snapshot'], graph['snapshot']);
  });

  test('requires exact source binding and valid captured analyzer inputs', () {
    final evidence = AnalyzerInputs(project).observe();
    for (final includeGraph in [false, true]) {
      expect(
        () => core.create(
          'unbound',
          report,
          includeGraph: includeGraph,
          git: git,
          analyzerInputs: evidence,
        ),
        throwsFormatException,
      );
    }

    final file = save(
      core.create(
        'with_inputs',
        report,
        includeGraph: true,
        git: git,
        sourceBaseline: reference,
        analyzerInputs: evidence,
      ),
    );
    expect(core.graph('with_inputs')['analyzer_inputs'], evidence);
    final stored = jsonDecode(file.readAsStringSync()) as Map;
    final graphReport = stored['report'] as Map;
    graphReport['analyzer_inputs'] = {...evidence, 'paths': []};
    file.writeAsStringSync(jsonEncode(stored));
    expect(() => core.graph('with_inputs'), throwsFormatException);

    graphReport['analyzer_inputs'] = evidence;
    graphReport.remove('source_baseline');
    file.writeAsStringSync(jsonEncode(stored));
    expect(() => core.graph('with_inputs'), throwsFormatException);
  });

  test('refuses malformed and contradictory binding evidence', () {
    for (final (includeGraph, graphGit) in [
      (false, git),
      (true, null),
      (true, {...git, 'status': 'dirty'}),
      (true, {...git, 'head': head}),
    ]) {
      expect(
        () => core.create(
          'invalid',
          report,
          includeGraph: includeGraph,
          git: graphGit,
          sourceBaseline: reference,
        ),
        throwsA(bindingDiagnostic),
      );
    }
    final file = save(bound('modified'));
    final stored = jsonDecode(file.readAsStringSync()) as Map;
    final graphReport = stored['report'] as Map;
    graphReport['source_baseline'] = {...reference, 'id': '../private_input'};
    file.writeAsStringSync(jsonEncode(stored));
    expect(() => core.graph('modified'), throwsA(bindingDiagnostic));
  });

  test('retains matching source provenance in saved resolved refreshes', () {
    save(bound('base_graph'));
    final graph = core.graph('base_graph')['snapshot'] as _Row;
    final plan = {
      'refresh': {'id': 'refresh', 'schema_version': 1, 'sha256': 'b' * 64},
      'base_snapshot': reference,
      'graph_snapshot': graph,
      'head': head,
      'roots': ['lib/core'],
      'removed_paths': <String>[],
    };
    final preview = {
      'status': 'available',
      'mode': 'resolved_graph_preview',
      'plan': plan,
      'selected_paths': [source],
      'proposal': {
        'library_units': [
          {...unit, 'evidence': 'resolved'},
        ],
        'graph': {'conditional_directives': <_Row>[]},
      },
    };
    final resolved = ResolvedGraphSnapshots(project);
    final file = save(resolved.create('merged', preview));
    expect(resolved.inspect('merged')['graph_snapshot'], graph);

    final contradicting = {...reference, 'sha256': 'c' * 64};
    expect(
      () => resolved.create('invalid', {
        ...preview,
        'plan': {...plan, 'base_snapshot': contradicting},
      }),
      throwsFormatException,
    );
    final stored = jsonDecode(file.readAsStringSync()) as Map;
    stored['base_snapshot'] = contradicting;
    file.writeAsStringSync(jsonEncode(stored));
    expect(() => resolved.inspect('merged'), throwsFormatException);
  });
}
