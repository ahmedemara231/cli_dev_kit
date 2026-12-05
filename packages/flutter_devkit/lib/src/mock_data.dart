import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:yaml/yaml.dart';

import 'project.dart';
import 'security.dart';

/// Generates synthetic JSON from a caller-selected project schema file.
///
/// The file contains a standalone OpenAPI-compatible Schema Object. Its use
/// as a source of API requirements is the caller's decision.
final class MockDataGenerator {
  MockDataGenerator(this._project);

  final Project _project;

  /// Generates a flat object or an array of flat objects using [seed].
  ///
  /// Success includes required properties. An empty fixture must satisfy the
  /// schema's required properties and array item count.
  Object generate(
    String schemaPath, {
    required String scenario,
    required int seed,
  }) {
    if (scenario != 'success' && scenario != 'empty') {
      throw const FormatException('Expected the success or empty scenario.');
    }
    final file = File(_project.resolve(schemaPath));
    final Map<String, dynamic> schema;
    try {
      schema = readYamlObject(file);
    } on YamlException {
      throw const FormatException(
        'Fixture schema contains invalid YAML or JSON.',
      );
    }

    switch (schema['type']) {
      case 'object':
        final fields = _objectFields(schema);
        if (scenario == 'empty' && fields.isNotEmpty) {
          throw const FormatException(
            'An empty object would omit required fixture properties.',
          );
        }
        return _generateObject(fields, seed, 0);
      case 'array':
        _checkKeywords(schema, const {'type', 'items', 'minItems', 'maxItems'});
        final fields = _objectFields(schema['items']);
        final minimum = _nonnegativeInteger(schema, 'minItems') ?? 0;
        final maximum = _nonnegativeInteger(schema, 'maxItems');
        final rows = scenario == 'empty' ? 0 : math.max(1, minimum);
        if (rows < minimum || (maximum != null && rows > maximum)) {
          throw const FormatException(
            'The scenario does not satisfy the fixture array item limits.',
          );
        }
        if (rows > _maxRows) {
          throw const FormatException(
            'Fixture generation supports up to 32 rows.',
          );
        }
        return [
          for (var row = 0; row < rows; row++)
            _generateObject(fields, seed, row),
        ];
      default:
        throw const FormatException(
          'Expected a standalone fixture schema of type object or array.',
        );
    }
  }
}

typedef _ScalarFixture = Object Function(Digest digest);

const _maxRows = 32;
const _maxFields = 64;
const _maxTextLength = 1024;
const _maxMagnitude = 1000000000;
const _scalarKeywords = {'type', 'nullable', 'x-sensitive'};
const _annotations = {
  'title',
  'description',
  'default',
  'example',
  'examples',
  'deprecated',
};
final _fixturePropertyName = RegExp(r'^[a-zA-Z_][a-zA-Z0-9_.-]{0,127}$');
final _propertySeparators = RegExp(r'[^a-z0-9]');
const _sensitiveTerms = [
  'password',
  'passwd',
  'secret',
  'token',
  'credential',
  'apikey',
  'authorization',
  'privatekey',
  'creditcard',
  'socialsecurity',
  'sessionid',
];

Map<String, _ScalarFixture> _objectFields(Object? schema) {
  if (schema is! Map<String, dynamic> || schema['type'] != 'object') {
    throw const FormatException('Expected a flat object fixture schema.');
  }
  _checkKeywords(schema, const {
    'type',
    'properties',
    'required',
    'additionalProperties',
  });
  if (schema.containsKey('additionalProperties') &&
      schema['additionalProperties'] is! bool) {
    throw const FormatException('Expected boolean additionalProperties.');
  }
  final properties = schema.containsKey('properties')
      ? schema['properties']
      : <String, dynamic>{};
  final required = schema.containsKey('required')
      ? schema['required']
      : <String>[];
  if (properties is! Map<String, dynamic> ||
      required is! List ||
      required.any(
        (name) => name is! String || !properties.containsKey(name),
      ) ||
      required.toSet().length != required.length) {
    throw const FormatException(
      'Required fixture properties must be unique names declared in properties.',
    );
  }
  if (required.length > _maxFields) {
    throw const FormatException(
      'Fixtures support up to 64 required properties.',
    );
  }
  return {
    for (final name in required.cast<String>().toList()..sort())
      name: _scalarFixture(name, properties[name]),
  };
}

