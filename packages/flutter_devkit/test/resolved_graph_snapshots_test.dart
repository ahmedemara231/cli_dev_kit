import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/analyzer_inputs.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:flutter_devkit/src/resolved_graph_snapshots.dart';
import 'package:flutter_devkit/src/source_fingerprints.dart';
import 'package:flutter_devkit/src/source_snapshots.dart';
import 'package:test/test.dart';

typedef _Row = Map<String, Object?>;

void main() {
  late Directory root;
  late Project project;
  late ResolvedGraphSnapshots snapshots;
  final baseline = '1' * 40;
  final digest = 'a' * 64;
  const source = 'lib/core/service.dart';
  const library = 'package:fixture/core/service.dart';

  _Row unit(String id) => {
    'source': source,
    'library_uri': id,
    'library_dependencies': ['dart:core'],
    'library_exports': <String>[],
    'evidence': 'resolved',
  };

  _Row preview({
    String? head,
    String? baseHead,
    List<_Row>? units,
    List<String> selected = const [source],
    _Row? graphSnapshot,
  }) => {
    'status': 'available',
    'mode': 'resolved_graph_preview',
    'plan': {
      'refresh': {'id': 'refresh', 'schema_version': 1, 'sha256': digest},
      'base_snapshot': {
        'id': 'base',
        'sha256': digest,
        'head': baseHead ?? baseline,
      },
      'graph_snapshot':
          graphSnapshot ??
          {
            'id': 'base_graph',
            'schema_version': 2,
            'sha256': digest,
            'git': {'status': 'clean', 'head': baseline},
          },
      'head': head ?? '2' * 40,
      'roots': ['lib/core'],
      'removed_paths': <String>[],
    },
    'selected_paths': selected,
    'proposal': {
      'library_units': units ?? [unit(library)],
      'graph': {'conditional_directives': <_Row>[]},
    },
  };

  _Row predecessor() => {
    'id': 'prior_refresh',
    'schema_version': 1,
    'sha256': digest,
    'kind': 'resolved_refresh',
    'head': baseline,
  };

  _Row boundPreview(Object? analyzerInputs) {
    final report = preview();
    final plan = report['plan'] as _Row;
    (plan['graph_snapshot'] as _Row)['source_baseline'] = plan['base_snapshot'];
    return {...report, 'analyzer_inputs': analyzerInputs};
  }

  File saveRecord(MapEntry<String, String> entry) =>
      File(project.resolve(entry.key))
        ..createSync(recursive: true)
        ..writeAsStringSync(entry.value);

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-graph-snapshot');
    project = Project.find(path: root.path);
    snapshots = ResolvedGraphSnapshots(project);
    addTearDown(() => root.deleteSync(recursive: true));
  });

  test('compares distinct path membership and content mismatches', () async {
    const absent = 'lib/core/absent.dart';
    const unexpected = 'lib/core/unexpected.dart';
    final head = '2' * 40;
    final sources = SourceSnapshots(project);
    File save(String path, String contents) => File(project.resolve(path))
      ..createSync(recursive: true)
      ..writeAsStringSync(contents);
    void saveRecord(Map<String, String> record) {
      final entry = record.entries.single;
      save(entry.key, entry.value);
    }

    save(source, 'class Edited {}\n');
    save(unexpected, 'class Unexpected {}\n');
    saveRecord(
      sources.create(
        'candidate',
        await SourceFingerprints(project).initial(['lib/core']),
        git: {'status': 'clean', 'head': head},
      ),
    );
    final report = preview(
      units: [
        unit(library),
        {
          ...unit('package:fixture/core/absent.dart'),
          'source': absent,
          'evidence': 'carried',
        },
      ],
    );
    final plan = report['plan'] as _Row;
    final refresh = sources.createRefresh('refresh', {
      'status': 'available',
      'comparison': <String, Object?>{
        'snapshot': plan['base_snapshot'],
        'change_set': <String, Object?>{'base': baseline, 'head': head},
        'current_roots': ['lib/core'],
      },
      'proposed_paths': [
        {'path': absent, 'sha256': 'b' * 64, 'bytes': 5, 'evidence': 'carried'},
        {
          'path': source,
          'sha256': 'c' * 64,
          'bytes': 7,
          'evidence': 'observed',
        },
      ],
    });
    saveRecord(refresh);
    plan['refresh'] = {
      'id': 'refresh',
      'schema_version': 1,
      'sha256': sha256.convert(utf8.encode(refresh.values.single)).toString(),
    };
    saveRecord(snapshots.create('saved', report));

    final inspected = snapshots.compareBaseline('saved', 'candidate');
    expect(inspected['status'], 'partial');
    final differences = inspected['baseline_comparison'] as Map;
    expect(differences['status'], 'incompatible');
    expect(differences['blocked_reasons'], [
      'baseline_membership_mismatch',
      'baseline_fingerprint_mismatch',
    ]);
    expect(differences['missing_paths'], [absent]);
    expect(differences['unexpected_paths'], [unexpected]);
    expect(differences['changed_paths'], [source]);
    final withUnits = snapshots.compareBaseline(
      'saved',
      'candidate',
      includeLibraryUnits: true,
    );
    expect(
      withUnits.remove('library_units'),
      unorderedEquals((report['proposal'] as Map)['library_units'] as List),
    );
    expect(withUnits, inspected);
    expect(
      snapshots.compareBaseline('saved', 'missing')['baseline_comparison'],
      containsPair('blocked_reasons', ['candidate_baseline_unavailable']),
    );
  });

  test('reads a derived graph reference without following its predecessor', () {
    final reference = predecessor();
    final entry = snapshots
        .create('next', preview(graphSnapshot: reference))
        .entries
        .single;
    File(project.resolve(entry.key))
      ..createSync(recursive: true)
      ..writeAsStringSync(entry.value);

    final report = snapshots.inspect('next', includeLibraryUnits: true);
    expect(report['graph_snapshot'], reference);
    expect(report.containsKey('analyzer_inputs'), isFalse);
    expect(
      (jsonDecode(entry.value) as Map).containsKey('analyzer_inputs'),
      isFalse,
    );
    expect(report.remove('library_units'), [unit(library)]);
    expect(report, snapshots.inspect('next'));
  });

  test('round-trips analyzer input evidence and a digest-bound successor', () {
    final input = File(project.resolve('analysis_options.yaml'))
      ..writeAsStringSync('include: shared.yaml\n');
    final included = File(project.resolve('shared.yaml'))
      ..writeAsStringSync('analyzer: {}\n');
    final observed = AnalyzerInputs(project).observe();
    expect((observed['paths'] as List).last['path'], 'shared.yaml');
    final captured = snapshots.create('first', boundPreview(observed));
    final reordered = {
      ...observed,
      'paths': (observed['paths'] as List).reversed.toList(),
    };
    expect(snapshots.create('first', boundPreview(reordered)), captured);
    final first = captured.entries.single;
    final firstFile = saveRecord(first);
    final record = jsonDecode(first.value) as Map;
    expect(record['schema_version'], 1);
    expect(record['analyzer_inputs'], observed);

    included.deleteSync();
    input.writeAsStringSync('changed worktree bytes\n');
    final inspected = snapshots.inspect('first');
    final provenance = inspected['snapshot'] as _Row;
    expect(inspected['analyzer_inputs'], observed);
    expect(
      provenance['sha256'],
      sha256.convert(utf8.encode(first.value)).toString(),
    );

    final reference = {
      ...provenance,
      'kind': 'resolved_refresh',
      'head': inspected['head'],
    };
    final second = snapshots
        .create('second', {
          ...preview(
            graphSnapshot: reference,
            baseHead: inspected['head'] as String,
            head: '3' * 40,
          ),
          'analyzer_inputs': observed,
        })
        .entries
        .single;
    saveRecord(second);
    firstFile.deleteSync();
    final successor = snapshots.inspect('second');
    expect(successor['analyzer_inputs'], observed);
    expect(successor['graph_snapshot'], reference);
  });

  test(
    'rejects malformed analyzer inputs and evidence from unbound captures',
    () {
      final observed = AnalyzerInputs(project).observe();
      final invalid = isA<FormatException>().having(
        (error) => error.message,
        'message',
        'Invalid or unavailable resolved graph snapshot.',
      );
      expect(
        () => snapshots.create('unbound', {
          ...preview(),
          'analyzer_inputs': observed,
        }),
        throwsA(invalid),
      );
      expect(
        () => snapshots.create('missing', boundPreview(null)),
        throwsA(invalid),
      );
      final entry = snapshots
          .create('tampered', boundPreview(observed))
          .entries
          .single;
      final stored = jsonDecode(entry.value) as Map;
      (stored['analyzer_inputs'] as Map)['paths'] = [
        {'path': '/private/unselected.yaml', 'contents': 'redact this'},
      ];
      saveRecord(MapEntry(entry.key, jsonEncode(stored)));
      expect(() => snapshots.inspect('tampered'), throwsA(invalid));
    },
  );

  test('rejects malformed saved graph predecessor descriptors', () {
    final reference = predecessor();
    final invalid = isA<FormatException>().having(
      (error) => error.message,
      'message',
      'Invalid or unavailable resolved graph snapshot.',
    );
    for (final descriptor in [
      {...reference, 'schema_version': 1.0},
      {...reference, 'kind': 'unknown_source'},
      {
        ...reference,
        'git': {'status': 'clean', 'head': baseline},
      },
      {...reference, 'id': '../private'},
      {...reference, 'id': 'con'},
      {...reference, 'sha256': 'A' * 64},
      {...reference, 'head': '2' * 40},
      {...reference, 'head': 'f' * 39},
    ]) {
      expect(
        () => snapshots.create('next', preview(graphSnapshot: descriptor)),
        throwsA(invalid),
      );
    }
    final entry = snapshots
        .create('next', preview(graphSnapshot: reference))
        .entries
        .single;
    final stored = jsonDecode(entry.value) as Map;
    (stored['graph_snapshot'] as Map).remove('head');
    File(project.resolve(entry.key))
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(stored));
    expect(() => snapshots.inspect('next'), throwsA(invalid));
  });

  test('prepares exact graph bytes and normalizes recorded identities', () {
    const canonical = 'package:fixture/core/a%20b.dart';
    final plan = snapshots.create(
      'eligible',
      preview(units: [unit('package:fixture/core/a b.dart')]),
    );
    final equivalent = snapshots.create(
      'eligible',
      preview(units: [unit(canonical)]),
    );
    expect(plan, equivalent);
    final entry = plan.entries.single;
    final record = File(project.resolve(entry.key));
    expect(record.existsSync(), isFalse);
    record.parent.createSync(recursive: true);
    record.writeAsStringSync(entry.value);

    final evidence = snapshots.inspect('eligible');
    expect(evidence['status'], 'available');
    expect(evidence['selected_paths'], [source]);
    expect(evidence['unit_evidence'], [
      {'source': source, 'library_uri': canonical, 'evidence': 'resolved'},
    ]);
    expect((evidence['graph'] as Map)['nodes'], [
      {
        'id': canonical,
        'sources': [source],
      },
    ]);
    expect(jsonEncode(evidence), isNot(contains(root.path)));
  });

  test('bounds active and retired membership independently', () {
    final maxFiles = SourceFingerprints.inventoryLimits['max_files']!;
    const retired = 'lib/core/retired.dart';
    Map<String, String> record(int count) {
      final paths = [for (var i = 0; i < count; i++) 'lib/core/unit_$i.dart'];
      final report = preview(
        units: [
          for (final path in paths)
            {...unit('package:fixture/${path.substring(4)}'), 'source': path},
        ],
        selected: paths,
      );
      (report['plan'] as _Row)['removed_paths'] = [retired];
      return snapshots.create('replacement', report);
    }

    final result = jsonDecode(record(maxFiles).values.single) as Map;
    expect(result['library_units'], hasLength(maxFiles));
    expect(result['removed_paths'], [retired]);
    expect(() => record(maxFiles + 1), throwsFormatException);
  });

  test('rejects contradictory provenance and aliased duplicate units', () {
    expect(
      () => snapshots.create('eligible', preview(head: baseline)),
      throwsFormatException,
    );
    expect(() => snapshots.create('con', preview()), throwsFormatException);
    expect(
      () => snapshots.create(
        'eligible',
        preview(
          units: [
            unit('package:fixture/core/a b.dart'),
            unit('package:fixture/core/a%20b.dart'),
          ],
        ),
      ),
      throwsFormatException,
    );
    expect(
      () => snapshots.create('eligible', preview(selected: [])),
      throwsFormatException,
    );
  });

  test('refuses oversized or linked records with a static diagnostic', () {
    final location = snapshots.create('bounded', preview()).entries.single;
    final record = File(project.resolve(location.key));
    record.parent.createSync(recursive: true);
    final file = record.openSync(mode: FileMode.write);
    try {
      file.truncateSync(maxProjectDocumentBytes + 1);
    } finally {
      file.closeSync();
    }
    final diagnostic = isA<FormatException>().having(
      (error) => error.message,
      'message',
      'Invalid or unavailable resolved graph snapshot.',
    );
    expect(() => snapshots.inspect('bounded'), throwsA(diagnostic));

    if (!Platform.isWindows) {
      final target = File(project.resolve('unselected.json'))
        ..writeAsStringSync(location.value);
      record.deleteSync();
      Link(record.path).createSync(target.path);
      expect(() => snapshots.inspect('bounded'), throwsA(diagnostic));
    }
  });
}
