import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:yaml/yaml.dart';

import 'project.dart';
import 'security.dart';
import 'snapshot_reader.dart';

enum FixtureBoundary { minimum, maximum }

/// Generates synthetic JSON from a caller-selected project schema file.
///
/// The file contains a standalone OpenAPI-compatible Schema Object. Its use
/// as a source of API requirements is the caller's decision.
final class MockDataGenerator {
  MockDataGenerator(this._project);

  final Project _project;

  /// Generates an object or an array of objects using [seed].
  ///
  /// Success includes required properties. An empty fixture must satisfy the
  /// schema's required properties and array item count.
  Object generate(
    String schemaPath, {
    required String scenario,
    required int seed,
  }) => capture(schemaPath, scenario: scenario, seed: seed).fixture;

  /// Captures the exact schema bytes used for the synthetic fixture.
  ({Object fixture, String sha256}) capture(
    String schemaPath, {
    required String scenario,
    required int seed,
    FixtureBoundary? boundary,
    String? boundaryProperty,
    String? omittedProperty,
  }) {
    if (!const {
      'success',
      'empty',
      'nullables',
      'error',
      'boundary',
      'missing_optional',
    }.contains(scenario)) {
      throw const FormatException(
        'Expected success, empty, nullables, error, boundary or missing_optional.',
      );
    }
    if ((scenario == 'boundary') != (boundary != null) ||
        (boundaryProperty != null && boundary == null)) {
      throw const FormatException(
        'A boundary fixture requires an explicit bound.',
      );
    }
    if ((scenario == 'missing_optional') != (omittedProperty != null)) {
      throw const FormatException(
        'Select a property for the missing_optional scenario.',
      );
    }
    if (containsRecognizedCredential(schemaPath)) {
      throw const FormatException('Expected a safe fixture schema path.');
    }
    final captured = readSnapshotRecord(
      _project,
      schemaPath,
      (bytes) => {'bytes': bytes},
      const FormatException('Expected a bounded project-local fixture schema.'),
    );
    final Map<String, dynamic> schema;
    try {
      schema = decodeProjectYamlObject(
        captured.record['bytes'] as List<int>,
        'Fixture schema',
        boundExpandedText: true,
      );
    } on YamlException {
      throw const FormatException(
        'Fixture schema contains invalid YAML or JSON.',
      );
    }

    final fixture = switch (scenario) {
      'error' => generateResponseSchema(schema, seed: seed, scenario: scenario),
      'boundary' => _generateBoundaryFixture(
        schema,
        seed,
        boundary!,
        boundaryProperty,
      ),
      _ => _generateFixture(
        schema,
        scenario,
        seed,
        omittedProperty: omittedProperty,
      ),
    };
    return (
      fixture: scenario == 'nullables'
          ? _applyNullableDeclarations(fixture, schema)!
          : fixture,
      sha256: captured.sha256,
    );
  }

  /// Generates synthetic data from an explicitly selected response schema.
  static Object generateResponseSchema(
    Map<String, dynamic> schema, {
    required int seed,
    required String scenario,
    int? rows,
    String? itemsProperty,
    String? nullContinuationProperty,
    FixtureBoundary? boundary,
    String? boundaryProperty,
    String? omittedProperty,
    Map<String, dynamic>? Function(Map<String, dynamic>)? resolveSchema,
  }) {
    if (!const {
      'success',
      'empty',
      'nullables',
      'error',
      'pagination',
      'boundary',
      'missing_optional',
    }.contains(scenario)) {
      throw const FormatException(
        'Expected a success, empty, nullables, error, pagination, boundary or missing_optional response scenario.',
      );
    }
    if ((scenario == 'boundary') != (boundary != null) ||
        (boundaryProperty != null && boundary == null)) {
      throw const FormatException(
        'Select a boundary for the boundary scenario.',
      );
    }
    if ((scenario == 'missing_optional') != (omittedProperty != null)) {
      throw const FormatException(
        'Select a property for the missing_optional scenario.',
      );
    }
    if (scenario == 'error' && schema['type'] != 'object') {
      throw const FormatException(
        'An error fixture requires an object schema.',
      );
    }
    if (scenario == 'pagination' &&
        (schema['type'] != (itemsProperty == null ? 'array' : 'object') ||
            rows == null)) {
      throw const FormatException(
        'A pagination fixture requires an object list and a row count.',
      );
    }
    if (scenario != 'pagination' && (rows != null || itemsProperty != null)) {
      throw const FormatException(
        'A row count requires the pagination scenario.',
      );
    }
    if (nullContinuationProperty != null && itemsProperty == null) {
      throw const FormatException(
        'A null continuation requires cursor pagination.',
      );
    }
    if (boundary != null) {
      return _generateBoundaryFixture(
        schema,
        seed,
        boundary,
        boundaryProperty,
        resolveSchema: resolveSchema,
      );
    }
    final fixture = _generateFixture(
      schema,
      scenario,
      seed,
      resolveSchema: resolveSchema,
      requestedRows: itemsProperty == null ? rows : null,
      propertyRows: itemsProperty == null
          ? null
          : (property: itemsProperty, rows: rows!),
      nullContinuationProperty: nullContinuationProperty,
      omittedProperty: omittedProperty,
    );
    return scenario == 'nullables'
        ? _applyNullableDeclarations(fixture, schema, resolveSchema)!
        : fixture;
  }

