import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(
    () => root = Directory.systemTemp.createTempSync('devkit-feature-plan-'),
  );
  tearDown(() => root.deleteSync(recursive: true));

  void write(String relative, String contents) =>
      File(p.joinAll([root.path, ...relative.split('/')]))
        ..createSync(recursive: true)
        ..writeAsStringSync(contents);

  Future<Map<String, dynamic>> cli(List<String> command, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--no-ai',
      '--offline',
      ...command,
    ]);
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(errors.toString(), isEmpty);
    expect(code, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    return result['data'] as Map<String, dynamic>;
  }

  Map<String, String?> files() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? entry.readAsStringSync()
          : null,
  };

  test('migrates, reviews and resumes a populated feature through the CLI', () async {
    const path = '.devkit/features/catalog/inventory.yaml';
    const spec = '''
schema_version: 12
scope: catalog
name: inventory
type: read
profile: null
profile_version: null
requirements: [Show inventory in München.]
acceptance: [Show seeded inventory.]
navigation:
  - {id: open_inventory, kind: entry, destination: /catalog/inventory}
permissions: []
unknowns: [The inventory refresh interval is undecided.]
apis:
  - {id: list_items, contract: inventory_api, operation: listItems}
  - {id: update_item, contract: inventory_api, operation: null}
business_rules:
  - id: approved_values
    requirement: 'Review [prototype](https://www.figma.com/design/fixture) and [owner](https://fixture_handle@mirror.example.invalid/permission).'
  - {id: minimum_order, requirement: null}
related_features:
  - {id: history, feature: catalog/inventory_history}
  - {id: audits, feature: null}
tests:
  - {id: empty_state, requirement: Render the empty state.}
  - {id: refresh_failure, requirement: null}
skill_versions:
  - {id: inventory-layout, version: 2.1.0-rc.2}
rule_versions:
  - {id: INVENTORY.API-1, version: null}
presentation:
  type: list
  title_field: product_name
  image_field: null
  fields:
    price: {format: currency}
    status: {component: badge}
    internal_id: {visible: false}
role_bindings:
  - {id: state, role: read_state_manager, contract_id: 'package:inventory/state.dart#InventoryState'}
  - {id: cache, role: cache_service, contract_id: null}
pagination:
  - {id: inventory, mode: cursor, api_binding: list_items}
  - {id: history, mode: null, api_binding: null}
cache:
  - {id: invalidate, requirement: Refresh inventory after a confirmed update.}
forms:
  - {id: update, requirement: null}
design_refs:
  - {role: approved_frame, url: 'https://www.figma.com/design/localonly?node-id=1-2'}
design_requirements:
  - id: narrow_layout
    role: mobile
    requirement: 'Match the approved [layout](https://www.figma.com/design/layout).'
  - {id: empty_state, role: empty, requirement: null}
pending_implementation:
  - {id: wire_refresh, requirement: Connect the approved refresh behavior.}
''';
    const legacyPath = 'legacy.yaml';
    const candidate = 'candidate.yaml';
    const target = ['catalog', 'inventory'];
    const inspect = ['feature', 'inspect', ...target];
    const migrate = [
      'feature',
      'spec',
      'migrate',
      path,
      candidate,
      '--to',
      '12',
    ];
    const edit = ['feature', 'edit', ...target, candidate];
    const validate = ['feature', 'spec', 'validate'];
    const resumeCommand = ['feature', 'resume', ...target];
    const privateUrl = 'https://www.figma.com/design/localonly?node-id=1-2';
    final active = File(p.joinAll([root.path, ...path.split('/')]));
    String digest(String contents) =>
        sha256.convert(utf8.encode(contents)).toString();
    await cli(['init'], 0);
    write(legacyPath, '''
schema_version: 1
name: inventory
scope: catalog
type: read
requirements: [Show inventory in München.]
acceptance: [Show seeded inventory.]
unknowns: [The inventory refresh interval is undecided.]
design_refs:
  - {role: approved_frame, url: '$privateUrl'}
''');
    final legacyDraft = files();
    expect((await cli([...validate, legacyPath], 0))['schema_version'], 1);
    expect(files(), legacyDraft);
    await cli(['feature', 'import', legacyPath], 0);
    final legacyText = active.readAsStringSync();
    final legacy = await cli(inspect, 0);
    final beforeMigration = files();
    final previewMigration = await cli([...migrate, '--dry-run'], 0);
    expect(files(), beforeMigration);
    final migration = await cli(migrate, 0);
    expect(migration['sha256'], previewMigration['sha256']);
    final migrated = jsonDecode(
      File(p.join(root.path, candidate)).readAsStringSync(),
    ) as Map;
    expect(migrated, {
      ...(Map.of(legacy)
        ..remove('path')
        ..remove('status')),
      'schema_version': 12,
      for (final field in [
        'profile',
        'profile_version',
        'navigation',
        'permissions',
        'apis',
        'business_rules',
        'related_features',
        'tests',
        'skill_versions',
        'rule_versions',
        'presentation',
        'role_bindings',
        'pagination',
        'cache',
        'forms',
        'design_requirements',
        'pending_implementation',
      ])
        field: null,
    });
    expect(await cli(inspect, 0), legacy);
    final afterMigration = files();
    await cli(migrate, 2);
    expect(files(), afterMigration);

    write(candidate, spec);
    final beforeEdit = files();
    final validated = await cli([...validate, candidate], 0);
    expect(validated['schema_version'], 12);
    expect(validated['design_requirements']['status'], 'partial');
    expect(jsonEncode(validated), isNot(contains(privateUrl)));
    final previewEdit = await cli([...edit, '--dry-run'], 0);
    expect(previewEdit['baseline_sha256'], digest(legacyText));
    expect(previewEdit['candidate_sha256'], digest(spec));
    expect(previewEdit['baseline_schema_version'], 1);
    expect(previewEdit['candidate_schema_version'], 12);
    expect(files(), beforeEdit);
    final applied = await cli([
      ...edit,
      '--expect-baseline',
      digest(legacyText),
      '--expect-candidate',
      digest(spec),
    ], 0);
    final original = File(
      p.joinAll([root.path, ...(applied['backup'] as String).split('/')]),
    );
    expect(original.readAsStringSync(), legacyText);
    expect(active.readAsStringSync(), spec);
    final local = await cli(inspect, 0);
    expect(local['design_refs'].single['url'], privateUrl);
    expect(local['unknowns'], legacy['unknowns']);
    expect(local['permissions'], isEmpty);
    expect(local['navigation'].single['destination'], '/catalog/inventory');
    expect(
      (await cli(['feature', 'list'], 0))['features'].single['path'],
      path,
    );
    final resumedFromLegacy = await cli([
      ...resumeCommand,
      '--expect-source',
      digest(legacyText),
    ], 0);
    expect(resumedFromLegacy['resume']['source_status'], 'source_changed');
    expect(resumedFromLegacy['resume']['current_source_sha256'], digest(spec));

    void decision(
      String id,
      String feature,
      String status, {
      List<String> supersedes = const [],
    }) {
      write(
        '.devkit/decisions/$id.yaml',
        jsonEncode({
          'schema_version': 1,
          'id': id,
          'date': '2026-11-30',
          'title': 'Inventory decision $id',
          'context': 'An explicit local review is available.',
          'decision': 'Retain an application-owned data callback.',
          'rationale': 'Use the documented application boundary.',
          'status': status,
          'links': {
            'features': [feature],
          },
          'alternatives': const <String>[],
          'supersedes': supersedes,
        }),
      );
    }

    decision('ADR-001', 'catalog/inventory', 'accepted');
    decision(
      'ADR-002',
      'catalog/inventory',
      'accepted',
      supersedes: ['ADR-001'],
    );
    decision('ADR-003', 'catalog/inventory', 'proposed');
    decision('ADR-004', 'catalog/inventory_history', 'accepted');
    final before = files();
    const command = ['feature', 'context', 'catalog', 'inventory'];
    final report = await cli(command, 0);
    expect(report['kind'], 'feature_context');
    final feature = report['feature'] as Map;
    expect(feature['schema_version'], 12);
    expect(feature['apis'], [
      {
        'id': 'list_items',
        'contract': 'inventory_api',
        'operation': 'listItems',
      },
      {'id': 'update_item', 'contract': 'inventory_api', 'operation': null},
    ]);
    expect(feature['business_rules'], [
      {
        'id': 'approved_values',
        'requirement': 'Review [prototype]([Figma link omitted]) and [owner]([Credential-bearing link omitted]).',
      },
      {'id': 'minimum_order', 'requirement': null},
    ]);
    expect(feature['related_features'], [
      {'id': 'history', 'feature': 'catalog/inventory_history'},
      {'id': 'audits', 'feature': null},
    ]);
    expect(feature['tests'], [
      {'id': 'empty_state', 'requirement': 'Render the empty state.'},
      {'id': 'refresh_failure', 'requirement': null},
    ]);
    expect(feature['skill_versions'], [
      {'id': 'inventory-layout', 'version': '2.1.0-rc.2'},
    ]);
    expect(feature['rule_versions'], [
      {'id': 'INVENTORY.API-1', 'version': null},
    ]);
    expect(feature['presentation'], {
      'type': 'list',
      'title_field': 'product_name',
      'image_field': null,
      'fields': {
        'price': {'format': 'currency'},
        'status': {'component': 'badge'},
        'internal_id': {'visible': false},
      },
    });
    expect(feature['role_bindings'], [
      {
        'id': 'state',
        'role': 'read_state_manager',
        'contract_id': 'package:inventory/state.dart#InventoryState',
      },
      {'id': 'cache', 'role': 'cache_service', 'contract_id': null},
    ]);
    expect(feature['pagination'], [
      {'id': 'inventory', 'mode': 'cursor', 'api_binding': 'list_items'},
      {'id': 'history', 'mode': null, 'api_binding': null},
    ]);
    expect(feature['cache'], [
      {
        'id': 'invalidate',
        'requirement': 'Refresh inventory after a confirmed update.',
      },
    ]);
    expect(feature['forms'], [
      {'id': 'update', 'requirement': null},
    ]);
    expect(feature.containsKey('design_refs'), isFalse);
    expect(feature['design_requirements'], [
      {
        'id': 'narrow_layout',
        'role': 'mobile',
        'requirement': 'Match the approved [layout]([Figma link omitted]).',
      },
      {'id': 'empty_state', 'role': 'empty', 'requirement': null},
    ]);
    expect(feature['pending_implementation'], [
      {
        'id': 'wire_refresh',
        'requirement': 'Connect the approved refresh behavior.',
      },
    ]);
    final plan = await cli(['feature', 'plan', 'catalog', 'inventory'], 0);
    expect(plan['feature']['related_features'], feature['related_features']);
    expect(plan['planning']['requirement_evidence']['related_features'], {
      'status': 'partial',
      'entries': 2,
      'unknown_entries': 1,
    });
    expect(
      plan['planning']['steps'],
      contains(
        equals({
          'action': 'review_related_features',
          'status': 'pending',
          'source': 'feature.related_features',
        }),
      ),
    );
    expect(plan['feature']['tests'], feature['tests']);
    expect(plan['planning']['requirement_evidence']['tests'], {
      'status': 'partial',
      'entries': 2,
      'unknown_entries': 1,
    });
    expect(plan['planning']['requirement_evidence']['skill_versions'], {
      'status': 'recorded',
      'entries': 1,
      'unknown_entries': 0,
    });
    expect(plan['planning']['requirement_evidence']['rule_versions'], {
      'status': 'partial',
      'entries': 1,
      'unknown_entries': 1,
    });
    expect(plan['planning']['requirement_evidence']['presentation'], {
      'status': 'partial',
      'field_count': 3,
    });
    expect(plan['planning']['requirement_evidence']['role_bindings'], {
      'status': 'partial',
      'entries': 2,
      'unknown_entries': 1,
    });
    final behavior = plan['planning']['requirement_evidence'] as Map;
    expect(behavior['pagination'], {
      'status': 'partial',
      'entries': 2,
      'unknown_entries': 1,
    });
    expect(behavior['cache'], {
      'status': 'recorded',
      'entries': 1,
      'unknown_entries': 0,
    });
    expect(behavior['forms'], {
      'status': 'partial',
      'entries': 1,
      'unknown_entries': 1,
    });
    expect(behavior['design_requirements'], {
      'status': 'partial',
      'entries': 2,
      'unknown_entries': 1,
    });
    expect(behavior['pending_implementation'], {
      'status': 'recorded',
      'entries': 1,
      'unknown_entries': 0,
    });
    expect(
      plan['planning']['steps'],
      contains(
        equals({
          'action': 'review_test_requirements',
          'status': 'pending',
          'source': 'feature.tests',
        }),
      ),
    );
    expect(
      plan['planning']['steps'],
      containsAll([
        equals({
          'action': 'review_skill_versions',
          'status': 'pending',
          'source': 'feature.skill_versions',
        }),
        equals({
          'action': 'review_rule_versions',
          'status': 'pending',
          'source': 'feature.rule_versions',
        }),
        equals({
          'action': 'review_feature_presentation',
          'status': 'pending',
          'source': 'feature.presentation',
        }),
        equals({
          'action': 'review_role_bindings',
          'status': 'pending',
          'source': 'feature.role_bindings',
        }),
        equals({
          'action': 'review_pagination_requirements',
          'status': 'pending',
          'source': 'feature.pagination',
        }),
        equals({
          'action': 'review_cache_requirements',
          'status': 'pending',
          'source': 'feature.cache',
        }),
        equals({
          'action': 'review_form_requirements',
          'status': 'pending',
          'source': 'feature.forms',
        }),
        equals({
          'action': 'review_design_requirements',
          'status': 'pending',
          'source': 'feature.design_requirements',
        }),
        equals({
          'action': 'review_pending_implementation',
          'status': 'pending',
          'source': 'feature.pending_implementation',
        }),
      ]),
    );
    expect(jsonEncode(report), isNot(matches('figma.com|fixture_handle')));
    expect((report['architecture_decisions'] as List).single['id'], 'ADR-002');

    Map resource(Map data) => (data['context_manifest']['resources'] as List)
        .cast<Map>()
        .singleWhere((entry) => entry['kind'] == 'feature_specification');
    final featureResource = resource(report);
    expect(featureResource['path'], path);
    expect(featureResource['included_fields'], feature.keys.toList());
    expect(featureResource['source_fingerprint'], {
      'algorithm': 'sha256',
      'scope': 'exact active feature file bytes',
      'value': sha256.convert(utf8.encode(spec)).toString(),
    });
    expect(
      featureResource['fingerprint']['value'],
      sha256.convert(utf8.encode(jsonEncode(feature))).toString(),
    );
    expect(
      featureResource['fingerprint']['value'],
      isNot(featureResource['source_fingerprint']['value']),
    );
    expect(report['context_manifest']['redacted_figma_links'], 2);
    expect(report['context_manifest']['redacted_credential_links'], 1);
    Future<void> verifyBudget(List<String> args, Map payload) async {
      final size = utf8.encode(jsonEncode(payload)).length;
      expect(payload['context_manifest']['budget']['payload_bytes'], size);
      final adjusted = await cli([...args, '--max-bytes', '$size'], 0);
      final exactSize =
          adjusted['context_manifest']['budget']['payload_bytes'] as int;
      final exact = await cli([...args, '--max-bytes', '$exactSize'], 0);
      expect(exact['context_manifest']['budget']['payload_bytes'], exactSize);
      expect(utf8.encode(jsonEncode(exact)).length, exactSize);
      for (final budget in ['0', 'invalid', '1', '${exactSize - 1}']) {
        await cli([...args, '--max-bytes', budget], 2);
      }
    }

    await verifyBudget(command, report);

    const promptCommand = ['feature', 'prompt', 'catalog', 'inventory'];
    final prompt = await cli(promptCommand, 0);
    expect(prompt['kind'], 'feature_prompt');
    expect(prompt['feature'], feature);
    expect(prompt['architecture_decisions'], report['architecture_decisions']);
    expect(resource(prompt), featureResource);
    expect(prompt['context_manifest']['provider_tokens'], isNull);
    final markdown = prompt['implementation_prompt'] as String;
    expect(markdown, startsWith('# Implement catalog/inventory\n'));
    expect(markdown, contains('Keep unresolved inputs explicit'));
    expect(markdown, contains('verify the acceptance criteria'));
    const contextHeading = '## Recorded feature context\n\n';
    expect(markdown, contains(contextHeading));
    final contextLines = const LineSplitter().convert(
      markdown.split(contextHeading).last,
    );
    expect(contextLines, everyElement(startsWith('    ')));
    expect(
      jsonDecode(contextLines.map((line) => line.substring(4)).join('\n')),
      {
        'feature_source_sha256': sha256.convert(utf8.encode(spec)).toString(),
        'feature': feature,
        'architecture_decisions': report['architecture_decisions'],
      },
    );
    expect(
      markdown,
      isNot(matches('figma.com|fixture_handle|ADR-001|ADR-003|ADR-004')),
    );
    expect(await cli(promptCommand, 0), prompt);
    await verifyBudget(promptCommand, prompt);
    expect(files(), before);

    final originalSha = sha256.convert(utf8.encode(spec)).toString();
    final current = await cli(resumeCommand, 0);
    expect(current['kind'], 'feature_resume');
    expect(current['feature'], feature);
    expect(resource(current), featureResource);
    expect(current['resume'], {
      'source_status': 'current_context',
      'current_source_sha256': originalSha,
      'verification': 'pending',
    });
    final prior = [...resumeCommand, '--expect-source', originalSha];
    final same = await cli(prior, 0);
    expect(same['resume'], {
      'source_status': 'same_source',
      'expected_source_sha256': originalSha,
      'current_source_sha256': originalSha,
      'verification': 'pending',
    });
    for (final invalid in [
      'abc',
      originalSha.toUpperCase(),
      '$originalSha\n',
    ]) {
      await cli([...resumeCommand, '--expect-source', invalid], 2);
    }
    expect(files(), before);

    final reformatted = '$spec\n';
    write(path, reformatted);
    final afterReformat = files();
    final updated = await cli(command, 0);
    final expected = jsonDecode(jsonEncode(report)) as Map;
    resource(expected)['source_fingerprint']['value'] = sha256
        .convert(utf8.encode(reformatted))
        .toString();
    expect(updated, expected);
    expect(files(), afterReformat);

    final revised = spec
        .replaceFirst(
          'id: minimum_order, requirement: null',
          'id: minimum_order, requirement: Confirm the amount with Operations.',
        )
        .replaceFirst('operation: null', 'operation: updateItem');
    final changedSpec = '''$revised
pending_enhancements:
  - {id: review_approval, area: inventory, reason: Review the recorded rule.}
''';
    write(path, changedSpec);
    decision(
      'ADR-005',
      'catalog/inventory',
      'accepted',
      supersedes: ['ADR-002'],
    );
    final beforeResume = files();
    final resumed = await cli(prior, 0);
    final changedSha = sha256.convert(utf8.encode(changedSpec)).toString();
    expect(resumed['resume'], {
      'source_status': 'source_changed',
      'expected_source_sha256': originalSha,
      'current_source_sha256': changedSha,
      'verification': 'pending',
    });
    expect(resource(resumed)['source_fingerprint']['value'], changedSha);
    expect(resumed['feature']['apis'].last['operation'], 'updateItem');
    expect(
      resumed['feature']['business_rules'].last['requirement'],
      'Confirm the amount with Operations.',
    );
    expect(resumed['feature']['pending_enhancements'], [
      {
        'id': 'review_approval',
        'area': 'inventory',
        'reason': 'Review the recorded rule.',
        'required_inputs': [],
        'status': 'pending',
      },
    ]);
    expect((resumed['architecture_decisions'] as List).single['id'], 'ADR-005');
    expect(
      jsonEncode(resumed),
      isNot(
        matches('figma.com|fixture_handle|ADR-001|ADR-002|ADR-003|ADR-004'),
      ),
    );
    await verifyBudget(prior, resumed);
    expect(files(), beforeResume);
  });

  test(
    'plans a feature with scoped decisions and pending review steps',
    () async {
      void decision(
        String id,
        String title, {
        String feature = 'catalog/inventory',
        String status = 'accepted',
        List<String> supersedes = const [],
        List<String> alternatives = const [],
        Map<String, List<String>> additionalLinks = const {},
      }) {
        write(
          '.devkit/decisions/$id.yaml',
          jsonEncode({
            'schema_version': 1,
            'id': id,
            'title': title,
            'date': '2026-11-30',
            'status': status,
            'context': 'Show a project-owned inventory.',
            'decision': 'Use an explicit application callback.',
            'rationale': 'The application owns the needed data source.',
            'links': {
              'features': [feature],
              ...additionalLinks,
            },
            'alternatives': alternatives,
            'supersedes': supersedes,
          }),
        );
      }

      write('devkit.yaml', 'schema_version: 1\nprofile: minimal\n');
      write('.devkit/features/catalog/inventory.yaml', '''
schema_version: 1
scope: catalog
name: inventory
type: read
requirements: [List inventory items.]
acceptance: [Show an empty state.]
unknowns: [Confirm caching requirements.]
pending_enhancements:
  - id: design_review
    area: ui
    reason: Review the reference frame.
''');
      decision('ADR-001', 'Superseded decision');
      decision(
        'ADR-002',
        'Off-feature decision',
        feature: 'catalog/inventory_history',
      );
      decision(
        'ADR-003',
        'Accepted decision',
        supersedes: ['ADR-001'],
        additionalLinks: {
          'rules': ['not-selected'],
          'templates': ['generator:model', 'generator:retired_template'],
        },
        alternatives: [
          'Use [prototype](https://www.figma.com/design/local-fixture).',
          'Use [mirror](https://fixture_handle@mirror.example.invalid/asset).',
        ],
      );
      decision('ADR-004', 'Proposed decision', status: 'proposed');
      decision('ADR-005', 'Rejected decision', status: 'rejected');
      decision(
        'ADR-006',
        'Off-feature rejected decision',
        status: 'rejected',
        feature: 'catalog/inventory_history',
      );
      final before = files();

      const command = ['feature', 'plan', 'catalog', 'inventory'];
      final report = await cli(command, 0);
      expect(report['kind'], 'feature_plan');
      final accepted = (report['architecture_decisions'] as List).single as Map;
      expect(accepted['id'], 'ADR-003');
      expect(accepted['status'], 'accepted');
      expect(accepted['rejected_alternatives'], [
        'Use [prototype]([Figma link omitted]).',
        'Use [mirror]([Credential-bearing link omitted]).',
      ]);
      final rendered = jsonEncode(report);
      expect(rendered, isNot(contains('figma.com')));
      expect(rendered, isNot(contains('fixture_handle')));
      expect(rendered, isNot(contains('Off-feature decision')));

      final planning = report['planning'] as Map;
      expect(planning['status'], 'review_required');
      expect(planning['decision_authority'], 'recorded_status_only');
      expect(planning['decision_link_evidence'], {
        'status': 'resolution_required',
        'discrepancies': [
          {
            'decision_id': 'ADR-003',
            'kind': 'rules',
            'reference': 'not-selected',
            'status': 'missing',
            'source': 'effective_rule_catalog',
          },
          {
            'decision_id': 'ADR-003',
            'kind': 'templates',
            'reference': 'generator:retired_template',
            'status': 'unregistered',
            'source': 'effective_generator_catalog',
          },
        ],
      });
      expect((planning['rejected_decisions'] as List).single['id'], 'ADR-005');
      expect(rendered, isNot(contains('Off-feature rejected decision')));
      expect(rendered, isNot(contains('Proposed decision')));
      expect(planning, isNot(contains('profile_comparison')));
      expect(planning, isNot(contains('requirement_evidence')));
      expect(
        report['feature'],
        isNot(anyOf(contains('navigation'), contains('permissions'))),
      );
      final steps = (planning['steps'] as List).cast<Map>();
      expect(steps, everyElement(containsPair('status', 'pending')));
      final actions = {for (final step in steps) step['action']: step};
      expect(actions, isNot(contains('review_profile_provenance')));
      expect(
        actions['resolve_unknowns'],
        containsPair('source', 'feature.unknowns'),
      );
      expect(
        actions['review_recorded_decisions'],
        containsPair('decision_ids', ['ADR-003']),
      );
      expect(
        actions['resolve_decision_links'],
        containsPair('status', 'pending'),
      );
      expect(actions['review_rejected_patterns'], {
        'action': 'review_rejected_patterns',
        'status': 'pending',
        'decision_ids': ['ADR-003', 'ADR-005'],
        'approval_required_to_revisit': true,
      });
      expect(
        actions['review_enhancement'],
        containsPair('enhancement_id', 'design_review'),
      );
      expect(
        actions['verify_acceptance'],
        containsPair('source', 'feature.acceptance'),
      );

      final context = report['context_manifest'] as Map;
      final resources = (context['resources'] as List).cast<Map>();
      final acceptedResource = resources.singleWhere(
        (resource) => resource['path'] == '.devkit/decisions/ADR-003.yaml',
      );
      expect(
        acceptedResource['included_fields'],
        contains('rejected_alternatives'),
      );
      expect(resources.last['path'], '.devkit/decisions/ADR-005.yaml');

      expect(
        (context['budget'] as Map)['payload_bytes'],
        utf8.encode(rendered).length,
      );

      await cli([...command, '--max-bytes', '1'], 2);
      const export = ['feature', 'export', 'catalog', 'inventory'];
      expect(await cli(export, 0), isNot(contains('architecture_decisions')));
      final exported = await cli([...export, '--include-decisions'], 0);
      final exportedDecision =
          (exported['architecture_decisions'] as List).single as Map;
      expect(exportedDecision['id'], 'ADR-003');
      expect(exportedDecision, isNot(contains('rejected_alternatives')));
      expect(exported, isNot(contains('planning')));
      expect(files(), before);

      write('devkit.yaml', '''
schema_version: 1
profile: minimal
generators: invalid
''');
      final unavailablePlan = (await cli(command, 0))['planning'] as Map;
      final unavailable = unavailablePlan['decision_link_evidence'] as Map;
      expect(
        (unavailable['discrepancies'] as List)
            .where((item) => item['kind'] == 'templates')
            .map((item) => item['status']),
        everyElement('unavailable_catalog'),
      );

      write('devkit.yaml', '''
schema_version: 1
profile: minimal
rules:
  - id: not-selected
    severity: warning
    enforcement: manual
generators:
  retired_template:
    content: 'class {{class_name}} {}'
    output: lib
    naming: '{{name}}.dart'
''');
      final resolvedPlan = (await cli(command, 0))['planning'] as Map;
      expect(resolvedPlan['decision_link_evidence'], {
        'status': 'no_discrepancies',
        'discrepancies': [],
      });
      expect(
        (resolvedPlan['steps'] as List).map((step) => step['action']),
        isNot(contains('resolve_decision_links')),
      );
    },
  );

  test(
    'compares recorded profile provenance without exposing active settings',
    () async {
      const activeProfile = 'active_fixture';
      const activeVersion = '1.2.3-rc.1+Build.4';
      write(
        'profile.yaml',
        'schema_version: 1\nid: $activeProfile\nversion: $activeVersion\n',
      );
      await cli(['profile', 'import', 'profile.yaml'], 0);
      const config =
          '''
schema_version: 1
profile: $activeProfile
protected_paths: [private_config_marker]
''';
      write('devkit.yaml', '$config\nprofile_version: $activeVersion\n');

      void record(String name, String? profile, String? version) {
        write('.devkit/features/catalog/$name.yaml', '''
schema_version: 2
scope: catalog
name: $name
type: read
profile: $profile
profile_version: $version
requirements: [List items.]
acceptance: [Show the empty state.]
''');
      }

      Future<Map<String, dynamic>> checkComparison(
        String name, {
        required String status,
        required String identity,
        required String version,
      }) async {
        final report = await cli(['feature', 'plan', 'catalog', name], 0);
        final planning = report['planning'] as Map;
        expect(planning, isNot(contains('requirement_evidence')));
        expect(
          report['feature'],
          isNot(anyOf(contains('navigation'), contains('permissions'))),
        );
        expect(planning['profile_comparison'], {
          'status': status,
          'identity': identity,
          'version': version,
        });
        final steps = (planning['steps'] as List).cast<Map>();
        final review = steps.where(
          (step) => step['action'] == 'review_profile_provenance',
        );
        if (status == 'match') {
          expect(review, isEmpty);
        } else {
          expect(review.single['status'], 'pending');
        }
        final context = report['context_manifest'] as Map;
        final rendered = jsonEncode(report);
        expect(
          (context['budget'] as Map)['payload_bytes'],
          utf8.encode(rendered).length,
        );
        expect(rendered, isNot(contains('private_config_marker')));
        return report;
      }

      record('exact', activeProfile, activeVersion);
      record('other_version', activeProfile, '1.2.3-rc.1+build.4');
      record('other_identity', 'recorded_other', activeVersion);
      record('unknown_identity', null, null);
      record('unknown_version', activeProfile, null);
      final before = files();

      await checkComparison(
        'exact',
        status: 'match',
        identity: 'match',
        version: 'match',
      );
      final otherVersion = await checkComparison(
        'other_version',
        status: 'mismatch',
        identity: 'match',
        version: 'mismatch',
      );
      expect(jsonEncode(otherVersion), isNot(contains(activeVersion)));
      final otherIdentity = await checkComparison(
        'other_identity',
        status: 'mismatch',
        identity: 'mismatch',
        version: 'not_comparable',
      );
      expect(jsonEncode(otherIdentity), isNot(contains(activeProfile)));
      await checkComparison(
        'unknown_identity',
        status: 'unknown',
        identity: 'unknown',
        version: 'not_comparable',
      );
      await checkComparison(
        'unknown_version',
        status: 'unknown',
        identity: 'match',
        version: 'unknown',
      );
      final exported = await cli([
        'feature',
        'export',
        'catalog',
        'other_identity',
      ], 0);
      expect(exported, isNot(contains('planning')));
      expect((exported['feature'] as Map)['profile'], 'recorded_other');
      expect(jsonEncode(exported), isNot(contains(activeProfile)));
      expect(files(), before);

      write('devkit.yaml', config);
      final unpinned = files();
      await checkComparison(
        'exact',
        status: 'unknown',
        identity: 'match',
        version: 'unknown',
      );
      expect(files(), unpinned);
    },
  );

  test('plans v3 unknown, empty, partial and recorded requirements', () async {
    write('devkit.yaml', 'schema_version: 1\nprofile: minimal\n');
    const unknown = {
      'status': 'unknown',
      'entries': null,
      'unknown_entries': null,
    };
    const none = {'status': 'none', 'entries': 0, 'unknown_entries': 0};
    const partial = {'status': 'partial', 'entries': 1, 'unknown_entries': 1};
    const recorded = {'status': 'recorded', 'entries': 1, 'unknown_entries': 0};
    const fixtures = [
      (
        name: 'unknown_navigation',
        navigation: null,
        permissions: [],
        navigationEvidence: unknown,
        permissionEvidence: none,
      ),
      (
        name: 'recorded_navigation',
        navigation: [
          {
            'id': 'open_inventory',
            'kind': 'entry',
            'destination': '/inventory',
          },
        ],
        permissions: [
          {'id': 'verify_access', 'requirement': null},
        ],
        navigationEvidence: recorded,
        permissionEvidence: partial,
      ),
      (
        name: 'partial_navigation',
        navigation: [
          {'id': 'after_save', 'kind': 'post_success', 'destination': null},
        ],
        permissions: null,
        navigationEvidence: partial,
        permissionEvidence: unknown,
      ),
      (
        name: 'none_navigation',
        navigation: [],
        permissions: [
          {'id': 'view_inventory', 'requirement': 'Ask the inventory owner.'},
        ],
        navigationEvidence: none,
        permissionEvidence: recorded,
      ),
    ];
    for (final fixture in fixtures) {
      write(
        '.devkit/features/catalog/${fixture.name}.yaml',
        jsonEncode({
          'schema_version': 3,
          'scope': 'catalog',
          'name': fixture.name,
          'type': 'read',
          'profile': null,
          'profile_version': null,
          'requirements': ['Show project-owned inventory.'],
          'acceptance': ['Show an empty state.'],
          'navigation': fixture.navigation,
          'permissions': fixture.permissions,
        }),
      );
    }
    final before = files();

    for (final fixture in fixtures) {
      final report = await cli(['feature', 'plan', 'catalog', fixture.name], 0);
      final planning = report['planning'] as Map;
      final evidence = planning['requirement_evidence'] as Map;
      expect(evidence, {
        'navigation': fixture.navigationEvidence,
        'permissions': fixture.permissionEvidence,
      });
      final steps = (planning['steps'] as List).cast<Map>();
      for (final (field, action) in [
        ('navigation', 'review_navigation_requirements'),
        ('permissions', 'review_permission_requirements'),
      ]) {
        final review = steps.where((step) => step['action'] == action);
        if (evidence[field]['status'] == 'none') {
          expect(review, isEmpty);
        } else {
          expect(review.single, containsPair('status', 'pending'));
          expect(review.single, containsPair('source', 'feature.$field'));
        }
      }
      final exported = await cli([
        'feature',
        'export',
        'catalog',
        fixture.name,
      ], 0);
      final feature = exported['feature'] as Map;
      expect(feature, containsPair('navigation', fixture.navigation));
      expect(feature, containsPair('permissions', fixture.permissions));
      expect(report['feature'], feature);
    }
    expect(files(), before);
  });

  test(
    'exports redacted v3 evidence with exact fingerprints and payload bytes',
    () async {
      const profile = 'inventory_fixture';
      const version = '1.2.3-rc.1+build';
      const path = '.devkit/features/catalog/inventory.yaml';
      const command = ['feature', 'export', 'catalog', 'inventory'];
      write(
        'profile.yaml',
        'schema_version: 1\nid: $profile\nversion: $version\n',
      );
      await cli(['profile', 'import', 'profile.yaml'], 0);
      write('devkit.yaml', '''
schema_version: 1
profile: $profile
profile_version: $version
''');
      write(path, '''
schema_version: 3
scope: catalog
name: inventory
type: write
profile: $profile
profile_version: $version
requirements: [Update the displayed inventory.]
acceptance: [Show the saved item.]
navigation:
  - id: show_item
    kind: transition
    destination: 'Open [prototype](https://www.figma.com/design/fixture) in München.'
  - id: after_save
    kind: post_success
    destination: null
permissions:
  - id: review_editor_access
    requirement: 'Ask [owner](https://fixture_handle@mirror.example.invalid/permission) before sharing.'
''');
      final before = files();

      final exported = await cli(command, 0);
      final feature = exported['feature'] as Map;
      expect(exported['schema_version'], 1);
      expect(feature['schema_version'], 3);
      expect(feature['profile'], profile);
      expect(feature['profile_version'], version);
      expect(feature['navigation'], [
        {
          'id': 'show_item',
          'kind': 'transition',
          'destination': 'Open [prototype]([Figma link omitted]) in München.',
        },
        {'id': 'after_save', 'kind': 'post_success', 'destination': null},
      ]);
      expect(feature['permissions'], [
        {
          'id': 'review_editor_access',
          'requirement':
              'Ask [owner]([Credential-bearing link omitted]) before sharing.',
        },
      ]);
      final manifest = exported['context_manifest'] as Map;
      final resource = (manifest['resources'] as List).single as Map;
      expect(resource['path'], path);
      expect(resource['included_fields'], feature.keys.toList());
      expect(
        (resource['fingerprint'] as Map)['value'],
        sha256.convert(utf8.encode(jsonEncode(feature))).toString(),
      );
      expect(manifest['redacted_figma_links'], 1);
      expect(manifest['redacted_credential_links'], 1);
      expect(
        (manifest['budget'] as Map)['payload_bytes'],
        utf8.encode(jsonEncode(exported)).length,
      );
      expect(jsonEncode(exported), isNot(contains('fixture_handle')));
      expect(jsonEncode(exported), isNot(contains('figma.com')));

      final plan = await cli(['feature', 'plan', 'catalog', 'inventory'], 0);
      expect(plan['feature'], feature);
      final planning = plan['planning'] as Map;
      expect(planning['profile_comparison'], {
        'status': 'match',
        'identity': 'match',
        'version': 'match',
      });
      final steps = (planning['steps'] as List).cast<Map>();
      final permissionReview = steps.singleWhere(
        (step) => step['action'] == 'review_permission_requirements',
      );
      expect(permissionReview, containsPair('status', 'pending'));
      expect(permissionReview, containsPair('source', 'feature.permissions'));
      await cli([...command, '--max-bytes', '1'], 2);
      expect(files(), before);
    },
  );
}
