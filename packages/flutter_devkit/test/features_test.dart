import 'dart:io';

import 'package:flutter_devkit/src/changes.dart';
import 'package:flutter_devkit/src/features.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late Project project;
  late FeatureService features;

  File write(String path, String contents) {
    final file = File(p.joinAll([root.path, ...path.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(contents);
    return file;
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit feature fixture ');
    project = Project.find(path: root.path);
    features = FeatureService(project);
  });

  tearDown(() => root.deleteSync(recursive: true));

  test(
    'reports partial lookup when the feature catalog scan is bounded',
    () async {
      final source = write('.devkit/features/catalog/properties.yaml', _spec);
      for (var i = 0; i < 4095; i++) {
        File(p.join(source.parent.path, 'unrelated_$i.txt')).createSync();
      }
      final report = await features.lookup('catalog/properties');
      expect(report['status'], 'partial');
      expect((report['coverage'] as Map)['finding_counts'], {
        'entry_budget_exceeded': 1,
      });
      expect(report['candidates'], isEmpty);
      expect(source.readAsStringSync(), _spec);
    },
  );

  test('imports validated requirements without treating them as evidence', () {
    write('incoming/properties.yaml', _spec);
    final plan = features.importSpec('incoming/properties.yaml');

    expect(plan.keys, ['.devkit/features/catalog/properties.yaml']);
    expect(plan.values.single, isNot(contains('# author comment')));
    expect(features.list(), isEmpty);
    expect(features.pending(), isEmpty);

    CreateFiles(project).apply(plan);
    expect(features.list(), [
      {
        'scope': 'catalog',
        'name': 'properties',
        'type': 'read',
        'path': '.devkit/features/catalog/properties.yaml',
        'status': 'verification_pending',
        'unknowns': 1,
        'pending_enhancements': 1,
      },
    ]);
    final stored = features.inspect('catalog', 'properties');
    expect(stored['status'], 'verification_pending');
    expect(stored['requirements'], ['List published properties.']);
    expect(stored['acceptance'], ['Display an empty state.']);
    expect(stored['unknowns'], ['Page size remains to be confirmed.']);
    expect(stored['design_refs'], [
      {
        'url': 'https://www.figma.com/design/a1b2c3/Property-List?node-id=1-2',
        'role': 'empty_state',
      },
    ]);
    expect(features.pending(), [
      {
        'scope': 'catalog',
        'name': 'properties',
        'id': 'adapt_ui',
        'area': 'ui',
        'reason': 'Confirm the reviewed layout before adapting the UI.',
        'required_inputs': ['Approved frame.'],
        'status': 'pending',
      },
    ]);
  });

  test('normalizes optional lists and sorts specifications by identity', () {
    for (final (scope, name) in [
      ('z_scope', 'one'),
      ('a_scope', 'two'),
      ('a_scope', 'one'),
    ]) {
      final document =
          '''
schema_version: 1
scope: $scope
name: $name
type: read
requirements: [List records.]
acceptance: [Show a list.]
''';
      write('incoming.yaml', document);
      CreateFiles(project).apply(features.importSpec('incoming.yaml'));
    }

    expect(features.list().map((row) => '${row['scope']}/${row['name']}'), [
      'a_scope/one',
      'a_scope/two',
      'z_scope/one',
    ]);
    final details = features.inspect('a_scope', 'one');
    expect(details['unknowns'], isEmpty);
    expect(details['pending_enhancements'], isEmpty);
    expect(details['design_refs'], isEmpty);
  });

  test('rejects unsupported schema, status, and malformed requirements', () {
    for (final document in [
      _spec.replaceFirst('schema_version: 1', 'schema_version: 2'),
      _spec.replaceFirst('schema_version: 1', 'schema_version: 1.0'),
      _spec.replaceFirst('name: properties', 'name: ../properties'),
      _spec.replaceFirst('scope: catalog', 'scope: con'),
      _spec.replaceFirst('type: read', 'type: 1'),
      _spec.replaceFirst(
        'requirements: [List published properties.]',
        'requirements: []',
      ),
      _spec.replaceFirst(
        'acceptance: [Display an empty state.]',
        'acceptance: ["  "]',
      ),
      '$_spec\nstatus: complete',
      '$_spec\nschema_version: 1',
      'schema_version: [',
    ]) {
      write('incoming.yaml', document);
      expect(
        () => features.importSpec('incoming.yaml'),
        throwsA(isA<FormatException>()),
        reason: document,
      );
    }
    expect(features.list(), isEmpty);
  });

  test('rejects detected credentials without disclosing their value', () {
    const token = 'ghp_abcdefghijklmnopqrstuvwxyz';
    final docs = [
      _spec.replaceFirst('type: read', 'type: $token'),
      _spec.replaceFirst(
        'List published properties.',
        '"Use Authorization: Bearer $token"',
      ),
      _spec.replaceFirst('Approved frame.', '"password: possible_secret"'),
      '$_spec\napi_key: $token',
      _spec.replaceFirst('node-id=1-2', 'access_token=$token'),
      _spec.replaceFirst('https://www.', 'https://user:password@www.'),
    ];
    for (final document in docs) {
      write('incoming.yaml', document);
      expect(
        () => features.importSpec('incoming.yaml'),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            allOf(isNot(contains(token)), isNot(contains('possible_secret'))),
          ),
        ),
      );
    }
    expect(features.list(), isEmpty);
  });

  test('only accepts supported HTTPS Figma references', () {
    const valid =
        'https://www.figma.com/design/a1b2c3/Property-List?node-id=1-2';
    for (final replacement in [
      'http://www.figma.com/design/a1b2c3',
      'https://www.figma.com.example.com/design/a1b2c3',
      'https://www.figma.com/proto/a1b2c3',
      'https://www.figma.com/design/a1b2c3?node-id=one-two',
      'https://www.figma.com/design/a1b2c3#node',
    ]) {
      write('incoming.yaml', _spec.replaceFirst(valid, replacement));
      expect(
        () => features.importSpec('incoming.yaml'),
        throwsA(isA<FormatException>()),
        reason: replacement,
      );
    }
  });

  test('rejects duplicate enhancement identities', () {
    write(
      'incoming.yaml',
      _spec.replaceFirst('design_refs:', '''
  - id: adapt_ui
    area: tests
    reason: Verify the approved layout.
design_refs:'''),
    );
    expect(
      () => features.importSpec('incoming.yaml'),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects reads outside the project and stored identity mismatches', () {
    expect(
      () => features.importSpec('../outside.yaml'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => features.inspect('../outside', 'properties'),
      throwsA(isA<FormatException>()),
    );
    write('.devkit/features/catalog/other.yaml', _spec);
    expect(
      () => features.inspect('catalog', 'other'),
      throwsA(isA<FormatException>()),
    );
    expect(features.list, throwsA(isA<FormatException>()));
  });

  test(
    'rejects file links on import and in the recorded feature directory',
    () {
      final source = write('incoming.yaml', _spec);
      Link(p.join(root.path, 'alias.yaml')).createSync(source.path);
      final scopeDirectory = Directory(
        p.join(root.path, '.devkit', 'features', 'catalog'),
      )..createSync(recursive: true);
      Link(p.join(scopeDirectory.path, 'properties.yaml'))
          .createSync(source.path);
      expect(
        () => features.importSpec('alias.yaml'),
        throwsA(isA<FormatException>()),
      );
      expect(features.list, throwsA(isA<FormatException>()));
    },
    skip: Platform.isWindows
        ? 'Windows link creation needs a developer-mode or privileged runner.'
        : false,
  );
}

const _spec = '''
# author comment
schema_version: 1
scope: catalog
name: properties
type: read
requirements: [List published properties.]
acceptance: [Display an empty state.]
unknowns: [Page size remains to be confirmed.]
pending_enhancements:
  - id: adapt_ui
    area: ui
    reason: Confirm the reviewed layout before adapting the UI.
    required_inputs: [Approved frame.]
design_refs:
  - url: https://www.figma.com/design/a1b2c3/Property-List?node-id=1-2
    role: empty_state
''';
