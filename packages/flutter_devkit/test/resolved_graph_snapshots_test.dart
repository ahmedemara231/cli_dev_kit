import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/project.dart';
import 'package:flutter_devkit/src/resolved_graph_snapshots.dart';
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
    List<_Row>? units,
    List<String> selected = const [source],
  }) => {
    'status': 'available',
    'mode': 'resolved_graph_preview',
    'plan': {
      'refresh': {'id': 'refresh', 'schema_version': 1, 'sha256': digest},
      'base_snapshot': {'id': 'base', 'sha256': digest, 'head': baseline},
      'graph_snapshot': {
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

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-graph-snapshot');
    project = Project.find(path: root.path);
    snapshots = ResolvedGraphSnapshots(project);
    addTearDown(() => root.deleteSync(recursive: true));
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
