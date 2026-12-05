import 'dart:convert';
import 'dart:io';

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
}
