import 'package:flutter_devkit/src/workflows.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const _allowed = {'config.validate', 'rules.validate', 'feature.inspect'};

WorkflowPlan _plan(List<Map<String, dynamic>> steps, {Object? version = 1}) =>
    WorkflowPlan.fromDocument({
      'schema_version': version,
      'steps': steps,
    }, allowedActions: _allowed);

Map<String, dynamic> _step(
  String id, {
  String action = 'config.validate',
  List<String> dependsOn = const [],
  Map<String, dynamic> input = const {},
}) => {'id': id, 'action': action, 'depends_on': dependsOn, 'input': input};

Matcher _formatError(String message) => isA<FormatException>().having(
  (error) => error.message,
  'message',
  contains(message),
);

void main() {
  test(
    'parses YAML and schedules earlier declarations as they become ready',
    () async {
      final manifest = loadYaml('''
schema_version: 1
name: project_checks
steps:
  - id: rules
    action: rules.validate
    depends_on: [config]
  - id: feature
    action: feature.inspect
    input:
      name: products
      report: {fields: [status, null], include_paths: true}
  - id: config
    action: config.validate
  - id: summary
    action: feature.inspect
    depends_on: [feature, rules]
''') as Map;
      final plan = WorkflowPlan.fromDocument(
        manifest.cast<String, dynamic>(),
        allowedActions: _allowed,
      );

      expect(plan.orderedIds, ['feature', 'config', 'rules', 'summary']);
      final calls = <String>[];
      final outcomes = await plan.run((action, input) async {
        calls.add(action);
        return {'status': 'ok', 'data': input};
      });
      expect(calls, [
        'feature.inspect',
        'config.validate',
        'rules.validate',
        'feature.inspect',
      ]);
      expect(outcomes.first, {
        'id': 'feature',
        'action': 'feature.inspect',
        'status': 'ok',
        'result': {
          'status': 'ok',
          'data': {
            'name': 'products',
            'report': {
              'fields': ['status', null],
              'include_paths': true,
            },
          },
        },
      });
      expect(outcomes.last['status'], 'ok');
    },
  );

  test('skips dependent branches after partial and failed outcomes', () async {
    final plan = _plan([
      _step('partial', action: 'rules.validate'),
      _step('after-partial', dependsOn: ['partial']),
      _step('failed', action: 'feature.inspect'),
      _step('after-failed', dependsOn: ['failed']),
      _step('after-both', dependsOn: ['after-partial', 'after-failed']),
      _step('independent'),
    ]);
    final calls = <String>[];
    final outcomes = await plan.run((action, input) async {
      calls.add(action);
      return {
        'status': switch (action) {
          'rules.validate' => 'partial',
          'feature.inspect' => 'failed',
          _ => 'ok',
        },
      };
    });
    expect(calls, ['rules.validate', 'feature.inspect', 'config.validate']);
    expect(outcomes.map((step) => step['status']), [
      'partial',
      'skipped',
      'failed',
      'skipped',
      'skipped',
      'ok',
    ]);
    expect(outcomes[1]['blocked_by'], ['partial']);
    expect(outcomes[3]['blocked_by'], ['failed']);
    expect(outcomes[4]['blocked_by'], ['after-partial', 'after-failed']);
  });

  test(
    'sanitizes callbacks that throw and rejects invalid result records',
    () async {
      final plan = _plan([
        _step('throwing', action: 'feature.inspect'),
        _step('unsupported-status', action: 'rules.validate'),
        _step('invalid-value', input: {'invalid': true}),
        _step('normal'),
      ]);
      final response = await plan.run((action, input) async {
        if (action == 'feature.inspect') throw StateError('private stack');
        if (action == 'rules.validate') return {'status': 'done'};
        if (input['invalid'] == true) {
          return {'status': 'ok', 'value': double.nan};
        }
        return {'status': 'ok'};
      });
      expect(response.map((step) => step['status']), [
        'failed',
        'failed',
        'failed',
        'ok',
      ]);
      expect(response.first.toString(), isNot(contains('private stack')));
      expect(response[1]['message'], contains('unsupported status'));
      expect(response[2]['message'], contains('JSON-compatible'));
    },
  );

  test('keeps plan inputs and adapter result snapshots immutable', () async {
    final nested = {
      'target': ['first'],
    };
    final plan = _plan([_step('inspect', input: nested)]);
    nested['target']!.add('injected');

    final resultData = ['original'];
    final outcomes = await plan.run((action, input) async {
      expect(input['target'], ['first']);
      expect(() => input['new'] = 'injected', throwsUnsupportedError);
      expect(
        () => (input['target'] as List).add('injected'),
        throwsUnsupportedError,
      );
      expect(() => plan.orderedIds.add('injected'), throwsUnsupportedError);
      return {'status': 'ok', 'data': resultData};
    });
    resultData.add('later mutation');
    expect((outcomes.single['result'] as Map)['data'], ['original']);
  });

  test('rejects unsupported actions, versions, and unknown schema keys', () {
    expect(
      () => _plan([_step('inspect', action: 'shell.run')]),
      throwsA(_formatError('registered workflow action')),
    );
    expect(
      () => _plan([_step('inspect')], version: '1'),
      throwsA(_formatError('schema_version')),
    );
    expect(
      () => _plan([_step('inspect')], version: 1.0),
      throwsA(_formatError('schema_version')),
    );
    expect(
      () => _plan([
        {
          'id': 'audit',
          'action': 'config.validate',
          'depend_on': ['init'],
        },
      ]),
      throwsA(_formatError('unsupported key "depend_on"')),
    );
    expect(() => _plan([]), throwsA(_formatError('non-empty list')));
  });

  test('rejects missing dependencies, duplicate IDs and duplicate edges', () {
    expect(
      () => _plan([
        _step('check', dependsOn: ['unknown']),
      ]),
      throwsA(_formatError('depends on unknown step unknown')),
    );
    expect(
      () => _plan([_step('check'), _step('check')]),
      throwsA(_formatError('Duplicate workflow step: check')),
    );
    expect(
      () => _plan([
        _step('init'),
        _step('check', dependsOn: ['init', 'init']),
      ]),
      throwsA(_formatError('repeats dependency init')),
    );
  });

  test('rejects cyclic prerequisites before any actions run', () {
    expect(
      () => _plan([
        _step('first', dependsOn: ['first']),
      ]),
      throwsA(_formatError('cycle blocks: first')),
    );
    expect(
      () => _plan([
        _step('first', dependsOn: ['second']),
        _step('second', dependsOn: ['first']),
        _step('future', dependsOn: ['second']),
        _step('independent'),
      ]),
      throwsA(_formatError('cycle blocks: first, second, future')),
    );
  });

  test('rejects invalid and cyclic input data', () {
    expect(
      () => _plan([
        _step(
          'first',
          input: {
            'map': {1: 'invalid'},
          },
        ),
      ]),
      throwsA(_formatError('string keys')),
    );
    expect(
      () => _plan([
        _step('first', input: {'num': double.infinity}),
      ]),
      throwsA(_formatError('JSON-compatible')),
    );

    final cycle = <Object?>[];
    cycle.add({'again': cycle});
    expect(
      () => _plan([
        _step('first', input: {'cycle': cycle}),
      ]),
      throwsA(_formatError('cyclic value')),
    );
  });
}
