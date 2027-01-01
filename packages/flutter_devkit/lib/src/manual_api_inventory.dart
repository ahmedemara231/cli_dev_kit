part of 'contract_catalog.dart';

/// Reads the explicit declarations in a versioned manual API document.
abstract final class ManualApiInventory {
  static const storageKind = 'manual_api_inventory';
  static const _kind = 'manual_api_contract';
  static final _identifier = RegExp(
    r'^[A-Za-z][A-Za-z0-9_.-]{0,127}(?![\s\S])',
  );
  static final _template = RegExp(r'\{([A-Za-z][A-Za-z0-9_.-]{0,127})\}');
  static final _control = RegExp(
    r'[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]',
  );
  static final _status = RegExp(r'^(?:[1-5][0-9]{2}|default)$');
  static final _sha256 = RegExp(r'^[0-9a-f]{64}(?![\s\S])');
  static const _fields = {
    'id',
    'method',
    'path',
    'parameters',
    'request_media_types',
    'responses',
  };
  static const _invalid = FormatException('Invalid manual API declaration.');

  static bool recognizes(Object? input) =>
      input is Map && input['kind'] == _kind;

  static Map<String, Object?> inspect(
    Object? input,
    String path,
    String digest,
  ) => _report(input, _source(path, digest), stored: false);

  static ({Map<String, Object?> report, Map<String, Object?> record}) capture(
    Object? input,
    String path,
    String digest,
  ) {
    final report = inspect(input, path, digest);
    final operations = report['operations'] as List<Map<String, Object?>>;
    return (
      report: report,
      record: {
        'devkit_kind': storageKind,
        'schema_version': 1,
        'source': report['source'],
        'document': {
          'kind': _kind,
          'schema_version': 1,
          'operations': [
            for (final operation in operations)
              {for (final field in _fields) field: operation[field]},
          ],
        },
      },
    );
  }

  static Map<String, Object?> replay(Map<String, dynamic> record) {
    final source = record['source'];
    if (record.length != 4 ||
        record['devkit_kind'] != storageKind ||
        record['schema_version'] is! int ||
        record['schema_version'] != 1 ||
        source is! Map ||
        source.length != 4 ||
        source['format'] != 'manual_api' ||
        source['schema_version'] is! int ||
        source['schema_version'] != 1) {
      throw _invalid;
    }
    return _report(
      record['document'],
      _source(source['path'], source['sha256']),
      stored: true,
    );
  }

  static Map<String, Object?> compare(
    String before,
    String after,
    Map<String, dynamic> beforeRecord,
    Map<String, dynamic> afterRecord,
  ) {
    final previous = replay(beforeRecord);
    final current = replay(afterRecord);
    final oldOperations = _operationsById(previous);
    final newOperations = _operationsById(current);
    final ids = {...oldOperations.keys, ...newOperations.keys}.toList()..sort();
    final added = <Map<String, Object?>>[];
    final removed = <Map<String, Object?>>[];
    final changed = <Map<String, Object?>>[];
    final unresolved = <Map<String, Object?>>[];
    var unchanged = 0;
    for (final id in ids) {
      final old = oldOperations[id];
      final next = newOperations[id];
      final beforeGaps = old?['diagnostics'] as List? ?? const [];
      final afterGaps = next?['diagnostics'] as List? ?? const [];
      if (beforeGaps.isNotEmpty || afterGaps.isNotEmpty) {
        unresolved.add({'id': id, 'before': beforeGaps, 'after': afterGaps});
      }
      if (old == null) {
        added.add(next!);
      } else if (next == null) {
        removed.add(old);
      } else {
        final fields = [
          for (final field in _fields)
            if (field != 'id' &&
                !sameProjectValue(
                  _comparableField(old, field),
                  _comparableField(next, field),
                ))
              field,
        ];
        if (fields.isEmpty) {
          unchanged++;
        } else {
          changed.add({
            'id': id,
            'before': old,
            'after': next,
            'changed_fields': fields,
          });
        }
      }
    }
    return {
      'before': before,
      'after': after,
      'before_source': previous['source'],
      'after_source': current['source'],
      'comparison_scope': 'manual_operation_declarations',
      'comparison_key': ['id'],
      'schema_compatibility': 'unverified',
      'added': added,
      'removed': removed,
      'changed': changed,
      'unchanged': unchanged,
      'unresolved_operations': unresolved,
      'review_required':
          removed.isNotEmpty || changed.isNotEmpty || unresolved.isNotEmpty,
    };
  }

