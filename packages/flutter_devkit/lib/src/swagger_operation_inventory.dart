part of 'contract_catalog.dart';

enum _SwaggerMediaSource { legacy, draft, stored }

/// Inspects a selected local Swagger 2 document without following external refs.
abstract final class SwaggerOperationInventory {
  static const storageKind = 'swagger_operation_inventory';
  static const _methods = [
    'get',
    'put',
    'post',
    'delete',
    'options',
    'head',
    'patch',
  ];
  static final _unsafeText = RegExp(
    r'[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]',
  );
  static final _status = RegExp(r'^(?:[1-5][0-9]{2}|default)$');

  static ({Map<String, Object?> report, Map<String, Object?> record}) capture(
    Object? input,
    String path,
    String digest,
  ) {
    final source = _source(path, digest);
    final document = _normalize(
      input,
      _SwaggerMediaSource.draft,
      includeSecurity: true,
    );
    final apiVersion = describeDeclaredApiVersion(input as Map);
    return (
      report: {
        ..._report(document, source, includeMedia: true, includeSecurity: true),
        'api_version': apiVersion,
      },
      record: {
        'devkit_kind': storageKind,
        'schema_version': 4,
        'api_version': apiVersion,
        'source': source,
        'document': document,
      },
    );
  }

  static Map<String, Object?> replay(Map<String, dynamic> record) {
    final version = record['schema_version'];
    final source = record['source'];
    if (version is! int ||
        version < 1 ||
        version > 4 ||
        source is! Map ||
        source['format'] != 'swagger' ||
        source['version'] != '2.0') {
      throw const FormatException(
        'Invalid stored Swagger inventory provenance.',
      );
    }
    final provenance = _source(source['path'], source['sha256']);
    final report = _report(
      _normalize(
        record['document'],
        version == 1 ? _SwaggerMediaSource.legacy : _SwaggerMediaSource.stored,
        includeSecurity: version >= 3,
      ),
      provenance,
      includeMedia: version >= 2,
      includeSecurity: version >= 3,
    );
    if (version >= 4) {
      final evidence = record['api_version'];
      final expected = switch (evidence) {
        {'status': 'declared', 'value': final value} => _apiVersionLabel(value),
        {'status': 'not_declared'} => const {'status': 'not_declared'},
        {'status': 'partial'} => _apiVersionLabel(null),
        _ => null,
      };
      if (expected == null || !sameProjectValue(expected, evidence)) {
        throw const FormatException(
          'Invalid stored Swagger API version evidence.',
        );
      }
      report['api_version'] = expected;
    }
    return report;
  }

  static Map<String, Object?> _source(Object? path, Object? digest) {
    if (path is! String ||
        !_safeText(path, 2048) ||
        digest is! String ||
        !RegExp(r'^[0-9a-f]{64}(?![\s\S])').hasMatch(digest)) {
      throw const FormatException('Invalid Swagger inventory provenance.');
    }
    validateRelativePath(path);
    return {
      'format': 'swagger',
      'version': '2.0',
      'path': path,
      'sha256': digest,
    };
  }

