import 'dart:convert';

import 'package:analyzer/dart/ast/token.dart';

/// Renders typed, dependency-free DTOs for selected flat OpenAPI schemas.
final class ApiModelService {
  ApiModelService(this._document) : _isOpenApi31 = _openApi31(_document);

  final Map<String, dynamic> _document;
  final bool _isOpenApi31;

  static final _componentName = RegExp(r'^[A-Za-z0-9._-]+$');
  static final _modelName = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');
  static final _printableAscii = RegExp(r'^[\x20-\x7e]+$');
  static final _memberWords = RegExp(r'[A-Za-z0-9]+');
  static final _startsWithLetter = RegExp(r'^[A-Za-z]');
  static const _reservedClasses = {
    'Map',
    'Object',
    'String',
    'FormatException',
  };
  static const _reservedMembers = {
    'fromJson',
    'toJson',
    'hashCode',
    'runtimeType',
    'toString',
    'noSuchMethod',
    'int',
    'num',
    'bool',
  };
  static const _scalarTypes = {
    'string': 'String',
    'integer': 'int',
    'number': 'num',
    'boolean': 'bool',
  };
  static const _annotations = {
    'title',
    'description',
    'deprecated',
    'example',
    'examples',
    r'$comment',
  };

  Map<String, String> render(String schemaName, String name) {
    if (!_componentName.hasMatch(schemaName)) {
      throw const FormatException('Expected an OpenAPI schema component name.');
    }
    if (!_modelName.hasMatch(name)) {
      throw const FormatException(
        'Expected a lowercase snake_case model name.',
      );
    }
    final className = name.split('_').map(_capitalize).join();
    if (_reservedClasses.contains(className)) {
      throw const FormatException(
        'Choose a model name that does not shadow a Dart core type.',
      );
    }
    final components = _object(_document['components'], 'components');
    final schemas = _object(components['schemas'], 'components.schemas');
    if (!schemas.containsKey(schemaName)) {
      throw FormatException('Unknown schema component: $schemaName.');
    }
    final schema = _object(schemas[schemaName], 'schema component $schemaName');
    _checkKeywords(schema, 'schema $schemaName', {
      ..._annotations,
      'type',
      'properties',
      'required',
      'additionalProperties',
    });
    if (schema['type'] != 'object') {
      throw const FormatException(
        'Model generation requires an object component schema.',
      );
    }
    final additional = schema['additionalProperties'];
    if (schema.containsKey('additionalProperties') && additional is! bool) {
      throw const FormatException(
        'A schema for additionalProperties requires a custom model.',
      );
    }
    final properties = _object(schema['properties'], 'schema properties');
    if (properties.isEmpty) {
      throw const FormatException(
        'Model generation requires at least one declared property.',
      );
    }
    final required = _required(schema, properties);

    final members = <_Member>[];
    final occupied = <String>{};
    for (final entry in properties.entries) {
      final member = _member(
        entry.key,
        entry.value,
        isRequired: required.contains(entry.key),
      );
      if (!occupied.add(member.name)) {
        throw FormatException(
          'Schema properties collide on Dart member ${member.name}.',
        );
      }
      members.add(member);
    }
    return {
      'lib/devkit_generated/${name}_model.dart': _modelSource(
        className,
        members,
        closed: additional == false,
      ),
    };
  }

  _Member _member(String key, Object? input, {required bool isRequired}) {
    final context = 'property ${jsonEncode(key)}';
    final schema = _object(input, context);
    if (_isOpenApi31 && schema.containsKey('nullable')) {
      throw FormatException(
        'Use a type union with null for OpenAPI 3.1 $context.',
      );
    }
    _checkKeywords(schema, context, {
      ..._annotations,
      'type',
      if (!_isOpenApi31) 'nullable',
    });

    final nullable = schema['nullable'];
    if (!_isOpenApi31 && schema.containsKey('nullable') && nullable is! bool) {
      throw FormatException(
        'Expected a boolean nullable annotation on $context.',
      );
    }
    var jsonType = schema['type'];
    var allowsNull = nullable == true;
    if (_isOpenApi31 && jsonType is List) {
      if (jsonType.length != 2 ||
          jsonType.where((type) => type == 'null').length != 1) {
        throw FormatException(
          'Only one scalar type plus null is supported on $context.',
        );
      }
      jsonType = jsonType.firstWhere((type) => type != 'null');
      allowsNull = true;
    }
    final dartType = _scalarTypes[jsonType];
    if (dartType == null) {
      throw FormatException(
        'Expected a string, integer, number, or boolean on $context.',
      );
    }
    final words = _memberWords
        .allMatches(key)
        .map((match) => match[0]!)
        .toList();
    if (!_printableAscii.hasMatch(key) ||
        words.isEmpty ||
        !_startsWithLetter.hasMatch(words.first)) {
      throw FormatException('Cannot map $context to a Dart member name.');
    }
    final memberName =
        _lowercaseInitial(words.first) + words.skip(1).map(_capitalize).join();
    if ((Keyword.keywords[memberName]?.isReservedWord ?? false) ||
        _reservedMembers.contains(memberName)) {
      throw FormatException('$context maps to a reserved Dart member.');
    }
    return _Member(key, memberName, dartType, isRequired, allowsNull);
  }
}