  static Map<String, Map<String, Object?>> _operationsById(
    Map<String, Object?> report,
  ) => {
    for (final operation in report['operations'] as List<Map<String, Object?>>)
      operation['id'] as String: operation,
  };

  static Object? _comparableField(
    Map<String, Object?> operation,
    String field,
  ) {
    final value = operation[field];
    if (field != 'parameters' || value == null) return value;
    return {
      for (final parameter in value as List<Map<String, Object?>>)
        _parameterIdentity(
          parameter['name'] as String,
          parameter['in'] as String,
        ): parameter['required'],
    };
  }

  static Map<String, Object?> _source(Object? path, Object? digest) {
    if (path is! String ||
        !_safeText(path, 2048) ||
        digest is! String ||
        !_sha256.hasMatch(digest)) {
      throw _invalid;
    }
    validateRelativePath(path);
    return {
      'format': 'manual_api',
      'schema_version': 1,
      'path': path,
      'sha256': digest,
    };
  }

  static Map<String, Object?> _report(
    Object? input,
    Map<String, Object?> source, {
    required bool stored,
  }) {
    if (input is! Map ||
        !recognizes(input) ||
        input['schema_version'] is! int ||
        input['schema_version'] != 1 ||
        input.keys.any(
          (key) =>
              !const {'kind', 'schema_version', 'operations'}.contains(key),
        )) {
      throw _invalid;
    }
    final observed = input['operations'];
    if (observed is! List || observed.isEmpty || observed.length > 256) {
      throw const FormatException(
        'Manual API documents require 1 to 256 operations.',
      );
    }
    final ids = <String>{};
    final keys = <_OperationKey>{};
    final operations = [
      for (final operation in observed)
        _operation(operation, ids, keys, stored: stored),
    ];
    final partial = operations.any(
      (operation) => (operation['diagnostics'] as List).isNotEmpty,
    );
    return {
      'authority': 'manual_declaration',
      'schema_validation': 'unverified',
      'status': partial ? 'partial' : 'observed',
      'source': source,
      'operations': operations,
    };
  }

  static Map<String, Object?> _operation(
    Object? raw,
    Set<String> ids,
    Set<_OperationKey> keys, {
    required bool stored,
  }) {
    if (raw is! Map ||
        raw.length != _fields.length ||
        !_fields.every(raw.containsKey)) {
      throw const FormatException(
        'Manual operations require id, method, path, parameters, request_media_types and responses. Use null for unknown declarations.',
      );
    }
    final id = raw['id'];
    final method = raw['method'];
    final route = raw['path'];
    if (id is! String ||
        !_identifier.hasMatch(id) ||
        containsRecognizedCredential(id) ||
        method is! String ||
        !_methods.contains(method.toLowerCase()) ||
        method != method.toUpperCase() ||
        route is! String ||
        !_safeText(route, 2048) ||
        !route.startsWith('/') ||
        route.startsWith('//') ||
        route.contains(RegExp(r'[\s?#\\]'))) {
      throw _invalid;
    }
    if (!ids.add(id) || !keys.add((method: method, path: route))) {
      throw const FormatException(
        'Manual operation identities must be distinct.',
      );
    }
    final remainder = route.replaceAll(_template, '');
    if (remainder.contains('{') || remainder.contains('}')) throw _invalid;
    final templates = {
      for (final match in _template.allMatches(route)) match[1]!,
    };
    final parameters = _parameters(raw['parameters']);
    final media = raw['request_media_types'];
    final mediaTypes = stored ? _storedMedia(media) : _media(media);
    final responses = _responses(raw['responses']);
    final pathParameters = {
      for (final parameter in parameters ?? const [])
        if (parameter['in'] == 'path') parameter['name'] as String,
    };
    return {
      'id': id,
      'method': method,
      'path': route,
      'parameters': parameters,
      'request_media_types': mediaTypes,
      'responses': responses,
      'diagnostics': [
        if (parameters == null) {'code': 'parameters_unknown'},
        if (mediaTypes == null) {'code': 'request_media_types_unknown'},
        if (responses == null) {'code': 'responses_unknown'},
        if (parameters != null) ...[
          for (final name
              in templates.difference(pathParameters).toList()..sort())
            {'code': 'missing_path_parameter', 'name': name},
          for (final name
              in pathParameters.difference(templates).toList()..sort())
            {'code': 'unused_path_parameter', 'name': name},
          for (final parameter in parameters)
            if (parameter['required'] == null)
              {
                'code': 'parameter_requiredness_unknown',
                'name': parameter['name'],
              },
          for (final parameter in parameters)
            if (parameter['in'] == 'path' && parameter['required'] == false)
              {
                'code': 'path_parameter_requires_review',
                'name': parameter['name'],
              },
        ],
      ],
    };
  }

