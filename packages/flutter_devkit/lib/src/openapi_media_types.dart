part of 'contract_catalog.dart';

final _mediaType = RegExp(
  r'^(?:[a-z0-9!#$&^_.+-]+/(?:[a-z0-9!#$&^_.+-]+|\*)|\*/\*)(?![\s\S])',
);

typedef OpenApiPayloadEvidence = ({
  Map<String, Object?> media,
  Map<String, Object?> schemas,
});

/// Reads declared media types and payload schema shapes from OpenAPI operations.
List<OpenApiPayloadEvidence> describeOpenApiPayloadDeclarations(
  Map<String, dynamic> document,
  List<Map<String, Object?>> summaries,
) {
  final resolver = _FragmentResolver(document);
  final schemas = _SchemaShapeProjection(resolver);
  final paths = document['paths'] as Map<String, dynamic>;
  final result = <OpenApiPayloadEvidence>[];
  for (final summary in summaries) {
    final (_, operation) = resolver.operationObjects(paths, summary);
    final responses = operation['responses'] as Map<String, dynamic>;
    final responseEvidence = {
      for (final status in summary['responses'] as List<String>)
        status: _payloadEvidence(schemas, responses[status], 'responses'),
    };
    final request = operation.containsKey('requestBody')
        ? _payloadEvidence(schemas, operation['requestBody'], 'requestBodies')
        : _withBodyRequiredness(_emptyPayload('none'), const {
            'status': 'absent',
          });
    result.add((
      media: _operationPayloadEvidence(request.media, {
        for (final entry in responseEvidence.entries)
          entry.key: entry.value.media,
      }),
      schemas: _operationPayloadEvidence(request.schemas, {
        for (final entry in responseEvidence.entries)
          entry.key: entry.value.schemas,
      }),
    ));
  }
  return result;
}

Map<String, Object?> _operationPayloadEvidence(
  Map<String, Object?> request,
  Map<String, Map<String, Object?>> responses,
) => {
  'status':
      request['status'] == 'partial' ||
          responses.values.any((evidence) => evidence['status'] == 'partial')
      ? 'partial'
      : 'observed',
  'request': request,
  'responses': responses,
};

OpenApiPayloadEvidence _payloadEvidence(
  _SchemaShapeProjection schemas,
  Object? value,
  String section,
) {
  final isRequest = section == 'requestBodies';
  if (value is! Map<String, dynamic>) {
    final empty = _emptyPayload('partial', ['invalid_content_owner']);
    return isRequest
        ? _withBodyRequiredness(empty, const {'status': 'unresolved'})
        : empty;
  }
  final owner = schemas.resolver.componentObject(value, section);
  if (owner == null) {
    final empty = _emptyPayload('partial', ['unresolved_content_reference']);
    return isRequest
        ? _withBodyRequiredness(empty, const {'status': 'unresolved'})
        : empty;
  }
  final payload = _resolvedPayloadEvidence(schemas, owner, section);
  if (!isRequest) return payload;
  final required = owner['required'];
  return _withBodyRequiredness(payload, {
    if (!owner.containsKey('required')) ...{
      'status': 'defaulted',
      'required': false,
    } else if (required is bool) ...{
      'status': 'declared',
      'required': required,
    } else ...{
      'status': 'partial',
      'diagnostic': 'invalid_request_body_requiredness',
    },
  });
}

OpenApiPayloadEvidence _withBodyRequiredness(
  OpenApiPayloadEvidence evidence,
  Map<String, Object?> requiredness,
) => (
  media: evidence.media,
  schemas: {
    ...evidence.schemas,
    if (requiredness['status'] == 'partial') 'status': 'partial',
    'body_requiredness': requiredness,
  },
);

OpenApiPayloadEvidence _resolvedPayloadEvidence(
  _SchemaShapeProjection schemas,
  Map<String, dynamic> owner,
  String section,
) {
  final content = owner['content'];
  if (section == 'responses' &&
      (!owner.containsKey('content') || (content is Map && content.isEmpty))) {
    return _emptyPayload('none');
  }
  if (content is! Map || content.isEmpty) {
    return _emptyPayload('partial', ['invalid_content']);
  }
  if (content.length > 64) {
    return _emptyPayload('partial', ['content_limit_exceeded']);
  }
  final types = <String>{};
  final schemaEntries = <Map<String, Object?>>[];
  var parameterized = 0;
  var invalid = false;
  var schemaLimitReached = false;
  for (final entry in content.entries) {
    final media = _parseMediaType(entry.key);
    final mediaContent = entry.value;
    if (media == null ||
        containsRecognizedCredential(media.type) ||
        mediaContent is! Map) {
      invalid = true;
      continue;
    }
    types.add(media.type);
    if (media.parameterized) parameterized++;
    final schema = schemas.observe(media.type, mediaContent);
    if (schema == null) {
      schemaLimitReached = true;
    } else {
      schemaEntries.add(schema);
    }
  }
  return (
    media: _mediaSummary(
      invalid ? 'partial' : 'observed',
      types: types.toList()..sort(),
      parameterized: parameterized,
      diagnostics: [if (invalid) 'invalid_media_type_entry'],
    ),
    schemas: _schemaSummary(
      invalid ||
              schemaLimitReached ||
              schemaEntries.any((entry) => entry['status'] == 'partial')
          ? 'partial'
          : 'observed',
      entries: schemaEntries,
      diagnostics: [
        if (invalid) 'invalid_media_type_entry',
        if (schemaLimitReached) 'schema_observation_limit',
      ],
    ),
  );
}

OpenApiPayloadEvidence _emptyPayload(
  String status, [
  List<String> diagnostics = const [],
]) => (
  media: _mediaSummary(status, diagnostics: diagnostics),
  schemas: _schemaSummary(status, diagnostics: diagnostics),
);

({String type, bool parameterized})? _parseMediaType(Object? key) {
  if (key is! String || key.length > 512 || containsRecognizedCredential(key)) {
    return null;
  }
  final separator = key.indexOf(';');
  final essence = (separator < 0 ? key : key.substring(0, separator))
      .trim()
      .toLowerCase();
  if (!_mediaType.hasMatch(essence) || separator == key.length - 1) {
    return null;
  }
  return (type: essence, parameterized: separator >= 0);
}

Map<String, Object?> _mediaSummary(
  String status, {
  List<String> types = const [],
  List<String> diagnostics = const [],
  int parameterized = 0,
}) => {
  'status': status,
  'types': types,
  'parameterized_entries': parameterized,
  'diagnostics': diagnostics,
};