_ScalarFixture _scalarFixture(String name, Object? schema) {
  if (schema is! Map<String, dynamic>) {
    throw const FormatException(
      'Expected a schema for each required property.',
    );
  }
  if (!_fixturePropertyName.hasMatch(name)) {
    throw const FormatException('Unsupported fixture property name.');
  }
  final normalizedName = name.toLowerCase().replaceAll(_propertySeparators, '');
  if (_sensitiveTerms.any(normalizedName.contains) ||
      const {'ssn', 'cvv', 'pin'}.contains(normalizedName) ||
      schema['x-sensitive'] == true ||
      schema['format'] == 'password' ||
      secretFindings(name, 'fixture.property').isNotEmpty) {
    throw const FormatException(
      'Required sensitive fixture properties need review.',
    );
  }
  for (final annotation in const ['nullable', 'x-sensitive']) {
    if (schema.containsKey(annotation) && schema[annotation] is! bool) {
      throw const FormatException(
        'Expected boolean fixture property annotations.',
      );
    }
  }

  final type = schema['type'];
  switch (type) {
    case 'string':
      _checkKeywords(schema, const {
        ..._scalarKeywords,
        'minLength',
        'maxLength',
      });
      return _stringFixture(schema);
    case 'integer' || 'number':
      _checkKeywords(schema, const {..._scalarKeywords, 'minimum', 'maximum'});
      return _numericFixture(schema, integer: type == 'integer');
    case 'boolean':
      _checkKeywords(schema, _scalarKeywords);
      return (digest) => _sample(digest).isEven;
    default:
      throw const FormatException(
        'Expected required fixture properties to be scalar.',
      );
  }
}

_ScalarFixture _stringFixture(Map<String, dynamic> schema) {
  final minimum = _nonnegativeInteger(schema, 'minLength') ?? 0;
  final maximum = _nonnegativeInteger(schema, 'maxLength');
  if (maximum != null && maximum < minimum) {
    throw const FormatException('Conflicting fixture string lengths.');
  }
  if (minimum > _maxTextLength) {
    throw const FormatException(
      'Fixture strings support up to 1024 characters.',
    );
  }
  final length = math.max(minimum, math.min(maximum ?? 24, 24));
  return (digest) {
    final hex = digest.toString();
    final prefix = length > 10 ? 'synthetic_' : '';
    return '$prefix${hex * (length ~/ hex.length + 1)}'.substring(0, length);
  };
}

_ScalarFixture _numericFixture(
  Map<String, dynamic> schema, {
  required bool integer,
}) {
  final minimum = _bound(schema, 'minimum');
  final maximum = _bound(schema, 'maximum');
  final lower = minimum ?? (maximum == null ? 0 : maximum - 100);
  final upper = maximum ?? (minimum == null ? 100 : minimum + 100);
  if (lower > upper) {
    throw const FormatException('Conflicting fixture numeric bounds.');
  }
  if (integer) {
    final first = lower.ceil();
    final last = upper.floor();
    if (first > last) {
      throw const FormatException('Fixture numeric bounds contain no integer.');
    }
    return (digest) => first + _sample(digest) % (last - first + 1);
  }
  return (digest) {
    final fraction = _sample(digest) / 0xffffffff;
    return (lower + (upper - lower) * fraction).clamp(lower, upper);
  };
}

void _checkKeywords(Map<String, dynamic> schema, Set<String> supported) {
  if (schema.keys.any(
    (key) => !supported.contains(key) && !_annotations.contains(key),
  )) {
    throw const FormatException('Unsupported fixture schema keyword.');
  }
}

int? _nonnegativeInteger(Map<String, dynamic> schema, String key) {
  if (!schema.containsKey(key)) return null;
  final value = schema[key];
  if (value is! int || value < 0) {
    throw FormatException('Expected a nonnegative integer for $key.');
  }
  return value;
}

num? _bound(Map<String, dynamic> schema, String key) {
  if (!schema.containsKey(key)) return null;
  final value = schema[key];
  if (value is! num ||
      !value.isFinite ||
      value < -_maxMagnitude ||
      value > _maxMagnitude) {
    throw FormatException('Expected a finite $key within one billion of zero.');
  }
  return value;
}

Map<String, Object> _generateObject(
  Map<String, _ScalarFixture> fields,
  int seed,
  int row,
) => {
  for (final field in fields.entries)
    field.key: field.value(
      sha256.convert(utf8.encode(jsonEncode([seed, row, field.key]))),
    ),
};

int _sample(Digest digest) =>
    digest.bytes.take(4).fold(0, (value, byte) => value * 256 + byte);
