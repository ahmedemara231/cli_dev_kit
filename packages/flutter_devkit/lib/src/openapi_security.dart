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
  final reserve = _securityObservationBudget();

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

bool Function(int) _securityObservationBudget() {
  var remaining = 8192;
  return (count) {
    if (count > remaining) return false;
    remaining -= count;
    return true;
  };
}

Map<String, Object?>? _compareOpenApiSecurity(
  Map<String, Object?> before,
  Map<String, Object?> after, {
  required bool includeEquivalent,
}) {
  final changed = [
    for (final field in [
      'source',
      'status',
      'declares_anonymous_alternative',
      'diagnostics',
    ])
      if (!sameProjectValue(before[field], after[field])) field,
    if (!sameProjectValue(
      _securityAlternativeSignatures(before['alternatives']),
      _securityAlternativeSignatures(after['alternatives']),
    ))
      'alternatives',
  ];
  if (changed.isEmpty && !includeEquivalent) return null;
  return {
    'comparison_scope': 'declared_security_requirements',
    'status': before['status'] == 'partial' || after['status'] == 'partial'
        ? 'partial'
        : 'observed',
    'before': before,
    'after': after,
    'changed_fields': changed,
    'scope_identities': 'unverified',
    'enforcement': 'unverified',
  };
}

List<String>? _securityAlternativeSignatures(Object? value) {
  if (value is! List<Map<String, Object?>>) return null;
  return [
    for (final alternative in value)
      _canonical({
        ...alternative,
        if (alternative['requirements'] case final List requirements)
          'requirements': requirements.map(_canonical).toList()..sort(),
      }),
  ]..sort();
}

Map<String, Object?> _operationSecurity(
  _FragmentResolver resolver,
  Map<String, dynamic> operation,
  Object? schemes,
  bool Function(int) reserve, {
  bool swagger2 = false,
}) {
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
        _schemeEvidence(
          resolver,
          schemes,
          entry.key,
          entry.value,
          swagger2: swagger2,
        ),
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
  Object? requirements, {
  required bool swagger2,
}) {
  if (!_safeSchemeName(name)) {
    return {'status': 'unsafe_scheme_name'};
  }
  if (requirements is! List ||
      requirements.length > 64 ||
      requirements.any((item) => item is! String || item.length > 2048)) {
    return {'name': name, 'status': 'invalid_scheme_requirements'};
  }
  final available = schemes is Map ? schemes[name] : null;
  final owner = available is Map<String, dynamic>
      ? swagger2
            ? available
            : resolver.componentObject(available, 'securitySchemes')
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
    'apiKey' => _apiKeyMetadata(owner, swagger2: swagger2),
    'http' when !swagger2 => _httpMetadata(owner),
    'basic' when swagger2 => const <String, Object?>{},
    'mutualTLS'
        when !swagger2 &&
            (resolver.document['openapi'] as String).startsWith('3.1.') =>
      const <String, Object?>{},
    'oauth2' when swagger2 && _swaggerOAuthFlows.contains(owner['flow']) =>
      const <String, Object?>{},
    'oauth2' when !swagger2 && owner['flows'] is Map =>
      const <String, Object?>{},
    'openIdConnect' when !swagger2 && owner['openIdConnectUrl'] is String =>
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

const _swaggerOAuthFlows = {
  'implicit',
  'password',
  'application',
  'accessCode',
};

bool _safeSchemeName(Object? name) =>
    name is String &&
    _securitySchemeName.hasMatch(name) &&
    !containsRecognizedCredential(name);

Map<String, Object?>? _apiKeyMetadata(
  Map<String, dynamic> owner, {
  required bool swagger2,
}) {
  final location = owner['in'];
  final name = owner['name'];
  final locations = swagger2
      ? const {'header', 'query'}
      : const {'header', 'query', 'cookie'};
  if (!locations.contains(location) ||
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
