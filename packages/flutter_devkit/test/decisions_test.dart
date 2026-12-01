import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/changes.dart';
import 'package:flutter_devkit/src/decisions.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late Project project;
  late DecisionService decisions;

  File write(String path, String content) {
    final file = File(p.joinAll([root.path, ...path.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
    return file;
  }

  Map<String, String> plan(Map<String, Object?> document) {
    write('incoming.yaml', jsonEncode(document));
    return decisions.add('incoming.yaml');
  }

  void add(Map<String, Object?> document) {
    CreateFiles(project).apply(plan(document));
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit decision fixture ');
    project = Project.find(path: root.path);
    decisions = DecisionService(project);
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('plans a normalized, append-only record and inspects its rationale', () {
    const destination = '.devkit/decisions/ADR-001.yaml';
    final source = write('incoming/adapter.yaml', '''
# Record from the architecture review.
schema_version: 1
id: ADR-001
title: Reuse the adapter
date: 2026-11-30
status: proposed
context: Calls already go through a shared adapter.
decision: Reuse the shared adapter.
rationale: One integration boundary simplifies maintenance.
alternatives: [Give each feature its own adapter.]
related: [ADR-003]
links:
  rules: [shared-adapter]
  skills: [.devkit/skills/review-adapters/SKILL.md]
  templates: [feature/list]
  features: [catalog/properties]
''');
    final draft = decisions.add('incoming/adapter.yaml');
    expect(draft.keys, [destination]);
    expect(draft.values.single, isNot(contains('# Record')));
    expect(decisions.list(), isEmpty);
    expect(Directory(p.join(root.path, '.devkit')).existsSync(), isFalse);

    CreateFiles(project).apply(draft);
    expect(decisions.list(), [
      {
        'id': 'ADR-001',
        'title': 'Reuse the adapter',
        'date': '2026-11-30',
        'status': 'proposed',
        'path': destination,
      },
    ]);
    final details = decisions.inspect('ADR-001');
    expect(details['context'], 'Calls already go through a shared adapter.');
    expect(details['decision'], 'Reuse the shared adapter.');
    expect(
      details['rationale'],
      'One integration boundary simplifies maintenance.',
    );
    expect(details['alternatives'], ['Give each feature its own adapter.']);
    expect(details['related'], ['ADR-003']);
    expect(details['supersedes'], isEmpty);
    expect(details['links'], {
      'rules': ['shared-adapter'],
      'skills': ['.devkit/skills/review-adapters/SKILL.md'],
      'templates': ['feature/list'],
      'features': ['catalog/properties'],
    });
    expect(source.readAsStringSync(), startsWith('# Record'));

    expect(() => decisions.add('incoming/adapter.yaml'), throwsFormatException);
    expect(
      File(project.resolve(destination)).readAsStringSync(),
      draft[destination],
    );
  });

  test('resolves explicit generator links beside legacy template paths', () {
    write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators:
  receipt:
    content: 'class {{class_name}} {}'
    output: lib/receipts
    naming: '{{name}}.dart'
  invoice:
    template: templates/invoice.txt
    output: lib/invoices
    naming: '{{name}}.dart'
''');
    write('templates/invoice.txt', 'contents are outside link evidence');
    add({
      ..._record('ADR-001'),
      'links': {
        'templates': [
          'generator:receipt',
          'generator:invoice',
          'generator:unknown',
          'templates/invoice.txt',
        ],
      },
    });
    final inspection = decisions.inspect('ADR-001', verifyLinks: true);
    final verification = inspection['link_verification'] as Map;
    final references = verification['references'] as List;
    expect(verification['status'], 'partial');
    expect(references.map((row) => row['status']), [
      'resolved',
      'resolved',
      'unregistered',
      'resolved',
    ]);
    expect(references[0]['generator'], 'receipt');
    expect(references[0]['template_source'], 'inline');
    expect(references[1]['path'], 'templates/invoice.txt');
    expect(references[3], {
      'kind': 'templates',
      'reference': 'templates/invoice.txt',
      'status': 'resolved',
      'source': 'effective_generator_catalog',
    });
    expect(jsonEncode(verification), isNot(contains('contents are outside')));
    expect(decisions.inspect('ADR-001'), isNot(contains('link_verification')));

    expect(
      () => plan({
        ..._record('ADR-002'),
        'links': {
          'templates': ['generator:../receipt'],
        },
      }),
      throwsFormatException,
    );
  });

  test('searches decision text and links and reports results in ID order', () {
    add({..._record('ADR-1000'), 'context': 'Use shared CACHE adapters.'});
    add({
      ..._record('ADR-010'),
      'rationale': 'Using a cache improves latency.',
    });
    add({
      ..._record('ADR-002'),
      'status': 'rejected',
      'alternatives': ['Add an in-memory cache.'],
      'links': {
        'features': ['catalog/properties'],
      },
    });
    write('.devkit/decisions/README.md', 'Local documentation.');
    final expected = ['ADR-002', 'ADR-010', 'ADR-1000'];
    expect(decisions.list().map((item) => item['id']), expected);
    expect(decisions.search(' CaChE ').map((item) => item['id']), expected);
    expect(decisions.search('CATALOG/PROPERTIES').single['id'], 'ADR-002');
    expect(decisions.search('rejected').single['id'], 'ADR-002');
    expect(decisions.search('unmatched'), isEmpty);
    expect(() => decisions.search('  '), throwsFormatException);
    expect(() => decisions.inspect('ADR-999'), throwsFormatException);
  });

  test(
    'derives supersession from accepted successors, leaving history intact',
    () {
      const original = '.devkit/decisions/ADR-001.yaml';
      add(_record('ADR-001'));
      final previous = File(project.resolve(original)).readAsStringSync();
      add({
        ..._record('ADR-002'),
        'date': '2026-12-01',
        'supersedes': ['ADR-001'],
      });
      add({
        ..._record('ADR-003'),
        'date': '2026-12-02',
        'supersedes': ['ADR-002'],
      });

      final details = decisions.inspect('ADR-001');
      expect(details['status'], 'superseded');
      expect(details['recorded_status'], 'accepted');
      expect(details['superseded_by'], 'ADR-002');
      expect(decisions.inspect('ADR-002')['superseded_by'], 'ADR-003');
      expect(decisions.inspect('ADR-003')['status'], 'accepted');
      expect(decisions.search('superseded').map((item) => item['id']), [
        'ADR-001',
        'ADR-002',
      ]);
      expect(File(project.resolve(original)).readAsStringSync(), previous);
    },
  );

  test(
    'rejects missing, unaccepted, backdated, and competing supersession',
    () {
      add(_record('ADR-001'));
      add({..._record('ADR-002'), 'status': 'proposed'});
      add({
        ..._record('ADR-003'),
        'supersedes': ['ADR-001'],
      });
      for (final document in [
        {
          ..._record('ADR-004'),
          'supersedes': ['ADR-999'],
        },
        {
          ..._record('ADR-004'),
          'supersedes': ['ADR-002'],
        },
        {
          ..._record('ADR-004'),
          'supersedes': ['ADR-001'],
        },
        {
          ..._record('ADR-004'),
          'supersedes': ['ADR-003'],
          'date': '2026-11-29',
        },
        {
          ..._record('ADR-004'),
          'supersedes': ['ADR-003'],
          'status': 'proposed',
        },
      ]) {
        expect(
          () => plan(document),
          throwsFormatException,
          reason: '$document',
        );
      }
      expect(decisions.list(), hasLength(3));
    },
  );

  test('reports conflicts in independently recorded history', () {
    add(_record('ADR-001'));
    add({
      ..._record('ADR-002'),
      'supersedes': ['ADR-001'],
    });
    final conflict = write(
      '.devkit/decisions/ADR-003.yaml',
      jsonEncode({
        ..._record('ADR-003'),
        'supersedes': ['ADR-001'],
      }),
    );
    expect(
      () => decisions.inspect('ADR-001'),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('both ADR-002 and ADR-003'),
        ),
      ),
    );
    conflict.deleteSync();
    write(
      '.devkit/decisions/ADR-001.yaml',
      jsonEncode({
        ..._record('ADR-001'),
        'supersedes': ['ADR-002'],
      }),
    );
    expect(
      decisions.list,
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('cycle'),
        ),
      ),
    );
  });

  test('rejects malformed manifests and unsafe link references', () {
    for (final invalid in <Map<String, Object?>>[
      {'schema_version': 2},
      {'schema_version': 1.0},
      {'id': 'adr-001'},
      {'id': 'ADR-000'},
      {'id': 'ADR-0001'},
      {'id': '../ADR-001'},
      {'date': '2026-02-29'},
      {'date': '2026-11-30T00:00:00Z'},
      {'status': 'superseded'},
      {'context': '  '},
      {'decision': 42},
      {'rationale': null},
      {'alternatives': null},
      {
        'related': ['ADR-001'],
      },
      {
        'related': ['ADR-002', 'ADR-002'],
      },
      {
        'links': {
          'other': ['catalog'],
        },
      },
      {
        'links': {
          'rules': ['read-only', 'read-only'],
        },
      },
      {
        'links': {
          'features': ['../private'],
        },
      },
      {
        'links': {
          'features': ['.git/config'],
        },
      },
      {
        'links': {
          'skills': ['https://example.com/skill'],
        },
      },
      {'unknown': []},
    ]) {
      expect(
        () => plan({..._record('ADR-001'), ...invalid}),
        throwsFormatException,
        reason: '$invalid',
      );
    }
    write('duplicate.yaml', 'id: ADR-001\nid: ADR-002');
    expect(() => decisions.add('duplicate.yaml'), throwsFormatException);
    expect(() => decisions.add('../outside.yaml'), throwsFormatException);
    expect(() => decisions.inspect('../ADR-001'), throwsFormatException);
    expect(decisions.list(), isEmpty);
  });

  test('reports manifest naming conflicts rather than hiding them', () {
    final mismatch = write(
      '.devkit/decisions/ADR-001.yaml',
      jsonEncode(_record('ADR-002')),
    );
    expect(decisions.list, throwsFormatException);
    expect(() => decisions.inspect('ADR-001'), throwsFormatException);
    mismatch.deleteSync();
    add(_record('ADR-001'));
    write('.devkit/decisions/ADR-001.yml', jsonEncode(_record('ADR-001')));
    expect(decisions.list, throwsFormatException);
  });

  test('rejects oversized text after expanding YAML aliases', () {
    final text = 'a' * (1024 * 1024);
    final aliases = List.filled(17, '*text').join(', ');
    write('expanded.yaml', 'context: &text $text\nalternatives: [$aliases]');
    expect(
      () => decisions.add('expanded.yaml'),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('Expanded ADR text exceeds the document size limit'),
        ),
      ),
    );
    expect(decisions.list(), isEmpty);
  });

  test('rejects likely credentials without disclosing their values', () {
    final token = 'ghp_${List.filled(36, 'x').join()}';
    final docs = [
      {'context': 'Authorization: Bearer $token'},
      {'decision': 'password: possible_secret'},
      {'rationale': 'See https://user:possible_secret@example.com.'},
      {
        'links': {
          'rules': ['policies/$token'],
        },
      },
    ];
    final error = isA<FormatException>().having(
      (error) => error.message,
      'message',
      allOf(isNot(contains(token)), isNot(contains('possible_secret'))),
    );
    for (final document in docs) {
      expect(() => plan({..._record('ADR-001'), ...document}), throwsA(error));
    }
    write('bad.yaml', 'rationale: ["$token"');
    expect(() => decisions.add('bad.yaml'), throwsA(error));
    expect(() => decisions.add('$token.yaml'), throwsA(error));
    expect(decisions.list(), isEmpty);
  });

  test(
    'rejects symbolic links on import, discovery, and reference paths',
    () {
      final source = write('incoming.yaml', jsonEncode(_record('ADR-001')));
      Link(p.join(root.path, 'linked.yaml')).createSync(source.path);
      expect(() => decisions.add('linked.yaml'), throwsFormatException);
      expect(
        () => plan({
          ..._record('ADR-001'),
          'links': {
            'skills': ['linked.yaml'],
          },
        }),
        throwsFormatException,
      );
      final directory = Directory(project.resolve('.devkit/decisions'))
        ..createSync(recursive: true);
      Link(p.join(directory.path, 'ADR-001.yaml')).createSync(source.path);
      expect(decisions.list, throwsFormatException);
      expect(() => decisions.inspect('ADR-001'), throwsFormatException);
    },
    skip: Platform.isWindows
        ? 'Creating symbolic links requires privileges.'
        : false,
  );
}

Map<String, Object?> _record(String id) => {
  'schema_version': 1,
  'id': id,
  'title': 'Architecture decision $id',
  'date': '2026-11-30',
  'status': 'accepted',
  'context': 'The application has a shared integration boundary.',
  'decision': 'Use the shared integration boundary.',
  'rationale': 'The shared adapter has an existing test suite.',
  'alternatives': <String>[],
};