  static Map<String, Object?> _report(
    Map<String, dynamic> document,
    Map<String, Object?> source, {
    required bool includeMedia,
    required bool includeSecurity,
  }) {
    final summaries = <Map<String, Object?>>[];
    final ids = <String>{};
    final paths = document['paths'] as Map<String, dynamic>;
    final securityResolver = includeSecurity
        ? _FragmentResolver(document)
        : null;
    final reserveSecurity = _securityObservationBudget();
    for (final route in paths.keys.toList()..sort()) {
      final item = paths[route] as Map<String, dynamic>;
      for (final method in _methods) {
        if (!item.containsKey(method)) continue;
        final operation = item[method] as Map<String, dynamic>;
        final id = operation['operationId'];
        if (operation.containsKey('operationId') &&
            (id is! String || !_safeText(id, 128) || !ids.add(id))) {
          throw const FormatException(
            'Swagger operation IDs must be safe, distinct strings.',
          );
        }
        final responses = operation['responses'] as Map<String, dynamic>;
        final statuses =
            responses.keys.where((code) => !code.startsWith('x-')).toList()
              ..sort();
        final diagnostics = <Map<String, String>>[];
        final resolvedReferences = <String>[];
        if (statuses.isEmpty) {
          throw const FormatException(
            'Swagger operations require response status codes.',
          );
        }
        for (final code in statuses) {
          final response = responses[code];
          if (!_status.hasMatch(code) || response is! Map) {
            throw const FormatException(
              'Swagger has an invalid response status or object.',
            );
          }
          if (response.containsKey(r'$ref')) {
            final reference = response[r'$ref'];
            if (reference is! String) {
              throw const FormatException(
                'Swagger response references must be strings.',
              );
            }
            if (_resolvesResponse(document['responses'], reference)) {
              resolvedReferences.add(code);
            } else {
              diagnostics.add({
                'code': 'unresolved_response_reference',
                'status': code,
              });
            }
          } else if (response['description'] is! String) {
            throw const FormatException(
              'Swagger response objects require a description.',
            );
          }
        }
        summaries.add({
          'id': id,
          'method': method.toUpperCase(),
          'path': route,
          'responses': statuses,
          if (resolvedReferences.isNotEmpty)
            'resolved_response_references': resolvedReferences,
          'response_diagnostics': diagnostics,
          if (includeMedia)
            'media_type_evidence': _effectiveMedia(document, operation),
          if (securityResolver != null)
            'security_evidence': _operationSecurity(
              securityResolver,
              operation,
              document['securityDefinitions'],
              reserveSecurity,
              swagger2: true,
            ),
        });
      }
    }

    final operations = describeContractParameters(
      document,
      summaries,
      swagger2: true,
    );
    var partial = false;
    for (final operation in operations) {
      final diagnostics =
          operation['parameter_diagnostics'] as List<Map<String, Object?>>;
      final parameters = operation['parameters'] as List<Map<String, Object?>>;
      final bodies = parameters.where((p) => p['in'] == 'body').length;
      final hasForm = parameters.any((p) => p['in'] == 'formData');
      final conflictingBody = bodies > 1 || (bodies != 0 && hasForm);
      if (conflictingBody) {
        diagnostics.add({
          'code': 'conflicting_request_body_parameters',
          'scope': 'effective',
        });
      }
      operation['requestBody'] = conflictingBody
          ? null
          : bodies != 0 || hasForm
          ? true
          : diagnostics.isNotEmpty
          ? null
          : false;
      partial |=
          diagnostics.isNotEmpty ||
          (operation['response_diagnostics'] as List).isNotEmpty ||
          swaggerDeclarationNeedsReview(operation);
    }
    return {
      'status': partial ? 'partial' : 'observed',
      'source': source,
      'operations': operations,
    };
  }

