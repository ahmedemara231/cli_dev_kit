import 'dart:convert';

import 'package:analyzer/dart/ast/token.dart';

import 'json_pointer.dart';

/// Renders typed, dependency-free DTOs for selected OpenAPI object schemas.
final class ApiModelService {
  ApiModelService(this._document) : _isOpenApi31 = _openApi31(_document);

  final Map<String, dynamic> _document;
  final bool _isOpenApi31;

  static final _componentName = RegExp(r'^[A-Za-z0-9._-]+$');
  static final _modelName = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');
  static const _reservedClasses = {
    'Map',
    'Object',
    'String',
    'FormatException',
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
    final compiler = _ModelCompiler(
      schemas,
      className,
      isOpenApi31: _isOpenApi31,
      dialect: _document['jsonSchemaDialect'],
    );
    compiler.compile(schemaName);
    return {'lib/devkit_generated/${name}_model.dart': compiler.source()};
  }
}

final class _ModelCompiler {
  _ModelCompiler(
    this.schemas,
    this.rootName, {
    required this.isOpenApi31,
    required this.dialect,
  }) : occupiedNames = {
         ...ApiModelService._reservedClasses,
         'List',
         rootName,
         '${rootName}Optional',
       };

  final Map<String, dynamic> schemas;
  final String rootName;
  final bool isOpenApi31;
  final Object? dialect;
  final Set<String> occupiedNames;
  final models = <_Model>[];
  final activeReferences = <String>{};
  var remainingSchemas = 4096;
  var usesNumbers = false;
  var usesNullableCollections = false;

  static final _printableAscii = RegExp(r'^[\x20-\x7e]+$');
  static final _memberWords = RegExp(r'[A-Za-z0-9]+');
  static final _startsWithLetter = RegExp(r'^[A-Za-z]');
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

  void compile(String schemaName) {
    activeReferences.add(schemaName);
    final type = _type(
      schemas[schemaName],
      'schema $schemaName',
      rootName,
      0,
      root: true,
    );
    if (type.objectName == null) {
      throw const FormatException(
        'Model generation requires an object component schema.',
      );
    }
  }

  _FieldType _type(
    Object? input,
    String context,
    String name,
    int depth, {
    bool root = false,
  }) {
    if (depth > 48 || remainingSchemas-- <= 0) {
      throw const FormatException('Model schema exceeds generation limits.');
    }
    final schema = _object(input, context);
    if (schema.containsKey(r'$ref')) {
      if (schema.length != 1) {
        throw FormatException(
          'Reference siblings are unsupported in $context.',
        );
      }
      if (isOpenApi31 &&
          dialect != null &&
          dialect != 'https://spec.openapis.org/oas/3.1/dialect/base') {
        throw const FormatException(
          'Schema references require the standard OpenAPI dialect.',
        );
      }
      final reference = schema[r'$ref'];
      final tokens = reference is String
          ? localJsonPointerTokens(reference)
          : null;
      if (tokens == null ||
          tokens.length != 3 ||
          tokens[0] != 'components' ||
          tokens[1] != 'schemas' ||
          !ApiModelService._componentName.hasMatch(tokens[2])) {
        throw FormatException(
          'Expected a local schema component reference in $context.',
        );
      }
      final target = tokens[2];
      if (!schemas.containsKey(target)) {
        throw FormatException('Missing schema reference target in $context.');
      }
      if (!activeReferences.add(target)) {
        throw FormatException('Cyclic schema reference in $context.');
      }
      try {
        return _type(schemas[target], context, name, depth + 1, root: root);
      } finally {
        activeReferences.remove(target);
      }
    }

    final nullable = schema['nullable'];
    if (schema.containsKey('nullable') &&
        (isOpenApi31 || root || nullable is! bool)) {
      throw FormatException('Unsupported nullable annotation on $context.');
    }
    var jsonType = schema['type'];
    var allowsNull = nullable == true;
    if (isOpenApi31 && !root && jsonType is List) {
      if (jsonType.length != 2 ||
          jsonType.where((type) => type == 'null').length != 1) {
        throw FormatException(
          'Only one supported type plus null is allowed on $context.',
        );
      }
      jsonType = jsonType.firstWhere((type) => type != 'null');
      allowsNull = true;
    }

    _checkKeywords(schema, context, {
      ..._annotations,
      'type',
      if (!isOpenApi31 && !root) 'nullable',
      if (jsonType == 'object') ...{
        'properties',
        'required',
        'additionalProperties',
      },
      if (jsonType == 'array' && !root) 'items',
    });
    if (jsonType == 'object') {
      final objectName = root ? name : _uniqueName(name);
      usesNullableCollections |= allowsNull;
      _compileObject(schema, context, objectName, depth);
      return _FieldType(objectName, allowsNull, objectName: objectName);
    }
    if (jsonType == 'array' && !root) {
      if (rootName == 'List') {
        throw const FormatException(
          'Choose a model name that does not shadow Dart List.',
        );
      }
      usesNullableCollections |= allowsNull;
      final item = _type(
        schema['items'],
        '$context items',
        '${name}Item',
        depth + 1,
      );
      return _FieldType('List<${item.dartType}>', allowsNull, item: item);
    }
    final scalar = _scalarTypes[jsonType];
    if (scalar == null) {
      throw FormatException('Unsupported schema type in $context.');
    }
    usesNumbers |= scalar == 'num';
    return _FieldType(scalar, allowsNull);
  }

