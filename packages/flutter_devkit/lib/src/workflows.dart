import 'dart:collection';
import 'dart:convert';

/// A versioned dependency plan for application-registered actions.
///
/// A document contains `schema_version: 1`, optional `name`, and a non-empty
/// `steps` list. Each step has an `id`, an allowlisted `action`, optional
/// `depends_on` step IDs, and an optional JSON-compatible `input` object.
/// Dependencies do not expose data from one action to another.
final class WorkflowPlan {
  WorkflowPlan._(this._steps);

  factory WorkflowPlan.fromDocument(
    Map<String, dynamic> document, {
    required Set<String> allowedActions,
  }) {
    _checkKeys(document, const {'schema_version', 'name', 'steps'}, 'Workflow');
    final version = document['schema_version'];
    if (version is! int || version != 1) {
      throw const FormatException('Expected workflow schema_version: 1.');
    }
    if (document.containsKey('name')) {
      _identifier(document['name'], 'Workflow name');
    }
    final definitions = document['steps'];
    if (definitions is! List || definitions.isEmpty) {
      throw const FormatException('Workflow steps must be a non-empty list.');
    }

    final steps = <_Step>[];
    final positions = <String, int>{};
    for (final definition in definitions) {
      final step = _Step.fromDocument(definition, allowedActions);
      if (positions.containsKey(step.id)) {
        throw FormatException('Duplicate workflow step: ${step.id}.');
      }
      positions[step.id] = steps.length;
      steps.add(step);
    }

    return WorkflowPlan._(_order(steps, positions));
  }

  final List<_Step> _steps;

  /// Topological order, preferring the earliest declaration among ready steps.
  List<String> get orderedIds =>
      List.unmodifiable(_steps.map((step) => step.id));

  /// Runs a plan sequentially in its stable order.
  ///
  /// An adapter returns a JSON-compatible object with status `ok`, `partial`
  /// or `failed`. A thrown exception or invalid result marks the step failed.
  /// Steps with an unsuccessful prerequisite are skipped. Independent steps
  /// remain eligible to run.
  Future<List<Map<String, Object?>>> run(
    Future<Map<String, Object?>> Function(
      String action,
      Map<String, dynamic> input,
    )
    execute,
  ) async {
    final statuses = <String, String>{};
    final results = <Map<String, Object?>>[];
    for (final step in _steps) {
      final blockedBy = step.dependencies
          .where((id) => statuses[id] != 'ok')
          .toList();
      final outcome = blockedBy.isEmpty
          ? await _executeStep(step, execute)
          : {'status': 'skipped', 'blocked_by': blockedBy};
      statuses[step.id] = outcome['status'] as String;
      results.add({'id': step.id, 'action': step.action, ...outcome});
    }
    return results;
  }
}

Future<Map<String, Object?>> _executeStep(
  _Step step,
  Future<Map<String, Object?>> Function(String, Map<String, dynamic>) execute,
) async {
  final Map<String, Object?> response;
  try {
    response = await execute(step.action, step.input);
  } catch (_) {
    return const {'status': 'failed', 'message': 'The action failed.'};
  }

  final status = response['status'];
  if (!const {'ok', 'partial', 'failed'}.contains(status)) {
    return const {
      'status': 'failed',
      'message': 'The action returned an unsupported status.',
    };
  }
  try {
    final result = _jsonObject(response, 'Action result', HashSet.identity());
    return {'status': status, 'result': result};
  } on FormatException {
    return const {
      'status': 'failed',
      'message': 'The action returned a result that is not JSON-compatible.',
    };
  }
}

