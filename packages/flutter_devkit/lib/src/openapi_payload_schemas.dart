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

  final _FragmentResolver resolver;
  final bool _isOpenApi31;
  final bool _unsupportedDialect;
  var _remaining = 1024;

  Map<String, Object?>? observe(String mediaType, Map media) {
    if (_remaining <= 0) return null;
    _remaining--;
    return {'media_type': mediaType, ..._shape(media)};
  }

  Map<String, Object?> _shape(Map media) {
    if (!media.containsKey('schema')) return _schemaShape('not_declared');
    final raw = media['schema'];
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