  static Map<String, dynamic> _normalize(
    Object? raw,
    _SwaggerMediaSource mediaSource, {
    required bool includeSecurity,
  }) {
    if (raw is! Map || raw['swagger'] != '2.0' || raw.containsKey('openapi')) {
      throw const FormatException('Expected a Swagger 2.0 document.');
    }
    final paths = raw['paths'];
    if (paths is! Map || paths.length > 256) {
      throw const FormatException(
        'Swagger requires a mapping of up to 256 paths.',
      );
    }
    final parameters = raw['parameters'];
    final responses = raw['responses'];
    final schemes = raw['securityDefinitions'];
    if ((parameters is Map && parameters.length > 1024) ||
        (responses is Map && responses.length > 1024) ||
        (includeSecurity && schemes is Map && schemes.length > 1024)) {
      throw const FormatException(
        'Swagger allows up to 1,024 reusable entries per definition section.',
      );
    }
    final responseKeys = {
      if (responses is Map)
        for (final key in responses.keys.whereType<String>())
          if (_safeText(key, 2048)) key,
    };
    final observed = <Object?, Object?>{};
    for (final entry in paths.entries) {
      final route = entry.key;
      if (route is String && route.startsWith('x-')) continue;
      if (route is! String ||
          !_safeText(route, 2048) ||
          !route.startsWith('/') ||
          route.startsWith('//') ||
          route.contains(RegExp(r'\s|[?#\\]'))) {
        throw const FormatException(
          'Swagger contains an invalid operation path.',
        );
      }
      final item = entry.value;
      if (item is! Map ||
          item.keys.any(
            (key) =>
                key is! String ||
                (key != 'parameters' &&
                    !_methods.contains(key) &&
                    !key.startsWith('x-')),
          )) {
        throw const FormatException(
          'Swagger path items require explicit supported methods.',
        );
      }
      _checkParameters(item);
      observed[route] = {
        if (item.containsKey('parameters'))
          'parameters': _parameterArray(item['parameters']),
        for (final method in _methods)
          if (item.containsKey(method))
            method: _operation(
              item[method],
              responseKeys,
              mediaSource,
              includeSecurity: includeSecurity,
            ),
      };
    }
    return normalizeProjectDocument({
      'swagger': '2.0',
      'paths': observed,
      ..._mediaDeclarations(raw, mediaSource),
      if (includeSecurity && raw.containsKey('security'))
        'security': _securityDeclaration(raw['security']),
      if (includeSecurity && schemes is Map)
        'securityDefinitions': {
          for (final entry in schemes.entries)
            if (_safeSchemeName(entry.key))
              entry.key as String: _securityDefinition(entry.value),
        },
      if (parameters is Map)
        'parameters': {
          for (final entry in parameters.entries)
            if (entry.key case final String key when _safeText(key, 2048))
              key: _parameter(entry.value),
        },
      if (responses is Map)
        'responses': {
          for (final key in responseKeys)
            key: _response(responses[key], responseKeys),
        },
    }, boundExpandedText: true);
  }

  static Map<String, Object?> _operation(
    Object? value,
    Set<String> responseKeys,
    _SwaggerMediaSource mediaSource, {
    required bool includeSecurity,
  }) {
    if (value is! Map || value.containsKey(r'$ref')) {
      throw const FormatException(
        'Swagger methods require explicit operation objects.',
      );
    }
    _checkParameters(value);
    final responses = value['responses'];
    if (responses is! Map || responses.length > 128) {
      throw const FormatException(
        'Swagger requires a mapping of up to 128 responses per operation.',
      );
    }
    final observed = <String, Object?>{};
    for (final entry in responses.entries) {
      final key = switch (entry.key) {
        final String code => code,
        final int code => '$code',
        _ => throw const FormatException(
          'Swagger has an invalid response status.',
        ),
      };
      if (key.startsWith('x-')) continue;
      if (observed.containsKey(key)) {
        throw const FormatException(
          'Swagger response statuses must be distinct.',
        );
      }
      observed[key] = _response(entry.value, responseKeys);
    }
    return {
      if (value.containsKey('operationId')) 'operationId': value['operationId'],
      if (value.containsKey('parameters'))
        'parameters': _parameterArray(value['parameters']),
      'responses': observed,
      ..._mediaDeclarations(value, mediaSource),
      if (includeSecurity && value.containsKey('security'))
        'security': _securityDeclaration(value['security']),
    };
  }

  static Map<String, Object?>? _response(
    Object? value,
    Set<String> responseKeys,
  ) {
    if (value is! Map) return null;
    final reference = value[r'$ref'];
    return {
      if (value.containsKey(r'$ref'))
        r'$ref': reference is String
            ? responseKeys.contains(_definitionKey(reference, 'responses'))
                  ? reference
                  : ''
            : null,
      if (value.containsKey('description'))
        'description': value['description'] is String ? '' : null,
    };
  }

  static const _mediaFields = ['consumes', 'produces'];
  static const _mediaDiagnostics = {
    'invalid_media_declaration',
    'invalid_media_type_entry',
    'media_limit_exceeded',
  };

  static Map<String, Object?> _mediaDeclarations(
    Map owner,
    _SwaggerMediaSource source,
  ) => {
    if (source != _SwaggerMediaSource.legacy)
      for (final field in _mediaFields)
        if (owner.containsKey(field))
          field: source == _SwaggerMediaSource.stored
              ? _retainedMedia(owner[field])
              : _declaredMedia(owner[field]),
  };

