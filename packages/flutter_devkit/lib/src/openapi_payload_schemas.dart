part of 'contract_catalog.dart';

const _schemaReferenceFields = {
  r'$ref',
  r'$comment',
  'description',
  'example',
  'examples',
  'title',
};

final class _SchemaShapeProjection {
  _SchemaShapeProjection(this.resolver)
    : _isOpenApi31 = (resolver.document['openapi'] as String).startsWith(
        '3.1.',
      ),
      _unsupportedDialect =
          resolver.document.containsKey('jsonSchemaDialect') &&
          !_standardDialects.contains(resolver.document['jsonSchemaDialect']);

  static const _types = {
    'array',
    'boolean',
    'integer',
    'null',
    'number',
    'object',
    'string',
  };
  static const _standardDialects = {
    'https://spec.openapis.org/oas/3.1/dialect/base',
    'https://json-schema.org/draft/2020-12/schema',
  };
  static const _maxProperties = 64;
  static const _maxDepth = 4;

  final _FragmentResolver resolver;
  final bool _isOpenApi31;
  final bool _unsupportedDialect;
  final _activeSchemas = Set<Map<String, dynamic>>.identity();
  var _remainingRoots = 1024;
  var _remainingChildren = 1024;

  Map<String, Object?>? observe(String mediaType, Map media) {
    final shape = _observeRoot(media);
    return shape == null ? null : {'media_type': mediaType, ...shape};
  }

  Map<String, Object?>? observeParameter(Map<String, dynamic> parameter) =>
      _observeRoot(
        parameter,
        parameterContent: parameter.containsKey('content'),
      );

  Map<String, Object?>? _observeRoot(
    Map owner, {
    bool parameterContent = false,
  }) {
    if (_remainingRoots <= 0) return null;
    _remainingRoots--;
    if (parameterContent) {
      return _parameterContentShape(owner);
    }
    return _ownerShape(owner);
  }

  Map<String, Object?> _parameterContentShape(Map parameter) {
    final content = parameter['content'];
    const diagnostic = 'invalid_parameter_content';
    if (parameter.containsKey('schema') ||
        content is! Map ||
        content.length != 1) {
      return _schemaShape('partial', diagnostic: diagnostic);
    }
    final entry = content.entries.single;
    final media = _parseMediaType(entry.key);
    final owner = entry.value;
    if (media == null ||
        containsRecognizedCredential(media.type) ||
        owner is! Map) {
      return _schemaShape('partial', diagnostic: diagnostic);
    }
    return {'media_type': media.type, ..._ownerShape(owner)};
  }

  Map<String, Object?> _ownerShape(Map owner) {
    return owner.containsKey('schema')
        ? _observeSchema(owner['schema'], depth: 0)
        : _schemaShape('not_declared');
  }

  Map<String, Object?> _observeSchema(Object? raw, {required int depth}) {
    if (_isOpenApi31 && _unsupportedDialect) {
      return _schemaShape('partial', diagnostic: 'unsupported_schema_dialect');
    }
    if (_isOpenApi31 && raw is bool) {
      return _schemaShape('not_declared', diagnostic: 'boolean_schema');
    }
    if (raw is! Map<String, dynamic>) {
      return _schemaShape('partial', diagnostic: 'invalid_schema');
    }
    final schema = resolver.componentValue(raw, 'schemas');
    if (schema is bool && _isOpenApi31) {
      return _schemaShape('not_declared', diagnostic: 'boolean_schema');
    }
    if (schema is! Map<String, dynamic>) {
      return _schemaShape('partial', diagnostic: 'unresolved_schema_reference');
    }
    if (schema.containsKey(r'$schema') &&
        (!_isOpenApi31 || !_standardDialects.contains(schema[r'$schema']))) {
      return _schemaShape('partial', diagnostic: 'unsupported_schema_dialect');
    }
    if (!_activeSchemas.add(schema)) {
      return _schemaShape('partial', diagnostic: 'recursive_schema_reference');
    }
    try {
      return _observeDeclarations(schema, depth);
    } finally {
      _activeSchemas.remove(schema);
    }
  }

  Map<String, Object?> _observeDeclarations(
    Map<String, dynamic> schema,
    int depth,
  ) {
    final shape = _declaredType(schema);
    final diagnostics = shape['diagnostics'] as List<String>;
    if (schema.containsKey('enum')) {
      final values = schema['enum'];
      final valid = values is List && values.isNotEmpty;
      shape['enum_value_count'] = valid ? values.length : null;
      if (!valid) diagnostics.add('invalid_enum_declaration');
    }
    if (depth == _maxDepth) {
      if (const {
        'properties',
        'required',
        'items',
        'prefixItems',
      }.any(schema.containsKey)) {
        diagnostics.add('schema_depth_limit');
      }
    } else {
      if (schema.containsKey('properties') || schema.containsKey('required')) {
        shape['object_properties'] = _objectProperties(schema, depth + 1);
      }
      if (schema.containsKey('prefixItems')) {
        shape['array_items'] = _schemaShape(
          'partial',
          diagnostic: 'unsupported_positional_items',
        );
      } else if (schema.containsKey('items')) {
        shape['array_items'] = _observeChild(schema['items'], depth + 1);
      } else if ((shape['types'] as List).contains('array')) {
        shape['array_items'] = _isOpenApi31
            ? _schemaShape('not_declared')
            : _schemaShape('partial', diagnostic: 'array_items_missing');
      }
    }
    final properties = shape['object_properties'] as Map?;
    final items = shape['array_items'] as Map?;
    if (diagnostics.contains('invalid_enum_declaration') ||
        diagnostics.contains('schema_depth_limit') ||
        properties?['status'] == 'partial' ||
        items?['status'] == 'partial') {
      shape['status'] = 'partial';
    }
    return shape;
  }