  static Object _generateBoundaryFixture(
    Map<String, dynamic> schema,
    int seed,
    FixtureBoundary bound,
    String? property, {
    _SchemaResolver? resolveSchema,
  }) {
    if (schema['type'] == 'array' && property == null) {
      final keyword = bound == FixtureBoundary.minimum
          ? 'minItems'
          : 'maxItems';
      final rows = _nonnegativeInteger(schema, keyword);
      if (rows == null) {
        throw const FormatException(
          'The requested array item bound is undeclared.',
        );
      }
      return _generateFixture(
        schema,
        'boundary',
        seed,
        requestedRows: rows,
        resolveSchema: resolveSchema,
      );
    }
    if (schema['type'] == 'object' && property != null) {
      return _generateFixture(
        schema,
        'boundary',
        seed,
        propertyBoundary: (property: property, bound: bound),
        resolveSchema: resolveSchema,
      );
    }
    throw const FormatException(
      'Select an array item bound or a required numeric or string property.',
    );
  }

  static Object _generateFixture(
    Map<String, dynamic> schema,
    String scenario,
    int seed, {
    _SchemaResolver? resolveSchema,
    int? requestedRows,
    _PropertyBoundary? propertyBoundary,
    _PropertyRows? propertyRows,
    String? omittedProperty,
    String? nullContinuationProperty,
  }) {
    if (omittedProperty != null && schema['type'] != 'object') {
      throw const FormatException(
        'Optional omission requires an object fixture schema.',
      );
    }
    var remainingSchemaNodes = _maxFixtureNodes;
    void reserveSchemaNode() {
      if (remainingSchemaNodes == 0) {
        throw const FormatException('Fixture exceeds the schema node limit.');
      }
      remainingSchemaNodes--;
    }

    switch (schema['type']) {
      case 'object':
        final fields = _objectFields(
          schema,
          reserveSchemaNode,
          resolveSchema: resolveSchema,
          propertyBoundary: propertyBoundary,
          propertyRows: propertyRows,
          omittedProperty: omittedProperty,
          allowNullOnly: scenario == 'nullables',
          nullContinuationProperty: nullContinuationProperty,
        );
        if (scenario == 'empty' && fields.isNotEmpty) {
          throw const FormatException(
            'An empty object would omit required fixture properties.',
          );
        }
        return scenario == 'nullables' || nullContinuationProperty != null
            ? _generateObject<Object?>(fields, seed, 0)
            : _generateObject<Object>(fields, seed, 0);
      case 'array':
        _checkKeywords(schema, const {'type', 'items', 'minItems', 'maxItems'});
        final items = schema['items'];
        final fields = _objectFields(
          items is Map<String, dynamic>
              ? _resolveFixtureSchema(items, resolveSchema)
              : items,
          reserveSchemaNode,
          resolveSchema: resolveSchema,
          allowNullOnly: scenario == 'nullables',
        );
        final rows = _arrayLength(
          schema,
          empty: scenario == 'empty',
          requestedRows: requestedRows,
        );
        _checkFixtureSize(1 + rows * _objectSize(fields));
        if (scenario == 'nullables') {
          return [
            for (var row = 0; row < rows; row++)
              _generateObject<Object?>(fields, seed, row),
          ];
        }
        return [
          for (var row = 0; row < rows; row++)
            _generateObject<Object>(fields, seed, row),
        ];
      default:
        throw const FormatException(
          'Expected a standalone fixture schema of type object or array.',
        );
    }
  }
}

