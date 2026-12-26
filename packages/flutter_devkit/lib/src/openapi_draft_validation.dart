import 'contract_catalog.dart';
import 'contracts.dart';
import 'project.dart';
import 'security.dart';

/// Checks operation identities and parameter declarations in a local draft.
abstract final class OpenApiDraftValidation {
  static final _control = RegExp(
    r'[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]',
  );
  static final _template = RegExp(r'\{([^{}]+)\}');
  static final _invalidRoute = RegExp(r'[\s?#\\]');

  static Map<String, Object?> inspect(
    Object? input,
    String path,
    String digest,
  ) {
    if (input is! Map) {
      throw const FormatException('Expected a mapping for an OpenAPI draft.');
    }
    if (!_safeLabel(path, 2048)) {
      throw const FormatException(
        'Select a safe project-relative OpenAPI draft.',
      );
    }
    validateRelativePath(path);
    final paths = input['paths'];
    if (paths is! Map || paths.length > 256) {
      throw const FormatException(
        'OpenAPI draft preflight accepts up to 256 paths.',
      );
    }
    final document = normalizeProjectDocument(input, boundExpandedText: true);
    final service = ContractService(document);
    final List<Map<String, Object?>> summaries;
    try {
      summaries = service.operations();
    } on FormatException {
      throw const FormatException(
        'The OpenAPI draft has invalid paths or operations.',
      );
    }
    final operations = describeContractParameters(
      document,
      summaries,
      includeSchemas: true,
      includePagination: true,
    );
    final references = describeDraftReferences(document, summaries);
    final payloads = describeOpenApiPayloadDeclarations(document, summaries);
    final security = describeOpenApiSecurity(document, summaries);
    var partial = false;
    for (final (index, operation) in operations.indexed) {
      final route = operation['path'] as String;
      final id = operation['id'] as String?;
      if (!_safeLabel(route, 2048) ||
          route.startsWith('//') ||
          _invalidRoute.hasMatch(route) ||
          (id != null && !_safeLabel(id, 128))) {
        throw const FormatException(
          'OpenAPI contains unsafe operation metadata.',
        );
      }
      final fields = operation['parameters'] as List<Map<String, Object?>>;
      final hasParameterGaps =
          (operation['parameter_diagnostics'] as List).isNotEmpty;
      final diagnostics = _pathDiagnostics(
        route,
        fields,
        hasParameterGaps: hasParameterGaps,
      );
      operation['path_diagnostics'] = diagnostics;
      final referenceEvidence = references[index];
      final (:media, :schemas) = payloads[index];
      final securityEvidence = security[index];
      operation['reference_evidence'] = referenceEvidence;
      operation['media_type_evidence'] = media;
      operation['payload_schema_evidence'] = schemas;
      if (operation['pagination_evidence']
          case final Map<String, Object?> pagination) {
        operation['pagination_evidence'] = observeOpenApiPaginationResponse(
          pagination,
          schemas,
        );
      }
      operation['security_evidence'] = securityEvidence;
      partial |=
          diagnostics.isNotEmpty ||
          hasParameterGaps ||
          (operation['pagination_evidence'] as Map?)?['status'] == 'partial' ||
          (operation['parameter_schema_evidence'] as Map)['status'] ==
              'partial' ||
          referenceEvidence['status'] == 'partial' ||
          media['status'] == 'partial' ||
          schemas['status'] == 'partial' ||
          securityEvidence['status'] == 'partial';
    }
    return {
      'status': partial ? 'partial' : 'checked',
      'validation_scope': 'operation_declarations',
      'schema_validation': 'unverified',
      'api_version': describeDeclaredApiVersion(document),
      'source': {
        'format': 'openapi',
        'version': document['openapi'],
        'path': path,
        'sha256': digest,
      },
      'operations': operations,
    };
  }

  static List<Map<String, String>> _pathDiagnostics(
    String route,
    List<Map<String, Object?>> parameters, {
    required bool hasParameterGaps,
  }) {
    final names = {for (final match in _template.allMatches(route)) match[1]!};
    final remaining = route.replaceAll(_template, '');
    if (remaining.contains('{') ||
        remaining.contains('}') ||
        names.any((name) => !_safeLabel(name, 128))) {
      return [
        {'code': 'malformed_path_template'},
      ];
    }
    final declared = {
      for (final parameter in parameters)
        if (parameter['in'] == 'path') parameter['name'] as String,
    };
    return [
      for (final name in names.difference(declared).toList()..sort())
        {
          'code': hasParameterGaps
              ? 'path_parameter_unconfirmed'
              : 'missing_path_parameter',
          'name': name,
        },
      for (final name in declared.difference(names).toList()..sort())
        {'code': 'unused_path_parameter', 'name': name},
    ];
  }

  static bool _safeLabel(String value, int limit) =>
      value.length <= limit &&
      value.trim().isNotEmpty &&
      !_control.hasMatch(value) &&
      !containsRecognizedCredential(value);
}