  static Map<String, Object?> _declaredMedia(Object? value) {
    if (value is! List) {
      return _mediaSummary(
        'partial',
        diagnostics: ['invalid_media_declaration'],
      );
    }
    if (value.length > 64) {
      return _mediaSummary('partial', diagnostics: ['media_limit_exceeded']);
    }
    if (value.isEmpty) return _mediaSummary('none');
    final types = <String>{};
    var parameterized = 0;
    var invalid = false;
    for (final entry in value) {
      final media = _parseMediaType(entry);
      if (media == null) {
        invalid = true;
        continue;
      }
      types.add(media.type);
      if (media.parameterized) parameterized++;
    }
    return _mediaSummary(
      invalid ? 'partial' : 'observed',
      types: types.toList()..sort(),
      parameterized: parameterized,
      diagnostics: [if (invalid) 'invalid_media_type_entry'],
    );
  }

  static Map<String, Object?> _retainedMedia(Object? value) {
    const invalid = FormatException(
      'Invalid stored Swagger media declaration.',
    );
    if (value is! Map) throw invalid;
    final types = value['types'];
    final diagnostics = value['diagnostics'];
    final parameterized = value['parameterized_entries'];
    if (types is! List ||
        types.length > 64 ||
        types.any(
          (type) =>
              type is! String ||
              type.length > 512 ||
              !_mediaType.hasMatch(type) ||
              containsRecognizedCredential(type),
        ) ||
        types.toSet().length != types.length ||
        diagnostics is! List ||
        diagnostics.length > 1 ||
        diagnostics.any((code) => !_mediaDiagnostics.contains(code)) ||
        parameterized is! int ||
        parameterized < 0 ||
        parameterized > 64 ||
        (types.isEmpty && parameterized != 0)) {
      throw invalid;
    }
    final status = diagnostics.isNotEmpty
        ? 'partial'
        : types.isEmpty
        ? 'none'
        : 'observed';
    if (status != value['status']) throw invalid;
    return _mediaSummary(
      status,
      types: types.cast<String>().toList()..sort(),
      parameterized: parameterized,
      diagnostics: diagnostics.cast<String>().toList(),
    );
  }

  static Map<String, Object?> _effectiveMedia(Map document, Map operation) => {
    for (final field in _mediaFields)
      field: operation.containsKey(field)
          ? {'source': 'operation', ...(operation[field] as Map)}
          : document.containsKey(field)
          ? {'source': 'document', ...(document[field] as Map)}
          : {'source': 'undeclared', ..._mediaSummary('none')},
  };

  static Object? _securityDeclaration(Object? value) {
    if (value is! List || value.length > 16) return null;
    return [
      for (final alternative in value)
        if (alternative is! Map || alternative.length > 16)
          null
        else
          {
            for (final (index, entry) in alternative.entries.indexed)
              (_safeSchemeName(entry.key) ? entry.key as String : '!$index'):
                  _securityRequirements(entry.value),
          },
    ];
  }

  static List<String>? _securityRequirements(Object? value) {
    if (value is! List ||
        value.length > 64 ||
        value.any((item) => item is! String || item.length > 2048)) {
      return null;
    }
    return List<String>.filled(value.length, '');
  }

  static Map<String, Object?>? _securityDefinition(Object? value) {
    if (value is! Map || value.containsKey(r'$ref')) return null;
    final name = value['name'];
    final location = value['in'];
    final flow = value['flow'];
    return switch (value['type']) {
      'basic' => {'type': 'basic'},
      'apiKey' => {
        'type': 'apiKey',
        'in': const {'header', 'query'}.contains(location) ? location : null,
        'name': name is String && name.length <= 128 && name.trim().isNotEmpty
            ? 'declared'
            : null,
      },
      'oauth2' => {
        'type': 'oauth2',
        'flow': _swaggerOAuthFlows.contains(flow) ? flow : null,
      },
      _ => {},
    };
  }

  static bool _resolvesResponse(Object? definitions, String reference) {
    if (definitions is! Map) return false;
    final visited = <String>{};
    var link = reference;
    while (visited.length < 32) {
      final key = _definitionKey(link, 'responses');
      if (key == null || !visited.add(key)) return false;
      final target = definitions[key];
      if (target is! Map) return false;
      if (!target.containsKey(r'$ref')) return target['description'] is String;
      final nested = target[r'$ref'];
      if (nested is! String) return false;
      link = nested;
    }
    return false;
  }

