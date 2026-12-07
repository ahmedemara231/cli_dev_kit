part of 'contract_catalog.dart';

final _securitySchemeName = RegExp(r'^[a-zA-Z0-9_.-]{1,128}(?![\s\S])');
final _httpSecurityScheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]{0,31}(?![\s\S])');

/// Observes scoped requirements and scheme metadata in OpenAPI declarations.
List<Map<String, Object?>> describeOpenApiSecurity(
  Map<String, dynamic> document,
  List<Map<String, Object?>> summaries,
) {
  final resolver = _FragmentResolver(document);
  final paths = document['paths'] as Map<String, dynamic>;
  final components = document['components'];
  final schemes = components is Map ? components['securitySchemes'] : null;
  var remaining = 8192;
  bool reserve(int count) {
    if (count > remaining) return false;
    remaining -= count;
    return true;
  }

  return [
    for (final summary in summaries)
      _operationSecurity(
        resolver,
        resolver.operationObjects(paths, summary).$2,
        schemes,
        reserve,
      ),
  ];
}

Map<String, Object?> _operationSecurity(
  _FragmentResolver resolver,
  Map<String, dynamic> operation,
  Object? schemes,
  bool Function(int) reserve,
) {
  final inherited = resolver.document;
  final source = operation.containsKey('security')
      ? 'operation'
      : inherited.containsKey('security')
      ? 'document'
      : 'undeclared';
  final value = source == 'operation'
      ? operation['security']
      : inherited['security'];
  if (source == 'undeclared') {
    return {
      'source': source,
      'status': 'undeclared',
      'enforcement': 'unverified',
    };
  }
  if (value is! List || value.length > 16) {
    return {
      'source': source,
      'status': 'partial',
      'enforcement': 'unverified',
      'diagnostics': ['invalid_or_oversized_security_declaration'],
    };
  }
  final alternatives = <Map<String, Object?>>[];
  var partial = false;
  var anonymous = value.isEmpty;
  for (final alternative in value) {
    if (alternative is! Map || alternative.length > 16) {
      partial = true;
      alternatives.add({'status': 'invalid_alternative'});
      continue;
    }
    if (!reserve(alternative.length)) {
      partial = true;
      alternatives.add({'status': 'observation_limit'});
      continue;
    }
    anonymous |= alternative.isEmpty;
    final requirements = [
      for (final entry in alternative.entries)
        _schemeEvidence(resolver, schemes, entry.key, entry.value),
    ];
    final complete = requirements.every((row) => row['status'] == 'observed');
    partial |= !complete;
    alternatives.add({
      'status': complete ? 'observed' : 'partial',
      'requirements': requirements,
    });
  }
  return {
    'source': source,
    'status': partial ? 'partial' : 'observed',
    'enforcement': 'unverified',
    'declares_anonymous_alternative': anonymous,
    'alternatives': alternatives,
  };
}

Map<String, Object?> _schemeEvidence(
  _FragmentResolver resolver,
  Object? schemes,
  Object? name,
  Object? requirements,
) {
  if (name is! String ||
      !_securitySchemeName.hasMatch(name) ||
      containsRecognizedCredential(name)) {
    return {'status': 'unsafe_scheme_name'};
  }
  if (requirements is! List ||
      requirements.length > 64 ||
      requirements.any((item) => item is! String || item.length > 2048)) {
    return {'name': name, 'status': 'invalid_scheme_requirements'};
  }
  final available = schemes is Map ? schemes[name] : null;
  final owner = available is Map<String, dynamic>
      ? resolver.componentObject(available, 'securitySchemes')
      : null;
  if (owner == null) {
    return {
      'name': name,
      'status': 'unresolved_scheme',
      'requirement_count': requirements.length,
    };
  }

  final type = owner['type'];
  final details = switch (type) {
    'apiKey' => _apiKeyMetadata(owner),
    'http' => _httpMetadata(owner),
    'mutualTLS'
        when (resolver.document['openapi'] as String).startsWith('3.1.') =>
      const <String, Object?>{},
    'oauth2' when owner['flows'] is Map => const <String, Object?>{},
    'openIdConnect' when owner['openIdConnectUrl'] is String =>
      const <String, Object?>{},
    _ => null,
  };
  return {
    'name': name,
    'status': details == null ? 'invalid_or_unsupported_scheme' : 'observed',
    'requirement_count': requirements.length,
    if (details != null) ...{'type': type, ...details},
  };
}

Map<String, Object?>? _apiKeyMetadata(Map<String, dynamic> owner) {
  final location = owner['in'];
  final name = owner['name'];
  if (!const {'header', 'query', 'cookie'}.contains(location) ||
      name is! String ||
      name.length > 128 ||
      name.trim().isEmpty) {
    return null;
  }
  return {'location': location};
}

Map<String, Object?>? _httpMetadata(Map<String, dynamic> owner) {
  final scheme = owner['scheme'];
  if (scheme is! String ||
      !_httpSecurityScheme.hasMatch(scheme) ||
      containsRecognizedCredential(scheme)) {
    return null;
  }
  return {'http_scheme': scheme.toLowerCase()};
}