Object? _applyNullableDeclarations(
  Object? value,
  Map<String, dynamic> declaration, [
  _SchemaResolver? resolveSchema,
]) {
  final schema = _resolveFixtureSchema(declaration, resolveSchema);
  if ((schema['nullable'] == true ||
          _nullableFixtureScalar(schema['type']) != null) &&
      (!schema.containsKey('enum') ||
          (schema['enum'] as List).contains(null))) {
    return null;
  }
  if (value is Map<String, Object?>) {
    final properties = schema['properties'] as Map?;
    return {
      for (final entry in value.entries)
        entry.key: _applyNullableDeclarations(
          entry.value,
          properties![entry.key] as Map<String, dynamic>,
          resolveSchema,
        ),
    };
  }
  if (value is List) {
    final items = schema['items'] as Map<String, dynamic>;
    return [
      for (final item in value)
        _applyNullableDeclarations(item, items, resolveSchema),
    ];
  }
  return value;
}

String? _nullableFixtureScalar(Object? type) => switch (type) {
  ['null', final String scalar] || [final String scalar, 'null']
      when const {'string', 'integer', 'number', 'boolean'}.contains(scalar) =>
    scalar,
  _ => null,
};

typedef _FixtureRenderer = Object? Function(Digest digest);
typedef _SchemaResolver = Map<String, dynamic>? Function(Map<String, dynamic>);
typedef _PropertyBoundary = ({String property, FixtureBoundary bound});
typedef _PropertyRows = ({String property, int rows});
typedef _Fixture = ({int size, _FixtureRenderer render});

const _maxRows = 32;
const _maxFields = 64;
const _maxDepth = 12;
const _maxFixtureNodes = 4096;
const _maxEnumValues = 64;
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

