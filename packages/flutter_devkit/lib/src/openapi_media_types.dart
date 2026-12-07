part of 'contract_catalog.dart';

final _mediaType = RegExp(
  r'^(?:[a-z0-9!#$&^_.+-]+/(?:[a-z0-9!#$&^_.+-]+|\*)|\*/\*)(?![\s\S])',
);

/// Reads declared media type names from OpenAPI request and response objects.
List<Map<String, Object?>> describeOpenApiMediaTypes(
  Map<String, dynamic> document,
  List<Map<String, Object?>> summaries,
) {
  final resolver = _FragmentResolver(document);
  final paths = document['paths'] as Map<String, dynamic>;
  final result = <Map<String, Object?>>[];
  for (final summary in summaries) {
    final (_, operation) = resolver.operationObjects(paths, summary);
    final responses = operation['responses'] as Map<String, dynamic>;
    final responseEvidence = {
      for (final status in summary['responses'] as List<String>)
        status: _mediaEvidence(resolver, responses[status], 'responses'),
    };
    final request = operation.containsKey('requestBody')
        ? _mediaEvidence(resolver, operation['requestBody'], 'requestBodies')
        : _mediaSummary('none');
    result.add({
      'status':
          request['status'] == 'partial' ||
              responseEvidence.values.any(
                (evidence) => evidence['status'] == 'partial',
              )
          ? 'partial'
          : 'observed',
      'request': request,
      'responses': responseEvidence,
    });
  }
  return result;
}

Map<String, Object?> _mediaEvidence(
  _FragmentResolver resolver,
  Object? value,
  String section,
) {
  if (value is! Map<String, dynamic>) {
    return _mediaSummary('partial', diagnostics: ['invalid_content_owner']);
  }
  final owner = _mediaOwner(resolver, value, section);
  if (owner == null) {
    return _mediaSummary(
      'partial',
      diagnostics: ['unresolved_content_reference'],
    );
  }
  final content = owner['content'];
  if (section == 'responses' &&
      (!owner.containsKey('content') || (content is Map && content.isEmpty))) {
    return _mediaSummary('none');
  }
  if (content is! Map || content.isEmpty) {
    return _mediaSummary('partial', diagnostics: ['invalid_content']);
  }
  if (content.length > 64) {
    return _mediaSummary('partial', diagnostics: ['content_limit_exceeded']);
  }
  final types = <String>{};
  var parameterized = 0;
  var invalid = false;
  for (final entry in content.entries) {
    final media = _parseMediaType(entry.key);
    if (media == null || entry.value is! Map) {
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

Map<String, dynamic>? _mediaOwner(
  _FragmentResolver resolver,
  Map<String, dynamic> value,
  String section,
) {
  var owner = value;
  final visited = <String>{};
  while (true) {
    if (owner.containsKey(r'$id') ||
        owner.containsKey(r'$dynamicRef') ||
        owner.containsKey(r'$recursiveRef')) {
      return null;
    }
    if (!owner.containsKey(r'$ref')) return owner;
    final reference = owner[r'$ref'];
    if (reference is! String ||
        reference.length > 2048 ||
        visited.length >= 32) {
      return null;
    }
    final tokens = localJsonPointerTokens(reference);
    if (tokens == null ||
        tokens.length != 3 ||
        tokens[0] != 'components' ||
        tokens[1] != section) {
      return null;
    }
    final target = resolver._target(reference);
    if (target == null ||
        !visited.add(target.pointer) ||
        target.value is! Map<String, dynamic>) {
      return null;
    }
    owner = target.value as Map<String, dynamic>;
  }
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