  static Object? _parameterArray(Object? value) =>
      value is List ? [for (final item in value) _parameter(item)] : null;

  static Object? _parameter(Object? value) {
    if (value is! Map) return null;
    final name = value['name'];
    final location = value['in'];
    final required = value['required'];
    final reference = value[r'$ref'];
    return {
      if (value.containsKey('name'))
        'name': name is String
            ? (_safeText(name, 2048) && !_unsafeParameterName.hasMatch(name)) ||
                      name.isEmpty
                  ? name
                  : '='
            : null,
      if (value.containsKey('in'))
        'in':
            const {
              'path',
              'query',
              'header',
              'body',
              'formData',
            }.contains(location)
            ? location
            : null,
      if (value.containsKey('required'))
        'required': required is bool ? required : null,
      if (value.containsKey(r'$ref'))
        r'$ref': _localReference(reference, 'parameters'),
      for (final field in [r'$id', r'$dynamicRef', r'$recursiveRef'])
        if (value[field] is String) field: '',
    };
  }

  static String? _localReference(Object? value, String section) =>
      value is String
      ? _definitionKey(value, section) == null
            ? ''
            : value
      : null;

  static String? _definitionKey(String reference, String section) {
    if (reference.length > 2048) return null;
    final tokens = localJsonPointerTokens(reference);
    return tokens != null &&
            tokens.length == 2 &&
            tokens.first == section &&
            _safeText(tokens.last, 2048)
        ? tokens.last
        : null;
  }

  static void _checkParameters(Map<dynamic, dynamic> owner) {
    final parameters = owner['parameters'];
    if (parameters is List && parameters.length > 128) {
      throw const FormatException(
        'Swagger allows up to 128 selected parameters per scope.',
      );
    }
  }

  static bool _safeText(String value, int limit) =>
      value.length <= limit &&
      value.trim().isNotEmpty &&
      !_unsafeText.hasMatch(value) &&
      !containsRecognizedCredential(value);
}

bool swaggerMediaNeedsReview(Map<String, Object?> operation) {
  final evidence = operation['media_type_evidence'];
  return evidence is Map &&
      evidence.values.any((item) => (item as Map)['status'] == 'partial');
}

bool swaggerDeclarationNeedsReview(Map<String, Object?> operation) =>
    swaggerMediaNeedsReview(operation) ||
    (operation['security_evidence'] as Map?)?['status'] == 'partial';

Map<String, Object?> _compareSwaggerInventories(
  String before,
  String after,
  Map<String, dynamic> beforeDocument,
  Map<String, dynamic> afterDocument,
) {
  final previous = SwaggerOperationInventory.replay(beforeDocument);
  final current = SwaggerOperationInventory.replay(afterDocument);
  final beforeVersion = beforeDocument['schema_version'] as int;
  final afterVersion = afterDocument['schema_version'] as int;
  final sameMediaCoverage = (beforeVersion >= 2) == (afterVersion >= 2);
  final sameSecurityCoverage = (beforeVersion >= 3) == (afterVersion >= 3);
  final oldOperations = _swaggerOperations(
    previous,
    sameMediaCoverage,
    sameSecurityCoverage,
  );
  final newOperations = _swaggerOperations(
    current,
    sameMediaCoverage,
    sameSecurityCoverage,
  );
  final keys = {...oldOperations.keys, ...newOperations.keys}.toList()
    ..sort((a, b) {
      final path = a.path.compareTo(b.path);
      return path == 0 ? a.method.compareTo(b.method) : path;
    });
  final added = <Map<String, Object?>>[];
  final removed = <Map<String, Object?>>[];
  final changed = <Map<String, Object?>>[];
  final unresolved = <Map<String, Object?>>[];
  var unchanged = 0;
  for (final key in keys) {
    final old = oldOperations[key];
    final next = newOperations[key];
    final oldGaps = _swaggerGaps(old);
    final newGaps = _swaggerGaps(next);
    if (oldGaps.isNotEmpty || newGaps.isNotEmpty) {
      unresolved.add({
        'method': key.method,
        'path': key.path,
        'before': oldGaps,
        'after': newGaps,
      });
    }
    if (old == null) {
      added.add(next!);
    } else if (next == null) {
      removed.add(old);
    } else if (sameProjectValue(old, next)) {
      unchanged++;
    } else {
      changed.add(_compareSwaggerOperation(key, old, next));
    }
  }

  return {
    'before': before,
    'after': after,
    'before_source': previous['source'],
    'after_source': current['source'],
    'comparison_scope': 'swagger_operation_inventory',
    if (beforeVersion >= 4 || afterVersion >= 4)
      'api_version_comparison': _compareApiVersions(
        previous['api_version'] as Map<String, Object?>? ??
            const {'status': 'unavailable'},
        current['api_version'] as Map<String, Object?>? ??
            const {'status': 'unavailable'},
      ),
    if (!sameMediaCoverage) 'media_type_comparison': 'unavailable',
    if (!sameSecurityCoverage) 'security_comparison': 'unavailable',
    'schema_compatibility': 'unverified',
    'added': added,
    'removed': removed,
    'changed': changed,
    'unchanged': unchanged,
    'unresolved_operations': unresolved,
    'potential_breaking':
        removed.isNotEmpty ||
        changed.any((operation) => operation['potential_breaking'] == true),
    'review_required': true,
  };
}

