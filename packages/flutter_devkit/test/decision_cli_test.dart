import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/decisions.dart';
import 'package:flutter_devkit/src/exclusive_file_publication.dart';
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

  void expectCatalogEvidence(
    Map<String, dynamic> data,
    Map<String, String> references, {
    required String kind,
    required String source,
  }) {
    final report = (data['decision'] as Map)['link_verification'] as Map;
    expect(
      report['status'],
      references.values.every((status) => status == 'resolved')
          ? 'complete'
          : 'partial',
    );
    expect(report['references'], [
      for (final reference in references.entries)
        {
          'kind': kind,
          'reference': reference.key,
          'status': reference.value,
          'source': source,
        },
    ]);
  }

  void expectRuleEvidence(
    Map<String, dynamic> data,
    Map<String, String> rules,
  ) => expectCatalogEvidence(
    data,
    rules,
    kind: 'rules',
    source: 'effective_rule_catalog',
  );

  void expectSkillEvidence(
    Map<String, dynamic> data,
    Map<String, String> skills,
  ) => expectCatalogEvidence(
    data,
    skills,
    kind: 'skills',
    source: 'active_skill_catalog',
  );

  void expectTemplateEvidence(
    Map<String, dynamic> data,
    Map<String, String> templates,
  ) => expectCatalogEvidence(
    data,
    templates,
    kind: 'templates',
    source: 'effective_generator_catalog',
  );

  File writeSkill(String directory, String name) {
    final file = File(
      p.joinAll([root.path, ...directory.split('/'), 'SKILL.md']),
    );
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync('''
---
name: $name
description: ${name}_description_marker
---
${name}_body_marker
''');
  }

  test(
    'serializes cooperating CLI processes and refuses competing successors',
    () async {
      final temp = Directory.systemTemp.createTempSync(
        'devkit-decision-process-',
      );
      addTearDown(() => temp.deleteSync(recursive: true));
      final compiled = p.join(temp.path, 'devkit.dill');
      final build = await Process.run(Platform.resolvedExecutable, [
        'compile',
        'kernel',
        'bin/devkit.dart',
        '-o',
        compiled,
      ]);
      expect(build.exitCode, 0, reason: '${build.stdout}\n${build.stderr}');

      File(p.join(root.path, 'devkit.yaml'))
          .writeAsStringSync('schema_version: 1\nprofile: minimal\n');

      Future<ProcessResult> addDecision(String id) =>
          Process.run(Platform.resolvedExecutable, [
            compiled,
            '--project',
            root.path,
            '--json',
            'decision',
            'add',
            '$id.json',
          ]);
      writeManifest('ADR-101.json', 'ADR-101');
      for (final id in ['ADR-102', 'ADR-103']) {
        writeManifest('$id.json', id, supersedes: ['ADR-101']);
      }
      final initial = await addDecision('ADR-101');
      expect(initial.exitCode, 0, reason: initial.stdout.toString());
      final lock = File(
        p.joinAll([
          root.path,
          ...DecisionService.publicationLockPath.split('/'),
        ]),
      ).openSync(mode: FileMode.append);
      try {
        lock.lockSync(FileLock.exclusive);
        final blocked = await addDecision('ADR-102');
        expect(blocked.exitCode, 6, reason: blocked.stdout.toString());
        expect(blocked.stdout, contains('publication is locked'));
      } finally {
        lock.closeSync();
      }

      final results = await Future.wait([
        addDecision('ADR-102'),
        addDecision('ADR-103'),
      ]);
      expect(results.where((r) => r.exitCode == 0), hasLength(1));
      expect(results.where((r) => r.exitCode != 0), hasLength(1));
      final catalog = Directory(p.join(root.path, '.devkit', 'decisions'));
      final records = catalog.listSync().map((entry) => p.basename(entry.path));
      expect(records, hasLength(2));
      expect(records, contains('ADR-101.yaml'));
      final listing = await Process.run(Platform.resolvedExecutable, [
        compiled,
        '--project',
        root.path,
        '--json',
        'decision',
        'list',
      ]);
      expect(listing.exitCode, 0, reason: listing.stdout.toString());
      expect(
        (jsonDecode(listing.stdout as String)['data']['decisions'] as List),
        hasLength(2),
      );
    },
    skip: !isExclusiveFilePublicationSupported,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('checks protected lock storage before preview or apply', () async {
    File(p.join(root.path, 'devkit.yaml')).writeAsStringSync('''
schema_version: 1
profile: minimal
protected_paths: [".devkit/locks"]
''');
    writeManifest('incoming.json', 'ADR-101');
    await run(['decision', 'add', 'incoming.json', '--dry-run'], 2);
    await run(['decision', 'add', 'incoming.json'], 2);
    expect(Directory(p.join(root.path, '.devkit')).existsSync(), isFalse);
  });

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
          ('skills', 'inventory_skill'): 'invalid_scope',
          ('templates', 'inventory_template'): 'unregistered',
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

  test(
    'verifies default skill paths without including skill contents',
    () async {
      await run(['init'], 0);
      writeSkill('skills/review', 'review');
      final notes = writeSkill('.devkit/skills/notes', 'notes');
      File(p.join(notes.parent.path, 'references', 'private-notes.md'))
        ..createSync(recursive: true)
        ..writeAsStringSync('resource_content_marker');
      writeManifest(
        'skills.json',
        'ADR-001',
        links: {
          'skills': ['skills/review/SKILL.md', '.devkit/skills/notes/SKILL.md'],
        },
      );
      await run(['decision', 'add', 'skills.json'], 0);
      final before = projectContents();
      final selected = await run(['skill', 'inspect', 'notes'], 0);
      expect(
        (selected['skill'] as Map)['path'],
        '.devkit/skills/notes/SKILL.md',
      );
      const command = ['decision', 'inspect', 'ADR-001'];
      final original = (await run(command, 0))['decision'] as Map;
      expect(original, isNot(contains('link_verification')));
      final data = await run([...command, '--verify-links'], 0);
      expectSkillEvidence(data, {
        'skills/review/SKILL.md': 'resolved',
        '.devkit/skills/notes/SKILL.md': 'resolved',
      });
      final inspected = data['decision'] as Map;
      inspected.remove('link_verification');
      expect(inspected, original);
      expect(jsonEncode(data), isNot(contains('_marker')));
      expect(jsonEncode(data), isNot(contains('private-notes.md')));
      expect(projectContents(), before);
    },
  );

  test(
    'reports exact configured skill matches and gaps independently',
    () async {
      await run(['init'], 0);
      writeSkill('skills/default', 'default');
      writeSkill('team/review', 'review');
      writeSkill('team/check', 'check');
      writeSkill('team/duplicate', 'duplicate');
      writeSkill('other/duplicate', 'duplicate');
      final aliased = writeSkill('team/aliased', 'aliased');
      aliased
          .renameSync(p.join(aliased.parent.path, 'skill.tmp'))
          .renameSync(p.join(aliased.parent.path, 'skill.md'));
      writeSkill(
        'team/broken',
        'broken',
      ).writeAsStringSync('No front matter marker');
      File(p.join(root.path, 'devkit.yaml')).writeAsStringSync('''
schema_version: 1
profile: minimal
skills:
  - team/review
  - team/check/SKILL.md
  - team/missing
  - team/broken
  - team/duplicate
  - other/duplicate
  - team/aliased
''');
      writeManifest(
        'skills.json',
        'ADR-001',
        links: {
          'skills': [
            'team/review/SKILL.md',
            'team/check/SKILL.md',
            'skills/default/SKILL.md',
            'team/missing/SKILL.md',
            'team/broken/SKILL.md',
            'team/duplicate/SKILL.md',
            'other/duplicate/SKILL.md',
            'team/aliased/SKILL.md',
          ],
        },
      );
      await run(['decision', 'add', 'skills.json'], 0);
      final before = projectContents();
      final data = await run([
        'decision',
        'inspect',
        'ADR-001',
        '--verify-links',
      ], 4);
      expectSkillEvidence(data, {
        'team/review/SKILL.md': 'resolved',
        'team/check/SKILL.md': 'resolved',
        'skills/default/SKILL.md': 'unselected',
        'team/missing/SKILL.md': 'missing',
        'team/broken/SKILL.md': 'invalid_record',
        'team/duplicate/SKILL.md': 'invalid_record',
        'other/duplicate/SKILL.md': 'invalid_record',
        'team/aliased/SKILL.md': 'missing',
      });
      expect(jsonEncode(data), isNot(contains('front matter marker')));
      expect(projectContents(), before);
    },
  );

  test(
    'reports a replaced skill manifest link without reading its target',
    () async {
      await run(['init'], 0);
      final manifest = writeSkill('skills/review', 'review');
      const links = {
        'skills': ['skills/review/SKILL.md'],
      };
      writeManifest('stored.json', 'ADR-001', links: links);
      await run(['decision', 'add', 'stored.json'], 0);
      const command = ['decision', 'inspect', 'ADR-001'];
      final original = await run(command, 0);

      final target = manifest.renameSync(p.join(root.path, 'skill-target.md'));
      Link(manifest.path).createSync(target.path);
      writeManifest('unrecorded.json', 'ADR-002', links: links);
      final before = projectContents();

      expect(await run(command, 0), original);
      final data = await run([...command, '--verify-links'], 4);
      expectSkillEvidence(data, {'skills/review/SKILL.md': 'invalid_record'});
      expect(jsonEncode(data), isNot(contains('skill-target.md')));
      expect(jsonEncode(data), isNot(contains('review_body_marker')));
      await run(['decision', 'add', 'unrecorded.json'], 2);
      expect(projectContents(), before);
    },
    skip: Platform.isWindows
        ? 'Creating symbolic links may require privileges.'
        : false,
  );

  test(
    'checks registered template files without reading or rendering them',
    () async {
      await run(['init'], 0);
      File(p.join(root.path, 'profile.yaml')).writeAsStringSync('''
schema_version: 1
id: review
version: 1.0.0
generators:
  file: {content: 'class {{class_name}} {}', output: lib, naming: '{{name}}.dart'}
  inline: {content: 'class {{class_name}} {}', output: lib, naming: '{{name}}.dart'}
''');
      await run(['profile', 'import', 'profile.yaml'], 0);
      final templates = Directory(p.join(root.path, 'templates'))..createSync();
      File(p.join(templates.path, 'binary')).writeAsBytesSync([0xff, 0xfe, 0]);
      File(p.join(templates.path, 'text.input'))
          .writeAsStringSync('{{unbound_template_marker}}');
      File(p.join(templates.path, 'other.input'))
          .writeAsStringSync('Other file.');
      File(p.join(templates.path, 'Alias.input'))
          .writeAsStringSync('Case alias.');
      Directory(p.join(templates.path, 'directory.input')).createSync();
      const originalConfig = '''
schema_version: 1
profile: review
profile_version: 1.0.0
generators:
  file: {template: templates/text.input, output: lib, naming: '{{name}}.dart'}
  binary: {template: templates/binary, output: lib, naming: '{{name}}.dart'}
  missing: {template: templates/missing.input, output: lib, naming: '{{name}}.dart'}
  directory: {template: templates/directory.input, output: lib, naming: '{{name}}.dart'}
  alias: {template: templates/alias.input, output: lib, naming: '{{name}}.dart'}
''';
      final config = File(p.join(root.path, 'devkit.yaml'))
        ..writeAsStringSync(originalConfig);
      writeManifest(
        'templates.json',
        'ADR-001',
        links: {
          'templates': [
            'templates/text.input',
            'templates/binary',
            'templates/missing.input',
            'templates/directory.input',
            'templates/other.input',
            'templates/alias.input',
            'templates/ padded.input',
            'inline',
          ],
        },
      );
      await run(['decision', 'add', 'templates.json'], 0);
      final before = projectContents();

      const command = ['decision', 'inspect', 'ADR-001', '--verify-links'];
      final data = await run(command, 4);
      const expected = {
        'templates/text.input': 'resolved',
        'templates/binary': 'resolved',
        'templates/missing.input': 'missing',
        'templates/directory.input': 'invalid_record',
        'templates/other.input': 'unregistered',
        'templates/alias.input': 'missing',
        'templates/ padded.input': 'invalid_scope',
        'inline': 'unregistered',
      };
      expectTemplateEvidence(data, expected);
      expect(jsonEncode(data), isNot(contains('unbound_template_marker')));
      expect(projectContents(), before);

      config.writeAsStringSync(
        originalConfig.replaceFirst(
          'templates/text.input',
          'templates/other.input',
        ),
      );
      final edited = projectContents();
      expectTemplateEvidence(await run(command, 4), {
        ...expected,
        'templates/text.input': 'unregistered',
        'templates/other.input': 'resolved',
      });
      expect(projectContents(), edited);
    },
  );

  test(
    'reports unavailable template catalogs without breaking default inspection',
    () async {
      await run(['init'], 0);
      writeManifest(
        'templates.json',
        'ADR-001',
        links: {
          'templates': ['templates/item.input'],
        },
      );
      await run(['decision', 'add', 'templates.json'], 0);
      const command = ['decision', 'inspect', 'ADR-001'];
      final original = await run(command, 0);
      File(p.join(root.path, 'devkit.yaml')).writeAsStringSync('''
schema_version: 1
profile: minimal
generators: template_catalog_marker
''');
      final before = projectContents();

      expect(await run(command, 0), original);
      final data = await run([...command, '--verify-links'], 4);
      expectTemplateEvidence(data, {
        'templates/item.input': 'unavailable_catalog',
      });
      expect(jsonEncode(data), isNot(contains('template_catalog_marker')));
      expect(projectContents(), before);
    },
  );

  test(
    'reports a registered template replaced by a symbolic link',
    () async {
      await run(['init'], 0);
      final manifest = File(p.join(root.path, 'template.input'))
        ..writeAsStringSync('template_body_marker');
      File(p.join(root.path, 'devkit.yaml')).writeAsStringSync('''
schema_version: 1
profile: minimal
generators:
  file: {template: template.input, output: lib, naming: '{{name}}.dart'}
''');
      const links = {
        'templates': ['template.input'],
      };
      writeManifest('stored.json', 'ADR-001', links: links);
      await run(['decision', 'add', 'stored.json'], 0);
      const command = ['decision', 'inspect', 'ADR-001'];
      final original = await run(command, 0);
      final target = manifest.renameSync(
        p.join(root.path, 'template-target.input'),
      );
      Link(manifest.path).createSync(target.path);
      final before = projectContents();

      expect(await run(command, 0), original);
      final data = await run([...command, '--verify-links'], 4);
      expectTemplateEvidence(data, {'template.input': 'invalid_record'});
      expect(jsonEncode(data), isNot(contains('template-target.input')));
      expect(jsonEncode(data), isNot(contains('template_body_marker')));
      expect(projectContents(), before);
    },
    skip: Platform.isWindows
        ? 'Creating symbolic links may require privileges.'
        : false,
  );
}