  void _compileObject(
    Map<String, dynamic> schema,
    String context,
    String className,
    int depth,
  ) {
    final additional = schema['additionalProperties'];
    if (schema.containsKey('additionalProperties') && additional is! bool) {
      throw FormatException(
        'A schema for additionalProperties requires a custom model in $context.',
      );
    }
    final properties = _object(schema['properties'], '$context properties');
    if (properties.isEmpty) {
      throw FormatException(
        'Model generation requires at least one declared property in $context.',
      );
    }
    final required = _required(schema, properties);
    final members = <_Member>[];
    final occupied = <String>{};
    for (final entry in properties.entries) {
      final key = entry.key;
      final context = 'property ${jsonEncode(key)}';
      final name = _memberName(key, context);
      if (!occupied.add(name)) {
        throw FormatException(
          'Schema properties collide on Dart member $name.',
        );
      }
      final type = _type(
        entry.value,
        context,
        className + _capitalize(name),
        depth + 1,
      );
      members.add(_Member(key, name, type, required.contains(key)));
    }
    models.add(_Model(className, members, closed: additional == false));
  }

  String _uniqueName(String proposed) {
    var name = proposed;
    for (var suffix = 2; !occupiedNames.add(name); suffix++) {
      name = '$proposed$suffix';
    }
    return name;
  }

  String _memberName(String key, String context) {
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
    return memberName;
  }