Map<_OperationKey, Map<String, Object?>> _swaggerOperations(
  Map<String, Object?> report,
  bool includeMedia,
  bool includeSecurity,
) => {
  for (final operation in report['operations'] as List<Map<String, Object?>>)
    (
      method: operation['method'] as String,
      path: operation['path'] as String,
    ): {
      for (final entry in operation.entries)
        if ((includeMedia || entry.key != 'media_type_evidence') &&
            (includeSecurity || entry.key != 'security_evidence'))
          entry.key: entry.value,
    },
};

Map<String, Object?> _swaggerGaps(Map<String, Object?>? operation) => {
  for (final field in ['parameter_diagnostics', 'response_diagnostics'])
    if (operation?[field] case final List diagnostics
        when diagnostics.isNotEmpty)
      field: diagnostics,
  if (operation != null && swaggerMediaNeedsReview(operation))
    'media_type_evidence': operation['media_type_evidence'],
  if ((operation?['security_evidence'] as Map?)?['status'] == 'partial')
    'security_evidence': operation!['security_evidence'],
};

Map<String, Object?> _compareSwaggerOperation(
  _OperationKey key,
  Map<String, Object?> old,
  Map<String, Object?> next,
) {
  final oldStatuses = (old['responses'] as List<String>).toSet();
  final newStatuses = (next['responses'] as List<String>).toSet();
  final removedStatuses = oldStatuses.difference(newStatuses).toList();
  final oldParameters = _swaggerParameters(old);
  final newParameters = _swaggerParameters(next);
  final parametersComplete =
      (old['parameter_diagnostics'] as List).isEmpty &&
      (next['parameter_diagnostics'] as List).isEmpty;
  final requiredTightened =
      parametersComplete &&
      newParameters.entries.any(
        (entry) => entry.value && oldParameters[entry.key] != true,
      );
  final parameterRemoved =
      parametersComplete &&
      oldParameters.keys.any(
        (parameter) => !newParameters.containsKey(parameter),
      );
  return {
    'method': key.method,
    'path': key.path,
    'before': old,
    'after': next,
    'changed_fields':
        {...old.keys, ...next.keys}
            .where((field) => !sameProjectValue(old[field], next[field]))
            .toList()
          ..sort(),
    'added_statuses': newStatuses.difference(oldStatuses).toList(),
    'removed_statuses': removedStatuses,
    'parameter_evidence': parametersComplete ? 'observed' : 'partial',
    'potential_breaking':
        removedStatuses.isNotEmpty ||
        (old['id'] != null && old['id'] != next['id']) ||
        requiredTightened ||
        parameterRemoved,
  };
}

Map<_ParameterKey, bool> _swaggerParameters(Map<String, Object?> operation) => {
  for (final parameter in operation['parameters'] as List<Map<String, Object?>>)
    (name: parameter['name'] as String, location: parameter['in'] as String):
        parameter['required'] as bool,
};