Map<String, _Fixture> _objectFields(
  Object? schema,
  void Function() reserve, {
  int depth = 0,
  _SchemaResolver? resolveSchema,
  _PropertyBoundary? propertyBoundary,
  _PropertyRows? propertyRows,
  String? omittedProperty,
  String? nullContinuationProperty,
  bool allowNullOnly = false,
}) {
  if (schema is! Map<String, dynamic> || schema['type'] != 'object') {
    throw const FormatException('Expected an object fixture schema.');
  }
  _checkKeywords(schema, {
    'type',
    'properties',
    'required',
    'additionalProperties',
    if (depth != 0) ..._scalarKeywords,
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
  if (propertyBoundary != null &&
      !required.contains(propertyBoundary.property)) {
    throw const FormatException('Select a required fixture property.');
  }
  if (propertyRows != null && !required.contains(propertyRows.property)) {
    throw const FormatException('Select a required pagination items property.');
  }
  if (omittedProperty != null) {
    final declaration = properties[omittedProperty];
    if (declaration is! Map<String, dynamic> ||
        required.contains(omittedProperty)) {
      throw const FormatException(
        'Select a declared optional fixture property.',
      );
    }
    _checkFixtureProperty(
      omittedProperty,
      _resolveFixtureSchema(declaration, resolveSchema),
      isRequired: false,
    );
  }
  if (nullContinuationProperty != null &&
      !required.contains(nullContinuationProperty)) {
    throw const FormatException('Select a required cursor continuation.');
  }
  final fields = {
    for (final name in required.cast<String>().toList()..sort())
      name: _fieldFixture(
        name,
        properties[name],
        depth + 1,
        reserve,
        resolveSchema,
        boundary: propertyBoundary != null && propertyBoundary.property == name
            ? propertyBoundary.bound
            : null,
        requestedRows: propertyRows != null && propertyRows.property == name
            ? propertyRows.rows
            : null,
        allowNullOnly: allowNullOnly,
        forceNull: nullContinuationProperty == name,
      ),
  };
  _checkFixtureSize(_objectSize(fields));
  return fields;
}

_Fixture _fieldFixture(
  String name,
  Object? declaration,
  int depth,
  void Function() reserve,
  _SchemaResolver? resolveSchema, {
  FixtureBoundary? boundary,
  int? requestedRows,
  bool allowNullOnly = false,
  bool forceNull = false,
}) {
  reserve();
  if (depth > _maxDepth) {
    throw const FormatException('Fixture schema exceeds the nesting limit.');
  }
  if (declaration is! Map<String, dynamic>) {
    throw const FormatException(
      'Expected a schema for each required property.',
    );
  }
  final schema = _resolveFixtureSchema(declaration, resolveSchema);
  _checkFixtureProperty(name, schema);
  for (final annotation in const ['nullable', 'x-sensitive']) {
    if (schema.containsKey(annotation) && schema[annotation] is! bool) {
      throw const FormatException(
        'Expected boolean fixture property annotations.',
      );
    }
  }

  final nullableScalar = _nullableFixtureScalar(schema['type']);
  final type = nullableScalar ?? schema['type'];
  final enumValues = schema['enum'];
  final nullable = schema['nullable'] == true || nullableScalar != null;
  final enumAllowsNull = enumValues is List && enumValues.contains(null);
  final nullAllowed =
      (allowNullOnly || forceNull) && nullable && enumAllowsNull;
  if (forceNull &&
      (type != 'string' ||
          !nullable ||
          (schema.containsKey('enum') && !enumAllowsNull))) {
    throw const FormatException(
      'The cursor continuation schema must permit null.',
    );
  }
  if (requestedRows != null && type != 'array') {
    throw const FormatException(
      'Pagination items require an array of objects.',
    );
  }
  if (boundary != null &&
      !const {'integer', 'number', 'string'}.contains(type)) {
    throw const FormatException('Select a numeric or string fixture property.');
  }
  switch (type) {
    case 'object':
      final fields = _objectFields(
        schema,
        reserve,
        depth: depth,
        resolveSchema: resolveSchema,
        allowNullOnly: allowNullOnly,
      );
      return (
        size: _objectSize(fields),
        render: (digest) => allowNullOnly
            ? _renderNestedFields<Object?>(fields, digest)
            : _renderNestedFields<Object>(fields, digest),
      );
    case 'array':
      _checkKeywords(schema, const {
        ..._scalarKeywords,
        'items',
        'minItems',
        'maxItems',
      });
      var itemSchema = schema['items'];
      if (requestedRows != null) {
        if (itemSchema is Map<String, dynamic>) {
          itemSchema = _resolveFixtureSchema(itemSchema, resolveSchema);
        }
        if (itemSchema is! Map<String, dynamic> ||
            itemSchema['type'] != 'object') {
          throw const FormatException(
            'Pagination items require an array of objects.',
          );
        }
      }
      final item = _fieldFixture(
        '_item',
        itemSchema,
        depth + 1,
        reserve,
        resolveSchema,
        allowNullOnly: allowNullOnly,
      );
      final length = _arrayLength(
        schema,
        empty: schema['maxItems'] == 0,
        requestedRows: requestedRows,
      );
      final size = 1 + length * item.size;
      _checkFixtureSize(size);
      return (
        size: size,
        render: (digest) => allowNullOnly
            ? _renderItems<Object?>(item, length, digest)
            : _renderItems<Object>(item, length, digest),
      );
    case 'string':
      _checkKeywords(schema, const {
        ..._scalarKeywords,
        'minLength',
        'maxLength',
        'enum',
      });
      final render = _stringFixture(
        schema,
        boundary: boundary,
        nullAllowed: nullAllowed,
      );
      return (size: 1, render: forceNull ? (_) => null : render);
    case 'integer' || 'number':
      _checkKeywords(schema, const {
        ..._scalarKeywords,
        'minimum',
        'maximum',
        'enum',
      });
      return (
        size: 1,
        render: _numericFixture(
          schema,
          integer: type == 'integer',
          boundary: boundary,
          nullAllowed: nullAllowed,
        ),
      );
    case 'boolean':
      _checkKeywords(schema, const {..._scalarKeywords, 'enum'});
      if (schema.containsKey('enum')) {
        final choices = _fixtureEnum<bool>(
          schema['enum'],
          (value) => value is bool ? value : null,
          nullAllowed: nullAllowed,
        );
        if (choices.isEmpty) return (size: 1, render: (_) => null);
        return (
          size: 1,
          render: (digest) => choices[_sample(digest) % choices.length],
        );
      }
      return (size: 1, render: (digest) => _sample(digest).isEven);
    default:
      throw const FormatException('Unsupported required fixture schema type.');
  }
}

void _checkFixtureProperty(
  String name,
  Map<String, dynamic> schema, {
  bool isRequired = true,
}) {
  if (!_fixturePropertyName.hasMatch(name)) {
    throw const FormatException('Unsupported fixture property name.');
  }
  final normalizedName = name.toLowerCase().replaceAll(_propertySeparators, '');
  if (_sensitiveTerms.any(normalizedName.contains) ||
      const {'ssn', 'cvv', 'pin'}.contains(normalizedName) ||
      schema['x-sensitive'] == true ||
      schema['format'] == 'password' ||
      secretFindings(name, 'fixture.property').isNotEmpty) {
    throw FormatException(
      '${isRequired ? 'Required' : 'Optional'} sensitive fixture properties need review.',
    );
  }
}

Map<String, dynamic> _resolveFixtureSchema(
  Map<String, dynamic> schema,
  _SchemaResolver? resolveSchema,
) {
  if (resolveSchema == null) return schema;
  return resolveSchema(schema) ??
      (throw const FormatException('Fixture schema reference is unavailable.'));
}

int _arrayLength(
  Map<String, dynamic> schema, {
  bool empty = false,
  int? requestedRows,
}) {
  final minimum = _nonnegativeInteger(schema, 'minItems') ?? 0;
  final maximum = _nonnegativeInteger(schema, 'maxItems');
  final rows = requestedRows ?? (empty ? 0 : math.max(1, minimum));
  if (rows < minimum || (maximum != null && rows > maximum)) {
    throw const FormatException(
      'The scenario does not satisfy the fixture array item limits.',
    );
  }
  if (rows > _maxRows) {
    throw const FormatException('Fixture generation supports up to 32 rows.');
  }
  return rows;
}

int _objectSize(Map<String, _Fixture> fields) =>
    fields.values.fold(1, (size, field) => size + field.size);

void _checkFixtureSize(int size) {
  if (size > _maxFixtureNodes) {
    throw const FormatException('Fixture exceeds the generated value limit.');
  }
}

Digest _nestedDigest(Digest parent, Object key) =>
    sha256.convert(utf8.encode(jsonEncode([parent.toString(), key])));

_FixtureRenderer _stringFixture(
  Map<String, dynamic> schema, {
  FixtureBoundary? boundary,
  required bool nullAllowed,
}) {
  final declaredMinimum = _nonnegativeInteger(schema, 'minLength');
  final minimum = declaredMinimum ?? 0;
  final maximum = _nonnegativeInteger(schema, 'maxLength');
  if (maximum != null && maximum < minimum) {
    throw const FormatException('Conflicting fixture string lengths.');
  }
  final length = switch (boundary) {
    FixtureBoundary.minimum => declaredMinimum,
    FixtureBoundary.maximum => maximum,
    null => math.max(minimum, math.min(maximum ?? 24, 24)),
  };
  if (length == null) {
    throw const FormatException(
      'The requested string length bound is undeclared.',
    );
  }
  if (schema.containsKey('enum')) {
    final choices = _fixtureEnum<String>(schema['enum'], (value) {
      if (value is! String ||
          containsRecognizedCredential(value) ||
          secretFindings(value, 'fixture.enum').isNotEmpty) {
        return null;
      }
      final count = value.runes.length;
      return count >= minimum &&
              count <= (maximum ?? _maxTextLength) &&
              count <= _maxTextLength
          ? value
          : null;
    }, nullAllowed: nullAllowed);
    if (choices.isEmpty) return (_) => null;
    if (boundary != null) {
      final lengths = choices.map((value) => value.runes.length);
      final selected = lengths.reduce(
        boundary == FixtureBoundary.minimum ? math.min : math.max,
      );
      final endpoints = choices
          .where((value) => value.runes.length == selected)
          .toList();
      return (digest) => endpoints[_sample(digest) % endpoints.length];
    }
    return (digest) => choices[_sample(digest) % choices.length];
  }
  if (length > _maxTextLength) {
    throw const FormatException(
      'Fixture strings support up to 1024 characters.',
    );
  }
  return (digest) {
    final hex = digest.toString();
    final prefix = length > 10 ? 'synthetic_' : '';
    return '$prefix${hex * (length ~/ hex.length + 1)}'.substring(0, length);
  };
}

_FixtureRenderer _numericFixture(
  Map<String, dynamic> schema, {
  required bool integer,
  FixtureBoundary? boundary,
  required bool nullAllowed,
}) {
  final minimum = _bound(schema, 'minimum');
  final maximum = _bound(schema, 'maximum');
  final endpoint = switch (boundary) {
    FixtureBoundary.minimum => minimum,
    FixtureBoundary.maximum => maximum,
    null => null,
  };
  if (boundary != null && endpoint == null) {
    throw const FormatException('The requested numeric bound is undeclared.');
  }
  if (minimum != null && maximum != null && minimum > maximum) {
    throw const FormatException('Conflicting fixture numeric bounds.');
  }
  if (schema.containsKey('enum')) {
    final choices = _fixtureEnum<num>(schema['enum'], (value) {
      if (value is! num ||
          !value.isFinite ||
          value.abs() > _maxMagnitude ||
          (integer && value != value.truncateToDouble()) ||
          (minimum != null && value < minimum) ||
          (maximum != null && value > maximum)) {
        return null;
      }
      return integer ? value.toInt() : value;
    }, nullAllowed: nullAllowed);
    if (choices.isEmpty) return (_) => null;
    return switch (boundary) {
      FixtureBoundary.minimum => (_) => choices.reduce(math.min),
      FixtureBoundary.maximum => (_) => choices.reduce(math.max),
      null => (digest) => choices[_sample(digest) % choices.length],
    };
  }
  final lower = minimum ?? (maximum == null ? 0 : maximum - 100);
  final upper = maximum ?? (minimum == null ? 100 : minimum + 100);
  if (integer) {
    final first = lower.ceil();
    final last = upper.floor();
    if (first > last) {
      throw const FormatException('Fixture numeric bounds contain no integer.');
    }
    if (endpoint != null) {
      return (_) => boundary == FixtureBoundary.minimum ? first : last;
    }
    return (digest) => first + _sample(digest) % (last - first + 1);
  }
  if (endpoint != null) return (_) => endpoint;
  return (digest) {
    final fraction = _sample(digest) / 0xffffffff;
    return (lower + (upper - lower) * fraction).clamp(lower, upper);
  };
}

List<T> _fixtureEnum<T extends Object>(
  Object? input,
  T? Function(Object?) allowedValue, {
  required bool nullAllowed,
}) {
  if (input is! List ||
      input.isEmpty ||
      input.length > _maxEnumValues ||
      input.toSet().length != input.length) {
    throw const FormatException(
      'Fixture enums require 1 to 64 unique declared values.',
    );
  }
  final allowed = input.map(allowedValue).nonNulls.toList(growable: false);
  if (allowed.isEmpty && !nullAllowed) {
    throw const FormatException(
      'No fixture enum value satisfies the supported constraints.',
    );
  }
  return allowed;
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

Map<String, T> _generateObject<T extends Object?>(
  Map<String, _Fixture> fields,
  int seed,
  int row,
) => {
  for (final field in fields.entries)
    field.key: field.value.render(
      sha256.convert(utf8.encode(jsonEncode([seed, row, field.key]))),
    ) as T,
};

Map<String, T> _renderNestedFields<T extends Object?>(
  Map<String, _Fixture> fields,
  Digest digest,
) => {
  for (final field in fields.entries)
    field.key: field.value.render(_nestedDigest(digest, field.key)) as T,
};

List<T> _renderItems<T extends Object?>(
  _Fixture item,
  int length,
  Digest digest,
) => [
  for (var index = 0; index < length; index++)
    item.render(_nestedDigest(digest, index)) as T,
];

int _sample(Digest digest) =>
    digest.bytes.take(4).fold(0, (value, byte) => value * 256 + byte);