  static List<Map<String, Object?>>? _parameters(Object? input) {
    if (input == null) return null;
    if (input is! List || input.length > 64) throw _invalid;
    final keys = <_ParameterKey>{};
    final parameters = <Map<String, Object?>>[];
    for (final item in input) {
      if (item is! Map ||
          item.length != 3 ||
          !const {'name', 'in', 'required'}.every(item.containsKey)) {
        throw _invalid;
      }
      final name = item['name'];
      final location = item['in'];
      final required = item['required'];
      if (name is! String ||
          !_safeText(name, 128) ||
          _unsafeParameterName.hasMatch(name) ||
          location is! String ||
          !const {'path', 'query', 'header', 'cookie'}.contains(location) ||
          (required != null && required is! bool) ||
          !keys.add(_parameterIdentity(name, location))) {
        throw _invalid;
      }
      parameters.add({'name': name, 'in': location, 'required': required});
    }
    return parameters;
  }

  static _ParameterKey _parameterIdentity(String name, String location) => (
    name: location == 'header' ? name.toLowerCase() : name,
    location: location,
  );

  static Map<String, Object?>? _media(Object? input) {
    if (input == null) return null;
    if (input is! List || input.length > 64) throw _invalid;
    final types = <String>{};
    var parameterized = 0;
    for (final entry in input) {
      final media = _parseMediaType(entry);
      if (media == null || !_safeText(media.type, 512)) throw _invalid;
      types.add(media.type);
      if (media.parameterized) parameterized++;
    }
    return {
      'types': types.toList()..sort(),
      'parameterized_entries': parameterized,
    };
  }

  static Map<String, Object?>? _storedMedia(Object? input) {
    if (input == null) return null;
    if (input is! Map || input.length != 2) throw _invalid;
    final types = input['types'];
    final parameterized = input['parameterized_entries'];
    if (types is! List ||
        types.length > 64 ||
        parameterized is! int ||
        parameterized < 0 ||
        parameterized > 64 ||
        (types.isEmpty && parameterized != 0)) {
      throw _invalid;
    }
    final validated = <String>[];
    for (final type in types) {
      if (type is! String ||
          !_safeText(type, 512) ||
          !_mediaType.hasMatch(type) ||
          (validated.isNotEmpty && validated.last.compareTo(type) >= 0)) {
        throw _invalid;
      }
      validated.add(type);
    }
    return {'types': validated, 'parameterized_entries': parameterized};
  }

  static List<String>? _responses(Object? input) {
    if (input == null) return null;
    if (input is! List || input.length > 128) throw _invalid;
    final statuses = <String>{};
    for (final entry in input) {
      final value = switch (entry) {
        String() => entry,
        int() => '$entry',
        _ => throw _invalid,
      };
      if (!_status.hasMatch(value) || !statuses.add(value)) throw _invalid;
    }
    return statuses.toList()..sort();
  }

  static bool _safeText(String value, int limit) =>
      value.length <= limit &&
      value.trim().isNotEmpty &&
      !_control.hasMatch(value) &&
      !containsRecognizedCredential(value);
}