  String source() {
    final wrapper = '${rootName}Optional';
    final source = StringBuffer();
    if (models.any((model) => model.members.any((member) => member.wrapped))) {
      source.writeln(_wrapperSource(wrapper));
    }
    for (final model in models.reversed) {
      source.writeln(model.source(wrapper));
    }
    source.write(_decodeHelpers);
    if (usesNullableCollections) source.write(_nullableHelper);
    if (usesNumbers) source.write(_numberHelper);
    return source.toString();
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

final class _FieldType {
  const _FieldType(this.name, this.nullable, {this.objectName, this.item});

  final String name;
  final bool nullable;
  final String? objectName;
  final _FieldType? item;

  String get dartType => nullable ? '$name?' : name;

  String decode(String value, String key, [int depth = 0]) {
    if (nullable && (item != null || objectName != null)) {
      final variable = 'value$depth';
      return '_decodeNullable($value, ($variable) => '
          '${_decodeNonNull(variable, key, depth)})';
    }
    return _decodeNonNull(value, key, depth);
  }

  String _decodeNonNull(String value, String key, int depth) {
    final item = this.item;
    if (item != null) {
      final variable = 'item$depth';
      final decoded = item.decode(variable, key, depth + 1);
      return '_readValue<List<Object?>>($value, $key)'
          '.map<${item.dartType}>(($variable) => $decoded).toList()';
    }
    if (objectName != null) {
      return '$name.fromJson(_readValue<Map<String, Object?>>($value, $key))';
    }
    return '_readValue<$dartType>($value, $key)';
  }

  String encode(
    String value,
    String key, {
    required bool mayBeAbsent,
    int depth = 0,
  }) {
    final nullAware = nullable || mayBeAbsent ? '?' : '';
    final item = this.item;
    if (item != null) {
      final variable = 'item$depth';
      final encoded = item.encode(
        variable,
        key,
        mayBeAbsent: false,
        depth: depth + 1,
      );
      return '$value$nullAware.map(($variable) => $encoded).toList()';
    }
    if (objectName != null) return '$value$nullAware.toJson()';
    return name == 'num' ? '_finiteNumber($value, $key)' : value;
  }
}

final class _Member {
  const _Member(this.key, this.name, this.type, this.required);

  final String key;
  final String name;
  final _FieldType type;
  final bool required;

  bool get wrapped => !required && type.nullable;
  String get literal => _dartString(key);

  String fieldType(String wrapper) {
    if (wrapped) return '$wrapper<${type.dartType}>';
    return !required ? '${type.name}?' : type.dartType;
  }

  String parameter(String wrapper) {
    if (required) return 'required this.$name';
    if (wrapped) {
      return 'this.$name = const $wrapper<${type.dartType}>.absent()';
    }
    return 'this.$name';
  }

  String decode(String wrapper) {
    final decoded = type.decode('_readField(json, $literal)', literal);
    if (required) return decoded;
    final present = wrapped
        ? '$wrapper<${type.dartType}>.present($decoded)'
        : decoded;
    final absent = wrapped
        ? 'const $wrapper<${type.dartType}>.absent()'
        : 'null';
    return 'json.containsKey($literal) ? $present : $absent';
  }

  String encode() {
    final field = name == 'json' ? 'this.json' : name;
    final value = wrapped ? '$field.value' : field;
    final serialized = type.encode(value, literal, mayBeAbsent: !required);
    final assignment = 'json[$literal] = $serialized;';
    if (required) return assignment;
    final present = wrapped ? '$field.isPresent' : '$field != null';
    return 'if ($present) {\n      $assignment\n    }';
  }
}

String _wrapperSource(String name) =>
    '''
/// A JSON field that may be absent or present with a nullable value.
final class $name<T> {
  const $name.absent() : isPresent = false, value = null;
  const $name.present(T value) : isPresent = true, value = value;

  final bool isPresent;
  final T? value;
}
''';

final class _Model {
  const _Model(this.name, this.members, {required this.closed});

  final String name;
  final List<_Member> members;
  final bool closed;

  String source(String wrapper) {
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
    return '''
/// A typed projection of the declared OpenAPI properties.
final class $name {
  const $name({
    ${members.map((member) => member.parameter(wrapper)).join(',\n    ')},
  });

  /// Decodes JSON values for the declared fields.$additionalDoc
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
''';
  }
}

const _decodeHelpers = r'''
Object? _readField(Map<String, Object?> json, String key) {
  if (!json.containsKey(key)) {
    throw FormatException('Missing required JSON property: $key.');
  }
  return json[key];
}

T _readValue<T>(Object? value, String key) {
  if (value is! T || value is num && !value.isFinite) {
    throw FormatException('Invalid JSON value for property: $key.');
  }
  return value;
}
''';

const _nullableHelper = '''
T? _decodeNullable<T>(Object? value, T Function(Object) decode) {
  return value == null ? null : decode(value);
}
''';

const _numberHelper = r'''
num? _finiteNumber(num? value, String key) {
  if (value != null && !value.isFinite) {
    throw FormatException('Invalid non-finite JSON number for property: $key.');
  }
  return value;
}
''';