bool _openApi31(Map<String, dynamic> document) {
  final version = document['openapi'];
  if (version is! String || !RegExp(r'^3\.[01]\.[0-9]+$').hasMatch(version)) {
    throw const FormatException('Expected an OpenAPI 3.0 or 3.1 document.');
  }
  return version.startsWith('3.1.');
}

String _capitalize(String word) => word[0].toUpperCase() + word.substring(1);

String _lowercaseInitial(String word) => word == word.toUpperCase()
    ? word.toLowerCase()
    : word[0].toLowerCase() + word.substring(1);

Map<String, dynamic> _object(Object? value, String context) {
  if (value is! Map || value.keys.any((key) => key is! String)) {
    throw FormatException('Expected an object for $context.');
  }
  return value.cast<String, dynamic>();
}

void _checkKeywords(
  Map<String, dynamic> schema,
  String context,
  Set<String> allowed,
) {
  for (final key in schema.keys) {
    if (!allowed.contains(key) && !key.startsWith('x-')) {
      throw FormatException(
        'Unsupported schema keyword ${jsonEncode(key)} in $context.',
      );
    }
  }
}

Set<String> _required(
  Map<String, dynamic> schema,
  Map<String, dynamic> properties,
) {
  if (!schema.containsKey('required')) return {};
  final values = schema['required'];
  if (values is! List ||
      values.any((key) => key is! String || !properties.containsKey(key)) ||
      values.toSet().length != values.length) {
    throw const FormatException(
      'Required fields must name distinct declared properties.',
    );
  }
  return values.cast<String>().toSet();
}

String _dartString(String value) => jsonEncode(value).replaceAll(r'$', r'\$');

final class _Member {
  const _Member(
    this.key,
    this.name,
    this.dartType,
    this.required,
    this.nullable,
  );

  final String key;
  final String name;
  final String dartType;
  final bool required;
  final bool nullable;

  bool get wrapped => !required && nullable;
  String get literal => _dartString(key);
  String get schemaType => nullable ? '$dartType?' : dartType;

  String fieldType(String wrapper) {
    if (wrapped) return '$wrapper<$schemaType>';
    return !required || nullable ? '$dartType?' : dartType;
  }

  String parameter(String wrapper) {
    if (required) return 'required this.$name';
    if (wrapped) return 'this.$name = const $wrapper<$schemaType>.absent()';
    return 'this.$name';
  }

  String decode(String wrapper) {
    final decoded = '_readField<$schemaType>(json, $literal)';
    if (required) return decoded;
    final present = wrapped
        ? '$wrapper<$schemaType>.present($decoded)'
        : decoded;
    final absent = wrapped ? 'const $wrapper<$schemaType>.absent()' : 'null';
    return 'json.containsKey($literal) ? $present : $absent';
  }

  String encode() {
    final field = name == 'json' ? 'this.json' : name;
    final value = wrapped ? '$field.value' : field;
    final serialized = dartType == 'num'
        ? '_finiteNumber($value, $literal)'
        : value;
    final assignment = 'json[$literal] = $serialized;';
    if (required) return assignment;
    final present = wrapped ? '$field.isPresent' : '$field != null';
    return 'if ($present) {\n      $assignment\n    }';
  }
}

String _modelSource(
  String name,
  List<_Member> members, {
  required bool closed,
}) {
  final wrapper = '${name}Optional';
  final source = StringBuffer();
  if (members.any((member) => member.wrapped)) {
    source.writeln('''
/// A JSON field that may be absent or present with a nullable value.
final class $wrapper<T> {
  const $wrapper.absent() : isPresent = false, value = null;
  const $wrapper.present(T value) : isPresent = true, value = value;

  final bool isPresent;
  final T? value;
}
''');
  }
  final unknownFieldCheck = closed
      ? '''
    const keys = {${members.map((member) => member.literal).join(', ')}};
    if (json.keys.any((key) => !keys.contains(key))) {
      throw const FormatException('Unexpected JSON property.');
    }
'''
      : '';
  final additionalDoc = closed
      ? ''
      : '\n  /// Additional properties are ignored.';
  source.writeln('''
/// A typed projection of the declared OpenAPI properties.
final class $name {
  const $name({
    ${members.map((member) => member.parameter(wrapper)).join(',\n    ')},
  });

  /// Decodes JSON scalar values for the declared fields.$additionalDoc
  factory $name.fromJson(Map<String, Object?> json) {
$unknownFieldCheck    return $name(
      ${members.map((member) => '${member.name}: ${member.decode(wrapper)}').join(',\n      ')},
    );
  }

  ${members.map((member) => 'final ${member.fieldType(wrapper)} ${member.name};').join('\n  ')}

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    ${members.map((member) => member.encode()).join('\n    ')}
    return json;
  }
}

T _readField<T>(Map<String, Object?> json, String key) {
  if (!json.containsKey(key)) {
    throw FormatException('Missing required JSON property: \$key.');
  }
  final value = json[key];
  if (value is! T || value is num && !value.isFinite) {
    throw FormatException('Invalid JSON value for property: \$key.');
  }
  return value;
}''');
  if (members.any((member) => member.dartType == 'num')) {
    source.writeln('''

num? _finiteNumber(num? value, String key) {
  if (value != null && !value.isFinite) {
    throw FormatException('Invalid non-finite JSON number for property: \$key.');
  }
  return value;
}''');
  }
  return source.toString();
}
