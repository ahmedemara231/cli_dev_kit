import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test(
    'plans a feature with scoped decisions and pending review steps',
    () async {
      final root = Directory.systemTemp.createTempSync('devkit-feature-plan-');
      addTearDown(() => root.deleteSync(recursive: true));

      void write(String relative, String contents) =>
          File(p.joinAll([root.path, ...relative.split('/')]))
            ..createSync(recursive: true)
            ..writeAsStringSync(contents);

      Future<Map<String, dynamic>> cli(
        List<String> command,
        int expected,
      ) async {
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

      void decision(
        String id,
        String title, {
        String feature = 'catalog/inventory',
        String status = 'accepted',
        List<String> supersedes = const [],
        List<String> alternatives = const [],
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
            },
            'alternatives': alternatives,
            'supersedes': supersedes,
          }),
        );
      }

      Map<String, String> files() => {
        for (final file in root.listSync(recursive: true).whereType<File>())
          p.relative(file.path, from: root.path): file.readAsStringSync(),
      };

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
        alternatives: [
          'Use [prototype](https://www.figma.com/design/local-fixture).',
          'Use [mirror](https://fixture_handle@mirror.example.invalid/asset).',
        ],
      );
      decision('ADR-004', 'Proposed decision', status: 'proposed');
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
      final steps = (planning['steps'] as List).cast<Map>();
      expect(steps, everyElement(containsPair('status', 'pending')));
      final actions = {for (final step in steps) step['action']: step};
      expect(
        actions['resolve_unknowns'],
        containsPair('source', 'feature.unknowns'),
      );
      expect(
        actions['review_recorded_decisions'],
        containsPair('decision_ids', ['ADR-003']),
      );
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
      expect(resources.last['path'], '.devkit/decisions/ADR-003.yaml');
      expect(
        resources.last['included_fields'],
        contains('rejected_alternatives'),
      );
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
    },
  );
}
