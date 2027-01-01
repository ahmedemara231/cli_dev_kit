part of 'contract_catalog.dart';

const _openApiPaginationKey = 'x-devkit-pagination';
final _paginationResponseStatus = RegExp(r'^2(?:[0-9]{2}|XX)$');

Map<String, Object?>? _paginationFrom(Map<String, Object?> operation) =>
    operation['pagination_evidence'] as Map<String, Object?>?;

Map<String, Object?>? _comparePagination(Map? before, Map? after) {
  if (sameProjectValue(before, after)) return null;
  final previous = before ?? const {'status': 'not_declared'};
  final current = after ?? const {'status': 'not_declared'};
  final partial =
      previous['status'] == 'partial' || current['status'] == 'partial';
  return {
    'status': partial ? 'partial' : 'observed',
    'before': previous,
    'after': current,
    if (!partial)
      'changed_fields': [
        for (final field in [
          'mode',
          'position_parameter',
          'size_parameter',
          'continuation',
          'continuation_evidence',
        ])
          if (!sameProjectValue(previous[field], current[field])) field,
      ],
    'runtime': 'unverified',
  };
}

Map<String, Object?> _describePagination(
  Object? input,
  List<_ParameterEntry> effective, {
  required bool incompleteParameters,
}) {
  const modes = {'cursor', 'offset', 'page'};
  const keys = {'mode', 'position_parameter', 'size_parameter', 'continuation'};
  if (input is! Map ||
      input.length > keys.length ||
      !input.keys.every(keys.contains) ||
      !modes.contains(input['mode']) ||
      !_safePaginationParameter(input['position_parameter']) ||
      (input.containsKey('size_parameter') &&
          !_safePaginationParameter(input['size_parameter'])) ||
      input['position_parameter'] == input['size_parameter']) {
    return {
      'status': 'partial',
      'runtime': 'unverified',
      'diagnostics': ['invalid_pagination_declaration'],
    };
  }
  final queryNames = {
    for (final parameter in effective)
      if (parameter.key!.location == 'query') parameter.key!.name,
  };
  final position = input['position_parameter'] as String;
  final size = input['size_parameter'] as String?;
  final missing = [
    for (final name in [position, ?size])
      if (!queryNames.contains(name)) name,
  ];
  final diagnostics = [
    if (incompleteParameters) 'incomplete_parameter_inventory',
    if (missing.isNotEmpty && !incompleteParameters)
      'missing_pagination_query_parameter',
  ];
  final continuation = _paginationContinuation(input);
  if (input.containsKey('continuation') && continuation == null) {
    diagnostics.add('invalid_cursor_continuation');
  }
  return {
    'status': diagnostics.isEmpty ? 'observed' : 'partial',
    'mode': input['mode'],
    'position_parameter': position,
    if (size != null) 'size_parameter': size,
    if (continuation != null) 'continuation': continuation,
    if (missing.isNotEmpty && !incompleteParameters)
      'missing_query_parameters': missing,
    'runtime': 'unverified',
    'diagnostics': diagnostics,
  };
}

Map<String, Object?>? _paginationContinuation(Map input) {
  final continuation = input['continuation'];
  if (input['mode'] != 'cursor' ||
      continuation is! Map ||
      continuation.length != 3) {
    return null;
  }
  final status = continuation['response_status'];
  final property = continuation['property'];
  final mediaType = _parseMediaType(continuation['media_type']);
  if (status is! String ||
      !_paginationResponseStatus.hasMatch(status) ||
      property is! String ||
      !isSafeApiPropertyName(property) ||
      mediaType == null ||
      mediaType.parameterized ||
      containsRecognizedCredential(mediaType.type)) {
    return null;
  }
  return {
    'response_status': status,
    'media_type': mediaType.type,
    'property': property,
  };
}

/// Connects an explicit cursor continuation to observed response schema fields.
Map<String, Object?> observeOpenApiPaginationResponse(
  Map<String, Object?> pagination,
  Map<String, Object?> payloadSchemas,
) {
  final binding = pagination['continuation'];
  if (binding is! Map) return pagination;
  final evidence = _continuationEvidence(payloadSchemas, binding);
  return {
    ...pagination,
    if (evidence['status'] == 'partial') 'status': 'partial',
    'continuation_evidence': evidence,
  };
}

Map<String, Object?> _continuationEvidence(Map schemas, Map binding) {
  Map<String, Object?> partial(String reason) => {
    'status': 'partial',
    'diagnostic': reason,
  };
  final response = (schemas['responses'] as Map)[binding['response_status']];
  if (response is! Map) return partial('missing_continuation_response');
  final matching = (response['entries'] as List).cast<Map>().where(
    (entry) => entry['media_type'] == binding['media_type'],
  );
  final diagnostics = response['diagnostics'] as List;
  if (matching.length != 1 ||
      diagnostics.contains('schema_observation_limit') ||
      diagnostics.contains('invalid_media_type_entry')) {
    return partial('unresolved_continuation_media');
  }
  return _continuationPropertyEvidence(matching.single, binding['property']);
}

Map<String, Object?> _continuationPropertyEvidence(Map? schema, Object? name) {
  Map<String, Object?> partial(String reason) => {
    'status': 'partial',
    'diagnostic': reason,
  };
  final properties = schema?['object_properties'];
  if (properties is! Map) return partial('unresolved_continuation_properties');
  for (final field in (properties['entries'] as List).cast<Map>()) {
    if (field['name'] != name) continue;
    if (field['status'] != 'observed') {
      return partial('unresolved_continuation_property_schema');
    }
    return {
      'status': 'observed',
      'types': field['types'],
      'nullable_by_type': field['nullable_by_type'],
      'declared_required': field['declared_required'],
    };
  }
  return partial(
    properties['status'] == 'observed'
        ? 'missing_continuation_property'
        : 'unresolved_continuation_properties',
  );
}

bool _safePaginationParameter(Object? value) =>
    value is String &&
    value.isNotEmpty &&
    value.length <= 128 &&
    !_unsafeParameterName.hasMatch(value) &&
    !containsRecognizedCredential(value);