List<_Step> _order(List<_Step> steps, Map<String, int> positions) {
  final counts = steps.map((step) => step.dependencies.length).toList();
  final dependents = List.generate(steps.length, (_) => <int>[]);
  final ready = SplayTreeSet<int>();
  for (var index = 0; index < steps.length; index++) {
    final step = steps[index];
    if (counts[index] == 0) ready.add(index);
    for (final dependency in step.dependencies) {
      final position = positions[dependency];
      if (position == null) {
        throw FormatException(
          'Workflow step ${step.id} depends on unknown step $dependency.',
        );
      }
      dependents[position].add(index);
    }
  }

  final ordered = <_Step>[];
  while (ready.isNotEmpty) {
    final index = ready.first;
    ready.remove(index);
    ordered.add(steps[index]);
    for (final dependent in dependents[index]) {
      counts[dependent]--;
      if (counts[dependent] == 0) ready.add(dependent);
    }
  }
  if (ordered.length < steps.length) {
    final blocked = Iterable.generate(steps.length)
        .where((index) => counts[index] != 0)
        .map((index) => steps[index].id)
        .join(', ');
    throw FormatException('Workflow dependency cycle blocks: $blocked.');
  }
  return List.unmodifiable(ordered);
}

final class _Step {
  const _Step(this.id, this.action, this.dependencies, this.input);

  factory _Step.fromDocument(Object? value, Set<String> allowedActions) {
    if (value is! Map || value.keys.any((key) => key is! String)) {
      throw const FormatException('Workflow steps must be objects.');
    }
    final data = value.cast<String, dynamic>();
    final id = _identifier(data['id'], 'Step id');
    _checkKeys(data, const {'id', 'action', 'depends_on', 'input'}, 'Step $id');
    final action = data['action'];
    if (action is! String || !allowedActions.contains(action)) {
      throw FormatException(
        'Step $id must select a registered workflow action.',
      );
    }

    final dependencies = <String>{};
    if (data.containsKey('depends_on')) {
      final raw = data['depends_on'];
      if (raw is! List) {
        throw FormatException('Step $id depends_on must be a list.');
      }
      for (final value in raw) {
        final dependency = _identifier(value, 'Step $id dependency');
        if (!dependencies.add(dependency)) {
          throw FormatException('Step $id repeats dependency $dependency.');
        }
      }
    }
    final input = data.containsKey('input')
        ? _jsonObject(data['input'], 'Step $id input', HashSet.identity())
        : const <String, dynamic>{};

    return _Step(id, action, Set.unmodifiable(dependencies), input);
  }

  final String id;
  final String action;
  final Set<String> dependencies;
  final Map<String, dynamic> input;
}

String _identifier(Object? value, String label) {
  if (value is! String || !RegExp(r'^[a-z][a-z0-9_-]*$').hasMatch(value)) {
    throw FormatException('$label must be a lowercase identifier.');
  }
  return value;
}

void _checkKeys(
  Map<String, dynamic> data,
  Set<String> supported,
  String label,
) {
  for (final key in data.keys) {
    if (!supported.contains(key)) {
      throw FormatException('$label has unsupported key ${jsonEncode(key)}.');
    }
  }
}

Map<String, dynamic> _jsonObject(
  Object? value,
  String label,
  Set<Object> ancestors,
) {
  if (value is! Map || value.keys.any((key) => key is! String)) {
    throw FormatException('$label must be an object with string keys.');
  }
  if (!ancestors.add(value)) {
    throw FormatException('$label contains a cyclic value.');
  }
  final copy = Map<String, dynamic>.unmodifiable({
    for (final entry in value.entries)
      entry.key as String: _jsonValue(entry.value, label, ancestors),
  });
  ancestors.remove(value);
  return copy;
}

Object? _jsonValue(Object? value, String label, Set<Object> ancestors) {
  if (value == null ||
      value is bool ||
      value is String ||
      (value is num && value.isFinite)) {
    return value;
  }
  if (value is Map) return _jsonObject(value, label, ancestors);
  if (value is List) {
    if (!ancestors.add(value)) {
      throw FormatException('$label contains a cyclic value.');
    }
    final copy = List<Object?>.unmodifiable(
      value.map((item) => _jsonValue(item, label, ancestors)),
    );
    ancestors.remove(value);
    return copy;
  }
  throw FormatException('$label contains a value that is not JSON-compatible.');
}
