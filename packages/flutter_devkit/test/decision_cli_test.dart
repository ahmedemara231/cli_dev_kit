import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-adr-cli-'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map<String, dynamic>> run(List<String> args, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--no-ai', '--offline', ...args]);
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(code, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    expect(errors.toString(), isEmpty);
    return result['data'] as Map<String, dynamic>;
  }

  void writeManifest(
    String name,
    String id, {
    String status = 'accepted',
    List<String> supersedes = const [],
    List<String> related = const [],
    Map<String, List<String>> links = const {},
  }) {
    File(p.join(root.path, name)).writeAsStringSync(
      jsonEncode({
        'schema_version': 1,
        'id': id,
        'title': 'Typed transport callbacks',
        'date': '2026-11-30',
        'status': status,
        'context': 'A generated list needs a data source.',
        'decision': 'Accept an application callback.',
        'rationale': 'The application already owns network access.',
        'alternatives': ['Add a network client to the generated UI.'],
        'supersedes': supersedes,
        'related': related,
        'links': links,
      }),
    );
  }

  Future<void> importFeature(String scope, String name) async {
    File(p.join(root.path, '$scope-$name.json')).writeAsStringSync(
      jsonEncode({
        'schema_version': 1,
        'scope': scope,
        'name': name,
        'type': 'read',
        'requirements': ['Read the list from the application.'],
        'acceptance': ['Show an empty state.'],
      }),
    );
    await run(['feature', 'import', '$scope-$name.json'], 0);
  }

  Map<String, String> projectContents() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): switch (entry) {
        File() => base64Encode(entry.readAsBytesSync()),
        Directory() => 'directory',
        Link() => entry.targetSync(),
        _ => throw StateError('Unexpected fixture entry type.'),
      },
  };

  void expectRuleEvidence(
    Map<String, dynamic> data,
    Map<String, String> rules,
  ) {
    final report = (data['decision'] as Map)['link_verification'] as Map;
    expect(
      report['status'],
      rules.values.every((status) => status == 'resolved')
          ? 'complete'
          : 'partial',
    );
    expect(report['references'], [
      for (final rule in rules.entries)
        {
          'kind': 'rules',
          'reference': rule.key,
          'status': rule.value,
          'source': 'effective_rule_catalog',
        },
    ]);
  }

  test('previews, records, searches and supersedes decisions', () async {
    await run(['init'], 0);
    writeManifest('initial.json', 'ADR-001');
    final preview = await run([
      'decision',
      'add',
      'initial.json',
      '--dry-run',
    ], 0);
    expect(preview['files'], ['.devkit/decisions/ADR-001.yaml']);
    expect((await run(['decision', 'list'], 0))['decisions'], isEmpty);

    final applied = await run(['decision', 'add', 'initial.json'], 0);
    expect(applied['sha256'], preview['sha256']);
    final initial = File(
      p.join(root.path, '.devkit', 'decisions', 'ADR-001.yaml'),
    );
    final original = initial.readAsStringSync();
    await run(['decision', 'add', 'initial.json'], 2);
    writeManifest('revised.json', 'ADR-002', supersedes: ['ADR-001']);
    await run(['decision', 'add', 'revised.json'], 0);
    expect(initial.readAsStringSync(), original);

    final searched = await run(['decision', 'search', 'SUPERSEDED'], 0);
    final decisions = searched['decisions'] as List;
    expect(decisions.single['id'], 'ADR-001');
    final inspected = await run(['decision', 'inspect', 'ADR-001'], 0);
    final record = inspected['decision'] as Map;
    expect(record['status'], 'superseded');
    expect(record['superseded_by'], 'ADR-002');
    expect(record['rationale'], 'The application already owns network access.');
    await run(['decision', 'inspect', 'ADR-999'], 2);
  });

  test('preserves configured decision storage protections', () async {
    await run(['init', '--protect', '.devkit/decisions'], 0);
    writeManifest('initial.json', 'ADR-001');
    await run(['decision', 'add', 'initial.json'], 2);
    expect((await run(['decision', 'list'], 0))['decisions'], isEmpty);
  });

  test(
    'optionally verifies exact local links without changing records',
    () async {
      await run(['init'], 0);
      await importFeature('catalog', 'inventory');
      writeManifest('proposed.json', 'ADR-001', status: 'proposed');
      await run(['decision', 'add', 'proposed.json'], 0);
      writeManifest(
        'accepted.json',
        'ADR-002',
        related: ['ADR-001'],
        links: {
          'features': ['catalog/inventory'],
        },
      );
      await run(['decision', 'add', 'accepted.json'], 0);

      final before = projectContents();
      const command = ['decision', 'inspect', 'ADR-002'];
      final recorded = (await run(command, 0))['decision'] as Map;
      expect(recorded, isNot(contains('link_verification')));
      final inspected =
          (await run([...command, '--verify-links'], 0))['decision'] as Map;
      final verification = inspected.remove('link_verification') as Map;
      expect(inspected, recorded);
      expect(verification['status'], 'complete');
      expect(
        verification['references'],
        unorderedEquals([
          {
            'kind': 'related',
            'reference': 'ADR-001',
            'status': 'resolved',
            'path': '.devkit/decisions/ADR-001.yaml',
          },
          {
            'kind': 'features',
            'reference': 'catalog/inventory',
            'status': 'resolved',
            'path': '.devkit/features/catalog/inventory.yaml',
          },
        ]),
      );
      await run(['decision', 'list', '--verify-links'], 2);
      expect(projectContents(), before);
    },
  );

  test(
    'reports unresolved link evidence without substituting other records',
    () async {
      await run(['init'], 0);
      await importFeature('warehouse', 'inventory');
      await importFeature('catalog', 'other');
      await importFeature('catalog', 'uppercase');
      final catalog = p.join(root.path, '.devkit', 'features', 'catalog');
      File(p.join(catalog, 'uppercase.yaml'))
          .renameSync(p.join(catalog, 'uppercase.tmp'))
          .renameSync(p.join(catalog, 'UPPERCASE.yaml'));
      File(p.join(root.path, '.devkit', 'features', 'catalog', 'broken.yaml'))
          .writeAsStringSync('scope: [unterminated\n');
      writeManifest(
        'partial.json',
        'ADR-001',
        related: ['ADR-999'],
        links: {
          'features': [
            'catalog/inventory',
            'inventory',
            'catalog/broken',
            'catalog/uppercase',
          ],
          'rules': ['inventory_rules'],
          'skills': ['inventory_skill'],
          'templates': ['inventory_template'],
        },
      );
      await run(['decision', 'add', 'partial.json'], 0);

      final before = projectContents();
      const command = ['decision', 'inspect', 'ADR-001'];
      await run(command, 0);
      final inspected =
          (await run([...command, '--verify-links'], 4))['decision'] as Map;
      final verification = inspected['link_verification'] as Map;
      expect(verification['status'], 'partial');
      final references = (verification['references'] as List).cast<Map>();
      expect(references, hasLength(8));
      expect(
        {
          for (final entry in references)
            (entry['kind'], entry['reference']): entry['status'],
        },
        {
          ('related', 'ADR-999'): 'missing',
          ('features', 'catalog/inventory'): 'missing',
          ('features', 'inventory'): 'invalid_scope',
          ('features', 'catalog/broken'): 'invalid_record',
          ('features', 'catalog/uppercase'): 'missing',
          ('rules', 'inventory_rules'): 'missing',
          ('skills', 'inventory_skill'): 'unsupported',
          ('templates', 'inventory_template'): 'unsupported',
        },
      );
      expect(references, everyElement(isNot(contains('path'))));
      expect(jsonEncode(verification), isNot(contains('unterminated')));
      expect(projectContents(), before);
    },
  );

  test(
    'reports a linked feature record without exposing its target',
    () async {
      await run(['init'], 0);
      await importFeature('catalog', 'linked');
      writeManifest(
        'linked.json',
        'ADR-001',
        links: {
          'features': ['catalog/linked'],
        },
      );
      await run(['decision', 'add', 'linked.json'], 0);

      final catalogPath = p.join(
        root.path,
        '.devkit',
        'features',
        'catalog',
        'linked.yaml',
      );
      final target = File(catalogPath)
          .renameSync(p.join(root.path, 'feature-target.yaml'));
      Link(catalogPath).createSync(target.path);
      final before = projectContents();

      final data = await run([
        'decision',
        'inspect',
        'ADR-001',
        '--verify-links',
      ], 4);
      final verification =
          (data['decision'] as Map)['link_verification'] as Map;
      expect(verification['references'], [
        {
          'kind': 'features',
          'reference': 'catalog/linked',
          'status': 'invalid_record',
        },
      ]);
      expect(jsonEncode(data), isNot(contains('feature-target.yaml')));
      expect(jsonEncode(data), isNot(contains('Show an empty state.')));
      expect(projectContents(), before);
    },
    skip: Platform.isWindows
        ? 'Creating symbolic links may require privileges.'
        : false,
  );

  test('verifies exact rules from the active profile and project', () async {
    await run(['init'], 0);
    File(p.join(root.path, 'profile.yaml')).writeAsStringSync('''
schema_version: 1
id: review
version: 1.0.0
rules:
  - id: PROFILE-DEFAULT
    severity: warning
    enforcement: manual
    description: Profile default text.
  - id: OVERRIDE
    severity: info
    enforcement: manual
    description: Inherited override text.
''');
    await run(['profile', 'import', 'profile.yaml'], 0);
    File(p.join(root.path, 'devkit.yaml')).writeAsStringSync('''
schema_version: 1
profile: review
profile_version: 1.0.0
rules:
  - id: OVERRIDE
    severity: error
    enforcement: manual
    description: Project override text.
  - id: PROJECT-ONLY
    severity: info
    enforcement: manual
    description: Project-only text.
''');
    writeManifest(
      'rules.json',
      'ADR-001',
      links: {
        'rules': ['PROFILE-DEFAULT', 'PROJECT-ONLY', 'OVERRIDE'],
      },
    );
    await run(['decision', 'add', 'rules.json'], 0);
    final before = projectContents();
    final overridden = await run(['rule', 'inspect', 'OVERRIDE'], 0);
    expect(
      (overridden['rule'] as Map)['description'],
      'Project override text.',
    );
    final data = await run([
      'decision',
      'inspect',
      'ADR-001',
      '--verify-links',
    ], 0);
    expectRuleEvidence(data, {
      'PROFILE-DEFAULT': 'resolved',
      'PROJECT-ONLY': 'resolved',
      'OVERRIDE': 'resolved',
    });
    expect(jsonEncode(data), isNot(contains(' text.')));
    expect(projectContents(), before);
  });

  test(
    'reports case mismatches and malformed or ambiguous rule matches',
    () async {
      await run(['init'], 0);
      File(p.join(root.path, 'devkit.yaml')).writeAsStringSync('''
schema_version: 1
profile: minimal
rules:
  - id: EXACT
    severity: warning
    enforcement: manual
  - id: BROKEN
    severity: unsupported
    enforcement: manual
    description: Malformed rule text.
  - id: DUPLICATE
    severity: error
    enforcement: manual
  - id: DUPLICATE
    severity: info
    enforcement: manual
''');
      writeManifest(
        'rules.json',
        'ADR-001',
        links: {
          'rules': ['EXACT', 'exact', 'catalog/EXACT', 'BROKEN', 'DUPLICATE'],
        },
      );
      await run(['decision', 'add', 'rules.json'], 0);
      final before = projectContents();
      final data = await run([
        'decision',
        'inspect',
        'ADR-001',
        '--verify-links',
      ], 4);
      expectRuleEvidence(data, {
        'EXACT': 'resolved',
        'exact': 'missing',
        'catalog/EXACT': 'invalid_scope',
        'BROKEN': 'invalid_record',
        'DUPLICATE': 'invalid_record',
      });
      expect(jsonEncode(data), isNot(contains('Malformed rule text.')));
      expect(projectContents(), before);
    },
  );

  test(
    'preserves default decision inspection when config cannot be loaded',
    () async {
      await run(['init'], 0);
      writeManifest(
        'rules.json',
        'ADR-001',
        links: {
          'rules': ['REVIEW'],
        },
      );
      await run(['decision', 'add', 'rules.json'], 0);
      const command = ['decision', 'inspect', 'ADR-001'];
      final original = await run(command, 0);
      File(p.join(root.path, 'devkit.yaml'))
          .writeAsStringSync('rules: [unclosed\n');
      final before = projectContents();

      expect(await run(command, 0), original);
      final data = await run([...command, '--verify-links'], 4);
      expectRuleEvidence(data, {'REVIEW': 'unavailable_catalog'});
      expect(jsonEncode(data), isNot(contains('unclosed')));
      expect(projectContents(), before);
    },
  );
}