  Map<String, Object?> _observeChild(Object? raw, int depth) {
    if (_remainingChildren <= 0) {
      return _schemaShape('partial', diagnostic: 'schema_detail_limit');
    }
    _remainingChildren--;
    return _observeSchema(raw, depth: depth);
  }

  Map<String, Object?> _objectProperties(
    Map<String, dynamic> schema,
    int childDepth,
  ) {
    final rawProperties = schema.containsKey('properties')
        ? schema['properties']
        : const <String, dynamic>{};
    final requiredNames = _requiredProperties(schema);
    final diagnostics = <String>[
      if (requiredNames == null) 'invalid_required_declaration',
    ];
    final properties = <Map<String, Object?>>[];
    int? withheld;
    int? unmatched;
    if (rawProperties is! Map<String, dynamic>) {
      diagnostics.add('invalid_properties_declaration');
    } else if (rawProperties.length > _maxProperties) {
      diagnostics.add('property_observation_limit');
    } else {
      var withheldNames = 0;
      unmatched = requiredNames
          ?.where((name) => !rawProperties.containsKey(name))
          .length;
      for (final name in rawProperties.keys.toList()..sort()) {
        if (!isSafeApiPropertyName(name)) {
          withheldNames++;
          continue;
        }
        if (_remainingChildren <= 0) {
          if (!diagnostics.contains('schema_detail_limit')) {
            diagnostics.add('schema_detail_limit');
          }
          continue;
        }
        properties.add({
          'name': name,
          'declared_required': requiredNames?.contains(name),
          ..._observeChild(rawProperties[name], childDepth),
        });
      }
      withheld = withheldNames;
    }
    return {
      'status':
          diagnostics.isNotEmpty ||
              (withheld ?? 0) > 0 ||
              properties.any((property) => property['status'] == 'partial')
          ? 'partial'
          : 'observed',
      'entries': properties,
      'unlisted_required_count': unmatched,
      'withheld_property_count': withheld,
      'diagnostics': diagnostics,
    };
  }

  Set<String>? _requiredProperties(Map<String, dynamic> schema) {
    if (!schema.containsKey('required')) return const {};
    final raw = schema['required'];
    if (raw is! List || raw.length > _maxProperties) return null;
    final names = raw.whereType<String>().toSet();
    return names.length == raw.length ? names : null;
  }

  Map<String, Object?> _declaredType(Map<String, dynamic> schema) {
    final nullable = schema['nullable'];
    if (!_isOpenApi31 && schema.containsKey('nullable') && nullable is! bool) {
      return _schemaShape(
        'partial',
        diagnostic: 'invalid_nullable_declaration',
      );
    }
    if (!schema.containsKey('type')) {
      final usesComposition = const {
        'allOf',
        'anyOf',
        'oneOf',
        'not',
      }.any(schema.containsKey);
      return usesComposition
          ? _schemaShape('partial', diagnostic: 'composed_schema_type')
          : _schemaShape('not_declared', diagnostic: 'schema_type_missing');
    }
    final type = schema['type'];
    final values = _isOpenApi31 && type is List ? type : [type];
    if (values.isEmpty || values.length > _types.length) {
      return _schemaShape('partial', diagnostic: 'invalid_type_declaration');
    }
    final declared = <String>{};
    for (final value in values) {
      if (value is! String ||
          !_types.contains(value) ||
          (!_isOpenApi31 && value == 'null') ||
          !declared.add(value)) {
        return _schemaShape('partial', diagnostic: 'invalid_type_declaration');
      }
    }
    return _schemaShape(
      'observed',
      types: declared.toList()..sort(),
      nullableByType: _isOpenApi31
          ? declared.contains('null')
          : nullable == true,
    );
  }
}

Map<String, Object?> _schemaShape(
  String status, {
  List<String> types = const [],
  bool? nullableByType,
  String? diagnostic,
}) => {
  'status': status,
  'types': types,
  'nullable_by_type': nullableByType,
  'diagnostics': [if (diagnostic != null) diagnostic],
};

Map<String, Object?> _schemaSummary(
  String status, {
  List<Map<String, Object?>> entries = const [],
  List<String> diagnostics = const [],
}) => {'status': status, 'entries': entries, 'diagnostics': diagnostics};
