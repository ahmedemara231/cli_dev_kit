import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'contracts.dart';
import 'json_example_inventory.dart';
import 'json_pointer.dart';
import 'postman_request_inventory.dart';
import 'project.dart';
import 'security.dart';
import 'snapshot_reader.dart';

part 'manual_api_inventory.dart';
part 'openapi_catalog_record.dart';
part 'openapi_media_types.dart';
part 'openapi_pagination.dart';
part 'openapi_payload_comparison.dart';
part 'openapi_payload_schemas.dart';
part 'openapi_security.dart';
part 'swagger_operation_inventory.dart';

/// Inspects and compares project-owned OpenAPI documents without network access.
final class ContractCatalog {
  ContractCatalog(this._project);

  static const storageDirectory = '.devkit/contracts';
  static const _directory = storageDirectory;
  static final _validId = RegExp(r'^[a-z][a-z0-9_]*$');

  final Project _project;

  static String pathFor(String id) {
    if (!_validId.hasMatch(id)) {
      throw const FormatException('Expected a lowercase contract identifier.');
    }
    final path = '$_directory/$id.json';
    validateRelativePath(path);
    return path;
  }

  static bool isFixtureOperationId(String operation) =>
      operation.isNotEmpty &&
      operation.length <= 128 &&
      !_openApiMetadataControl.hasMatch(operation) &&
      !containsRecognizedCredential(operation);

  /// Lists sorted identifiers of regular JSON files in the catalog.
  ///
  /// Documents are parsed and checked on [load], [operations], or [diff].
  List<String> list() {
    final path = _project.resolve(_directory);
    final type = FileSystemEntity.typeSync(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return [];
    if (type != FileSystemEntityType.directory) {
      throw const FormatException('The contract catalog must be a directory.');
    }
    final ids = <String>[];
    for (final entry in Directory(path).listSync(followLinks: false)) {
      if (entry is! File || p.extension(entry.path) != '.json') continue;
      final id = p.basenameWithoutExtension(entry.path);
      try {
        pathFor(id);
      } on FormatException {
        continue;
      }
      ids.add(id);
    }
    return ids..sort();
  }

  ContractService load(String id) => _load(id).service;

  /// Reads a fresh copy of the validated, project-local OpenAPI document.
  Map<String, dynamic> document(String id) => _load(id).document;

  /// Selects a declared response schema from one exact OpenAPI record.
  ({
    Map<String, dynamic> schema,
    Map<String, Object?> source,
    Map<String, dynamic>? Function(Map<String, dynamic>) resolveSchema,
    Map<String, Object?>? pagination,
    String? nullContinuationProperty,
    ContractService service,
  })
  responseFixtureSchema(
    String id, {
    required String operation,
    required String status,
    required String media,
    required String scenario,
    String? itemsProperty,
    bool nullContinuation = false,
  }) {
    if ((itemsProperty != null && scenario != 'pagination') ||
        (nullContinuation && itemsProperty == null)) {
      throw const FormatException(
        'Select cursor pagination with an items property.',
      );
    }
    final normalized = _parseMediaType(media);
    final responseStatus = scenario == 'error'
        ? _errorResponseStatus
        : _successResponseStatus;
    if (!responseStatus.hasMatch(status) ||
        normalized == null ||
        normalized.parameterized ||
        containsRecognizedCredential(normalized.type) ||
        !isFixtureOperationId(operation)) {
      throw const FormatException(
        'Select a safe operation, status matching the scenario and media type.',
      );
    }
    final captured = capture(id);
    final contract = _validatedOpenApi(captured.document);
    final matches = contract.operations.where((row) => row['id'] == operation);
    if (matches.length != 1) {
      throw const FormatException(
        'Select an unambiguous OpenAPI operation ID.',
      );
    }
    final resolver = _FragmentResolver(contract.document);
    final supportsTypeUnions = (contract.document['openapi'] as String)
        .startsWith('3.1.');
    Map<String, dynamic>? resolveSchema(Map<String, dynamic> schema) {
      final resolved = resolver.componentObject(schema, 'schemas');
      if (resolved == null ||
          (!supportsTypeUnions && resolved['type'] is List)) {
        return null;
      }
      if (scenario == 'nullables' &&
          supportsTypeUnions &&
          resolved.containsKey('nullable')) {
        return {...resolved}..remove('nullable');
      }
      return resolved;
    }

    final paths = contract.document['paths'] as Map<String, dynamic>;
    final (_, selected) = resolver.operationObjects(paths, matches.single);
    Map<String, Object?>? pagination;
    if (scenario == 'pagination') {
      pagination = _paginationFrom(
        _parameterSummary(
          matches.single,
          paths,
          resolver,
          null,
          includePagination: true,
        ),
      );
      if (pagination == null ||
          pagination['status'] != 'observed' ||
          !const {'page', 'offset', 'cursor'}.contains(pagination['mode'])) {
        throw const FormatException(
          'Pagination fixtures require an observed pagination declaration.',
        );
      }
      if ((pagination['mode'] == 'cursor') != (itemsProperty != null)) {
        throw const FormatException(
          'Select an items property for cursor pagination only.',
        );
      }
    } else {
      pagination = null;
    }
    final rawResponse = (selected['responses'] as Map)[status];
    final response = rawResponse is Map<String, dynamic>
        ? resolver.componentObject(rawResponse, 'responses')
        : null;
    final content = response?['content'];
    if (content is! Map || content.length > 64) {
      throw const FormatException(
        'The selected response content is unavailable.',
      );
    }
    final mediaMatches = content.entries.where(
      (entry) => _parseMediaType(entry.key)?.type == normalized.type,
    );
    final selectedMedia = mediaMatches.length == 1
        ? mediaMatches.single.value
        : null;
    final rawSchema = selectedMedia is Map ? selectedMedia['schema'] : null;
    final schema = rawSchema is Map<String, dynamic>
        ? resolveSchema(rawSchema)
        : null;
    if (schema == null) {
      throw const FormatException(
        'The selected response schema is unavailable or ambiguous.',
      );
    }
    String? nullContinuationProperty;
    if (itemsProperty != null && pagination != null) {
      final binding = pagination['continuation'];
      if (binding is! Map ||
          binding['response_status'] != status ||
          binding['media_type'] != normalized.type ||
          !isSafeApiPropertyName(itemsProperty) ||
          itemsProperty == binding['property']) {
        throw const FormatException(
          'Select the declared cursor response and a distinct safe items property.',
        );
      }
      final projection = _SchemaShapeProjection(resolver)
          .observe(normalized.type, selectedMedia as Map);
      final continuation = _continuationPropertyEvidence(
        projection,
        binding['property'],
      );
      if (continuation['status'] != 'observed' ||
          continuation['declared_required'] != true ||
          !(sameProjectValue(continuation['types'], ['string']) ||
              sameProjectValue(continuation['types'], ['null', 'string']))) {
        throw const FormatException(
          'Cursor fixtures require a declared required string continuation.',
        );
      }
      if (nullContinuation) {
        if (continuation['nullable_by_type'] != true) {
          throw const FormatException(
            'A null continuation requires a declared nullable string property.',
          );
        }
        final properties = schema['properties'];
        final declaration = properties is Map
            ? properties[binding['property']]
            : null;
        final property = declaration is Map<String, dynamic>
            ? resolveSchema(declaration)
            : null;
        if (property == null ||
            (property.containsKey('enum') &&
                (property['enum'] is! List ||
                    !(property['enum'] as List).contains(null)))) {
          throw const FormatException(
            'The selected continuation schema must permit null.',
          );
        }
        nullContinuationProperty = binding['property'] as String;
      }
      pagination = {
        ...pagination,
        'continuation_evidence': continuation,
        'continuation_value': nullContinuationProperty == null
            ? 'synthetic'
            : 'null',
        'items_property': itemsProperty,
      };
    }
    return (
      schema: schema,
      resolveSchema: resolveSchema,
      pagination: pagination,
      nullContinuationProperty: nullContinuationProperty,
      service: contract.service,
      source: {
        'format': 'openapi',
        'path': captured.path,
        'sha256': captured.sha256,
        if (contract.source != null) 'original_source': contract.source,
        'operation': operation,
        'response_status': status,
        'media_type': normalized.type,
      },
    );
  }

  /// Renders a synthetic form from a write request in one exact OpenAPI capture.
  ({String content, Map<String, Object?> source}) formPreview(
    String id, {
    required String operation,
    required bool useMaterialUi,
  }) {
    if (!isFixtureOperationId(operation)) {
      throw const FormatException('Select a safe stored operation ID.');
    }
    final captured = capture(id);
    final contract = _validatedOpenApi(captured.document);
    return (
      content: contract.service.renderFormPreview(
        operation,
        useMaterialUi: useMaterialUi,
      ),
      source: {
        'format': 'openapi',
        'path': captured.path,
        'sha256': captured.sha256,
        if (contract.source != null) 'original_source': contract.source,
        'operation': operation,
        'media_type': 'application/json',
      },
    );
  }

  Map<String, Object?> example(String id) {
    final document = _readDocument(id);
    if (document['devkit_kind'] != JsonExampleInventory.storageKind) {
      throw const FormatException('Select a stored JSON example inventory.');
    }
    return JsonExampleInventory.replay(document);
  }

  /// Lists operations with effective parameter descriptors and diagnostics.
  ///
  /// Descriptors report the name, location, and requiredness of each parameter,
  /// sorted by location and name. Diagnostics use fixed codes and zero-based
  /// indexes into the original parameter arrays.
  List<Map<String, Object?>> operations(String id) {
    return operationInventory(id).operations;
  }

  ({List<Map<String, Object?>> operations, Map<String, Object?> metadata})
  operationInventory(String id) {
    final document = _readDocument(id);
    if (document['devkit_kind'] == ManualApiInventory.storageKind) {
      final report = ManualApiInventory.replay(document);
      return (
        operations: report['operations'] as List<Map<String, Object?>>,
        metadata: {
          'source': report['source'],
          'authority': report['authority'],
          'schema_validation': report['schema_validation'],
        },
      );
    }
    if (document['devkit_kind'] == PostmanRequestInventory.storageKind) {
      final report = PostmanRequestInventory.replay(document);
      return (
        operations: report['requests'] as List<Map<String, Object?>>,
        metadata: {'source': report['source']},
      );
    }
    if (document['devkit_kind'] == SwaggerOperationInventory.storageKind) {
      final report = SwaggerOperationInventory.replay(document);
      return (
        operations: report['operations'] as List<Map<String, Object?>>,
        metadata: {
          'source': report['source'],
          if (report.containsKey('api_version'))
            'api_version': report['api_version'],
        },
      );
    }
    final contract = _validatedOpenApi(document);
    return (
      operations: describeContractParameters(
        contract.document,
        contract.operations,
      ),
      metadata: {
        if (contract.source != null) 'source': contract.source,
        'api_version': describeDeclaredApiVersion(contract.document),
      },
    );
  }

  /// Compares catalog records of the same supported format.
  ///
  /// OpenAPI comparison uses exact method and path pairs. Operation parameters
  /// override inherited parameters with the same name
  /// and location when their identities can be established locally.
  /// Map key ordering is ignored. Array ordering, references, and extension
  /// values are structural input. Only document-local JSON pointers are
  /// resolved. External, scoped, and dynamic references require human review.
  Map<String, Object?> diff(String before, String after) {
    final previous = capture(before);
    final current = before == after ? previous : capture(after);
    return {
      ..._compare(before, after, previous.document, current.document),
      'before_record': {'path': previous.path, 'sha256': previous.sha256},
      'after_record': {'path': current.path, 'sha256': current.sha256},
    };
  }

  Map<String, Object?> _compare(
    String before,
    String after,
    Map<String, dynamic> beforeDocument,
    Map<String, dynamic> afterDocument,
  ) {
    final beforePostman =
        beforeDocument['devkit_kind'] == PostmanRequestInventory.storageKind;
    final afterPostman =
        afterDocument['devkit_kind'] == PostmanRequestInventory.storageKind;
    final beforeSwagger =
        beforeDocument['devkit_kind'] == SwaggerOperationInventory.storageKind;
    final afterSwagger =
        afterDocument['devkit_kind'] == SwaggerOperationInventory.storageKind;
    final beforeManual =
        beforeDocument['devkit_kind'] == ManualApiInventory.storageKind;
    final afterManual =
        afterDocument['devkit_kind'] == ManualApiInventory.storageKind;
    if (beforeSwagger != afterSwagger ||
        beforePostman != afterPostman ||
        beforeManual != afterManual) {
      throw const FormatException(
        'Compare two contracts of the same supported format.',
      );
    }
    if (beforeManual) {
      return ManualApiInventory.compare(
        before,
        after,
        beforeDocument,
        afterDocument,
      );
    }
    if (beforePostman) {
      return PostmanRequestInventory.compare(
        before,
        after,
        beforeDocument,
        afterDocument,
      );
    }
    if (beforeSwagger) {
      return _compareSwaggerInventories(
        before,
        after,
        beforeDocument,
        afterDocument,
      );
    }
    final previous = _validatedOpenApi(beforeDocument);
    final current = _validatedOpenApi(afterDocument);
    final previousOperations = _snapshot(previous);
    final currentOperations = _snapshot(current);
    final keys =
        {...previousOperations.keys, ...currentOperations.keys}.toList()
          ..sort((a, b) {
            final difference = a.path.compareTo(b.path);
            return difference != 0 ? difference : a.method.compareTo(b.method);
          });

    final added = <Map<String, Object?>>[];
    final removed = <Map<String, Object?>>[];
    final changed = <Map<String, Object?>>[];
    final unresolved = <Map<String, Object?>>[];
    final payloadCandidates = <_OperationComparison>[];
    final securityCandidates = <_OperationComparison>[];
    final parameterCandidates = <_OperationComparison>[];
    var unchanged = 0;
    for (final key in keys) {
      final old = previousOperations[key];
      final next = currentOperations[key];
      final oldUnresolved = old?.unresolvedReferences ?? 0;
      final nextUnresolved = next?.unresolvedReferences ?? 0;
      if (oldUnresolved != 0 || nextUnresolved != 0) {
        unresolved.add({
          'method': key.method,
          'path': key.path,
          'before': oldUnresolved,
          'after': nextUnresolved,
        });
      }
      if (old == null) {
        added.add(next!.summary);
      } else if (next == null) {
        removed.add(old.summary);
      } else {
        final fields = _changedKeys(old.structure, next.structure);
        if (fields.isEmpty) {
          unchanged++;
        } else {
          final oldStatuses = old.summary['responses'] as List<String>;
          final nextStatuses = next.summary['responses'] as List<String>;
          final result = <String, Object?>{
            'method': key.method,
            'path': key.path,
            'before': old.summary,
            'after': next.summary,
            'changed_fields': fields,
            'added_statuses': [
              for (final code in nextStatuses)
                if (!oldStatuses.contains(code)) code,
            ],
            'removed_statuses': [
              for (final code in oldStatuses)
                if (!nextStatuses.contains(code)) code,
            ],
            'potential_breaking': fields.any(
              (field) => !_metadataFields.contains(field),
            ),
          };
          changed.add(result);
          final candidate = (
            before: old.summary,
            after: next.summary,
            result: result,
          );
          if (fields.any(_payloadFields.contains)) {
            payloadCandidates.add(candidate);
          }
          if (fields.any(_securityFields.contains) ||
              fields.contains('referenced_definitions')) {
            securityCandidates.add(candidate);
          }
          if (fields.any(_parameterFields.contains) ||
              (fields.contains('operation.responses') &&
                  (old.structure.containsKey(
                        'operation.$_openApiPaginationKey',
                      ) ||
                      next.structure.containsKey(
                        'operation.$_openApiPaginationKey',
                      )))) {
            parameterCandidates.add(candidate);
          }
        }
      }
    }

    final previousParameters = describeContractParameters(
      previous.document,
      [for (final candidate in parameterCandidates) candidate.before],
      includeSchemas: true,
      includePagination: true,
    );
    final currentParameters = describeContractParameters(
      current.document,
      [for (final candidate in parameterCandidates) candidate.after],
      includeSchemas: true,
      includePagination: true,
    );
    final payloadInputs = {
      ...payloadCandidates,
      for (final (index, candidate) in parameterCandidates.indexed)
        if ((_paginationFrom(previousParameters[index])?['continuation'] !=
                null) ||
            (_paginationFrom(currentParameters[index])?['continuation'] !=
                null))
          candidate,
    }.toList();
    final payloadIndex = {
      for (final (index, candidate) in payloadInputs.indexed) candidate: index,
    };
    final previousPayloads = describeOpenApiPayloadDeclarations(
      previous.document,
      [for (final candidate in payloadInputs) candidate.before],
    );
    final currentPayloads = describeOpenApiPayloadDeclarations(
      current.document,
      [for (final candidate in payloadInputs) candidate.after],
    );
    for (final candidate in payloadCandidates) {
      final index = payloadIndex[candidate]!;
      final comparison = _compareOpenApiPayloads(
        previousPayloads[index],
        currentPayloads[index],
      );
      if (comparison != null) {
        candidate.result['payload_declaration_changes'] = comparison;
      }
    }
    final previousSecurity = describeOpenApiSecurity(previous.document, [
      for (final candidate in securityCandidates) candidate.before,
    ]);
    final currentSecurity = describeOpenApiSecurity(current.document, [
      for (final candidate in securityCandidates) candidate.after,
    ]);
    for (final (index, candidate) in securityCandidates.indexed) {
      final fields = candidate.result['changed_fields'] as List<String>;
      final comparison = _compareOpenApiSecurity(
        previousSecurity[index],
        currentSecurity[index],
        includeEquivalent: fields.any(_securityFields.contains),
      );
      if (comparison != null) {
        candidate.result['security_declaration_changes'] = comparison;
      }
    }
    for (final (index, candidate) in parameterCandidates.indexed) {
      final comparison = _compareParameterDeclarations(
        previousParameters[index],
        currentParameters[index],
      );
      if (comparison != null) {
        candidate.result['parameter_declaration_changes'] = comparison;
      }
      var beforePagination = _paginationFrom(previousParameters[index]);
      var afterPagination = _paginationFrom(currentParameters[index]);
      final payload = payloadIndex[candidate];
      if (payload != null && beforePagination != null) {
        beforePagination = observeOpenApiPaginationResponse(
          beforePagination,
          previousPayloads[payload].schemas,
        );
      }
      if (payload != null && afterPagination != null) {
        afterPagination = observeOpenApiPaginationResponse(
          afterPagination,
          currentPayloads[payload].schemas,
        );
      }
      final pagination = _comparePagination(beforePagination, afterPagination);
      if (pagination != null) {
        candidate.result['pagination_declaration_changes'] = pagination;
      }
    }

    final metadata = [
      for (final key in ['info', 'openapi'])
        if (_canonical(previous.document[key]) !=
            _canonical(current.document[key]))
          key,
    ];
    final potentialBreaking =
        metadata.contains('openapi') ||
        removed.isNotEmpty ||
        changed.any((operation) => operation['potential_breaking'] == true);
    return {
      'before': before,
      'after': after,
      if (previous.source != null) 'before_source': previous.source,
      if (current.source != null) 'after_source': current.source,
      'api_version_comparison': _compareApiVersions(
        describeDeclaredApiVersion(previous.document),
        describeDeclaredApiVersion(current.document),
      ),
      'added': added,
      'removed': removed,
      'changed': changed,
      'unchanged': unchanged,
      'metadata_changes': metadata,
      'unresolved_references': unresolved,
      'potential_breaking': potentialBreaking,
      'review_required': potentialBreaking || unresolved.isNotEmpty,
    };
  }

  _StoredContract _load(String id) => _validatedOpenApi(_readDocument(id));

  _StoredContract _validatedOpenApi(Map<String, dynamic> document) {
    if (document['devkit_kind'] == ManualApiInventory.storageKind) {
      throw const FormatException(
        'Manual API catalog records provide operation declarations only.',
      );
    }
    if (document['devkit_kind'] == JsonExampleInventory.storageKind) {
      throw const FormatException(
        'JSON examples provide structural observation only.',
      );
    }
    if (document['devkit_kind'] == PostmanRequestInventory.storageKind) {
      throw const FormatException(
        'Postman catalog records support request inventory only.',
      );
    }
    if (document['devkit_kind'] == SwaggerOperationInventory.storageKind) {
      throw const FormatException(
        'Swagger 2 catalog records support operation inventory only.',
      );
    }
    final captured = document['devkit_kind'] == OpenApiCatalogRecord.storageKind
        ? OpenApiCatalogRecord.replay(document)
        : null;
    final normalized = captured?.document ?? document;
    final service = ContractService(normalized);
    return _StoredContract(
      normalized,
      service,
      service.operations(),
      captured?.source,
    );
  }

  Map<String, dynamic> _readDocument(String id) => capture(id).document;

  /// Captures the exact stored bytes and decodes them as a catalog record.
  ({Map<String, dynamic> document, String path, String sha256}) capture(
    String id,
  ) {
    final relative = pathFor(id);
    final path = _project.resolve(relative);
    if (FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw FormatException('Unknown imported contract: $id.');
    }
    final invalid = FormatException(
      'Imported contract $id must be a bounded JSON object.',
    );
    final snapshot = readSnapshotRecord(_project, relative, (bytes) {
      final Object? decoded = jsonDecode(
        utf8.decode(bytes),
        reviver: (_, value) {
          if (value is num && !value.isFinite) throw invalid;
          return value;
        },
      );
      if (decoded is! Map<String, dynamic>) throw invalid;
      return decoded;
    }, invalid);
    return (document: snapshot.record, path: relative, sha256: snapshot.sha256);
  }
}

/// Attaches effective parameter evidence to already validated operations.
List<Map<String, Object?>> describeContractParameters(
  Map<String, dynamic> document,
  List<Map<String, Object?>> summaries, {
  bool swagger2 = false,
  bool includeSchemas = false,
  bool includePagination = false,
}) {
  final paths = document['paths'] as Map<String, dynamic>;
  final resolver = _FragmentResolver(document, swagger2: swagger2);
  final shapes = includeSchemas ? _SchemaShapeProjection(resolver) : null;
  return [
    for (final summary in summaries)
      {
        ...summary,
        ..._parameterSummary(
          summary,
          paths,
          resolver,
          shapes,
          includePagination: includePagination,
        ),
      },
  ];
}

/// Reports reference identities observed in draft request and response declarations.
List<Map<String, Object?>> describeDraftReferences(
  Map<String, dynamic> document,
  List<Map<String, Object?>> summaries,
) {
  final paths = document['paths'] as Map<String, dynamic>;
  final resolver = _FragmentResolver(document);
  var remaining = 20000;
  final results = <Map<String, Object?>>[];
  for (final summary in summaries) {
    if (remaining == 0) {
      results.add({
        'status': 'partial',
        'local_targets': 0,
        'unresolved_references': 0,
        'limit_reached': true,
      });
      continue;
    }
    final (path, operation) = resolver.operationObjects(paths, summary);
    final declared = resolver.parameters(operation['parameters']);
    final inherited = resolver.inheritedParameters(
      resolver.parameters(path['parameters']),
      declared,
    );
    final evidence = resolver.collect(
      {
        'parameters': [
          for (final entry in [...inherited, ...declared]) entry.raw,
        ],
        'requestBody': operation['requestBody'],
        'responses': operation['responses'],
      },
      nodeLimit: remaining < 2048 ? remaining : 2048,
      draft: true,
    );
    remaining -= evidence.visited;
    results.add({
      'status': evidence.limitReached || evidence.unresolved != 0
          ? 'partial'
          : 'observed',
      'local_targets': evidence.targets.length,
      'unresolved_references': evidence.unresolved,
      'limit_reached': evidence.limitReached,
    });
  }
  return results;
}

typedef _OperationKey = ({String method, String path});
typedef _ParameterKey = ({String name, String location});

final class _ParameterEntry {
  const _ParameterEntry(
    this.raw, {
    this.key,
    this.required,
    this.diagnostic,
    this.resolved,
  });

  final Object? raw;
  final _ParameterKey? key;
  final Object? required;
  final String? diagnostic;
  final Map<String, dynamic>? resolved;
}

final class _StoredContract {
  const _StoredContract(
    this.document,
    this.service,
    this.operations,
    this.source,
  );

  final Map<String, dynamic> document;
  final ContractService service;
  final List<Map<String, Object?>> operations;
  final Map<String, Object?>? source;
}

final class _OperationSnapshot {
  const _OperationSnapshot(
    this.summary,
    this.structure,
    this.unresolvedReferences,
  );

  final Map<String, Object?> summary;
  final Map<String, String> structure;
  final int unresolvedReferences;
}

typedef _OperationComparison = ({
  Map<String, Object?> before,
  Map<String, Object?> after,
  Map<String, Object?> result,
});

const _metadataFields = {
  'operation.summary',
  'operation.description',
  'operation.tags',
  'operation.externalDocs',
  'operation.deprecated',
  'path_item.summary',
  'path_item.description',
};

const _payloadFields = {
  'operation.requestBody',
  'operation.responses',
  'referenced_definitions',
};

const _securityFields = {
  'operation.security',
  'effective_security',
  'security_schemes',
};

const _parameterFields = {
  'operation.parameters',
  'path_item.parameters',
  'referenced_definitions',
  'operation.$_openApiPaginationKey',
};

const _methods = {
  'get',
  'put',
  'post',
  'delete',
  'options',
  'head',
  'patch',
  'trace',
};

final _unsafeParameterName = RegExp(
  r'[\x00-\x20\x7F-\x9F\u2028-\u202E\u2066-\u2069=]|://',
);
final _errorResponseStatus = RegExp(r'^[45][0-9]{2}(?![\s\S])');
final _successResponseStatus = RegExp(r'^2[0-9]{2}(?![\s\S])');

Map<String, Object?>? _compareParameterDeclarations(
  Map<String, Object?> before,
  Map<String, Object?> after,
) {
  final previous = before['parameters'] as List<Map<String, Object?>>;
  final current = after['parameters'] as List<Map<String, Object?>>;
  final beforeDiagnostics = (before['parameter_diagnostics'] as List).length;
  final afterDiagnostics = (after['parameter_diagnostics'] as List).length;
  const limit = 128;
  if (previous.length > limit ||
      current.length > limit ||
      beforeDiagnostics != 0 ||
      afterDiagnostics != 0) {
    return {
      'status': 'partial',
      'before_diagnostic_count': beforeDiagnostics,
      'after_diagnostic_count': afterDiagnostics,
      'limit_reached': previous.length > limit || current.length > limit,
      'schema_compatibility': 'unverified',
    };
  }
  Map<_ParameterKey, bool> requiredByIdentity(
    List<Map<String, Object?>> parameters,
  ) => {
    for (final parameter in parameters)
      (name: parameter['name'] as String, location: parameter['in'] as String):
          parameter['required'] as bool,
  };
  final old = requiredByIdentity(previous);
  final next = requiredByIdentity(current);
  final keys = {...old.keys, ...next.keys}.toList()
    ..sort((a, b) {
      final location = a.location.compareTo(b.location);
      return location == 0 ? a.name.compareTo(b.name) : location;
    });
  final changes = [
    for (final key in keys)
      if (old[key] != next[key])
        {
          'name': key.name,
          'in': key.location,
          'before_required': old[key],
          'after_required': next[key],
        },
  ];
  final schemas = _compareParameterSchemas(
    before['parameter_schema_evidence'] as Map,
    after['parameter_schema_evidence'] as Map,
  );
  if (changes.isEmpty && schemas == null) return null;
  final review = [
    for (final change in changes)
      if (change['after_required'] == true && change['before_required'] != true)
        {
          'code': 'request_parameter_requirement_added',
          'name': change['name'],
          'in': change['in'],
        },
  ];
  return {
    'status': 'observed',
    'changes': changes,
    if (schemas != null) 'schema_declarations': schemas,
    if (review.isNotEmpty) 'review_findings': review,
    'schema_compatibility': 'unverified',
  };
}

Map<String, Object?>? _compareParameterSchemas(Map before, Map after) {
  if ((before['diagnostics'] as List).contains('schema_observation_limit') ||
      (after['diagnostics'] as List).contains('schema_observation_limit')) {
    return {'status': 'partial', 'diagnostic': 'schema_observation_limit'};
  }
  Map<_ParameterKey, Map<String, Object?>> declarations(Map evidence) => {
    for (final entry in evidence['entries'] as List<Map<String, Object?>>)
      (name: entry['name'] as String, location: entry['in'] as String): entry,
  };
  final previous = declarations(before);
  final current = declarations(after);
  final changes = <Map<String, Object?>>[];
  final unresolved = <Map<String, Object?>>[];
  final review = <Map<String, Object?>>[];
  const fields = ['types', 'nullable_by_type', 'media_type'];
  for (final entry in previous.entries) {
    final key = entry.key;
    final old = entry.value;
    final next = current[key];
    if (next == null) continue;
    final beforeStatus = old['status'];
    final afterStatus = next['status'];
    if (beforeStatus == 'not_declared' && afterStatus == 'not_declared') {
      continue;
    }
    final identity = {'name': key.name, 'in': key.location};
    if (beforeStatus != 'observed' || afterStatus != 'observed') {
      unresolved.add({
        ...identity,
        'before_status': beforeStatus,
        'after_status': afterStatus,
      });
      continue;
    }
    final changed = [
      for (final field in fields)
        if (!sameProjectValue(old[field], next[field])) field,
    ];
    if (changed.isNotEmpty) {
      changes.add({
        ...identity,
        'changed_fields': changed,
        'before': {for (final field in changed) field: old[field]},
        'after': {for (final field in changed) field: next[field]},
      });
      final removed = _openApiDeclaredTypes(old)
          .difference(_openApiDeclaredTypes(next));
      if (removed.isNotEmpty) {
        review.add({
          ...identity,
          'code': 'request_parameter_declared_types_removed',
          'types': removed.toList()..sort(),
        });
      }
      if (changed.contains('media_type')) {
        review.add({
          ...identity,
          'code': 'request_parameter_declared_media_changed',
          'before': old['media_type'],
          'after': next['media_type'],
        });
      }
    }
  }
  if (changes.isEmpty && unresolved.isEmpty) return null;
  return {
    'status': unresolved.isEmpty ? 'observed' : 'partial',
    'changes': changes,
    'unresolved': unresolved,
    if (review.isNotEmpty) 'review_findings': review,
  };
}

Map<String, Object?> _parameterSummary(
  Map<String, Object?> summary,
  Map<String, dynamic> paths,
  _FragmentResolver resolver,
  _SchemaShapeProjection? shapes, {
  required bool includePagination,
}) {
  final (path, operation) = resolver.operationObjects(paths, summary);
  final inherited = resolver.parameters(path['parameters']);
  final declared = resolver.parameters(operation['parameters']);
  final diagnostics = <Map<String, Object?>>[];
  final described = <_ParameterEntry>{};

  void describe(
    String scope,
    Map<String, dynamic> owner,
    List<_ParameterEntry> entries,
  ) {
    if (owner.containsKey('parameters') && owner['parameters'] is! List) {
      diagnostics.add({'code': 'malformed_parameters', 'scope': scope});
    }
    final seen = <_ParameterKey, _ParameterEntry>{};
    for (final (index, entry) in entries.indexed) {
      final key = entry.key;
      var issue = entry.diagnostic;
      if (key != null) {
        final first = seen.putIfAbsent(key, () => entry);
        if (!identical(first, entry)) {
          described.remove(first);
          issue = 'duplicate_parameter';
        } else if (_unsafeParameterName.hasMatch(key.name) ||
            secretFindings(key.name, 'parameter.name').isNotEmpty) {
          issue = 'unsafe_parameter_name';
        } else if (entry.required is! bool ||
            (key.location == 'path' && entry.required != true)) {
          issue = 'malformed_parameter';
        } else {
          described.add(entry);
        }
      }
      if (issue != null) {
        diagnostics.add({'code': issue, 'scope': scope, 'index': index});
      }
    }
  }

  describe('path_item', path, inherited);
  describe('operation', operation, declared);
  final effective =
      [
        ...resolver.inheritedParameters(inherited, declared),
        ...declared,
      ].where(described.contains).toList()..sort((a, b) {
        final left = a.key!;
        final right = b.key!;
        final location = left.location.compareTo(right.location);
        return location == 0 ? left.name.compareTo(right.name) : location;
      });
  return {
    'parameters': effective.map((entry) {
      final key = entry.key!;
      return {
        'name': key.name,
        'in': key.location,
        'required': entry.required == true,
      };
    }).toList(),
    'parameter_diagnostics': diagnostics,
    if (includePagination && operation.containsKey(_openApiPaginationKey))
      'pagination_evidence': _describePagination(
        operation[_openApiPaginationKey],
        effective,
        incompleteParameters: diagnostics.isNotEmpty,
      ),
    if (shapes != null)
      'parameter_schema_evidence': _parameterSchemas(
        effective,
        shapes,
        incompleteParameters: diagnostics.isNotEmpty,
      ),
  };
}

Map<String, Object?> _parameterSchemas(
  List<_ParameterEntry> effective,
  _SchemaShapeProjection shapes, {
  required bool incompleteParameters,
}) {
  final entries = <Map<String, Object?>>[];
  var limitReached = false;
  for (final parameter in effective) {
    final schema = shapes.observeParameter(parameter.resolved!);
    if (schema == null) {
      limitReached = true;
      break;
    }
    entries.add({
      'name': parameter.key!.name,
      'in': parameter.key!.location,
      ...schema,
    });
  }
  return {
    'status':
        incompleteParameters ||
            limitReached ||
            entries.any((entry) => entry['status'] == 'partial')
        ? 'partial'
        : 'observed',
    'entries': entries,
    'diagnostics': [
      if (incompleteParameters) 'incomplete_parameter_inventory',
      if (limitReached) 'schema_observation_limit',
    ],
  };
}

Map<_OperationKey, _OperationSnapshot> _snapshot(_StoredContract contract) {
  final paths = contract.document['paths'] as Map<String, dynamic>;
  final resolver = _FragmentResolver(contract.document);
  return {
    for (final summary in contract.operations)
      (method: summary['method'] as String, path: summary['path'] as String):
          _snapshotOperation(summary, paths, resolver),
  };
}

_OperationSnapshot _snapshotOperation(
  Map<String, Object?> summary,
  Map<String, dynamic> paths,
  _FragmentResolver resolver,
) {
  final (path, operation) = resolver.operationObjects(paths, summary);
  final security = operation.containsKey('security')
      ? operation['security']
      : resolver.document['security'];
  final schemes = resolver.securitySchemes(security);
  final servers = operation.containsKey('servers')
      ? operation['servers']
      : path['servers'] ?? resolver.document['servers'];
  final values = <String, Object?>{
    for (final entry in operation.entries)
      'operation.${entry.key}': entry.value,
    for (final entry in path.entries)
      if (!_methods.contains(entry.key)) 'path_item.${entry.key}': entry.value,
    'effective_security': security,
    'effective_servers': servers,
    'security_schemes': schemes,
  };
  final pathParameters = path['parameters'];
  if (pathParameters is List<Object?>) {
    final operationParameters = operation['parameters'];
    final inherited =
        pathParameters.isEmpty ||
            operationParameters is! List ||
            operationParameters.isEmpty
        ? pathParameters
        : resolver
              .inheritedParameters(
                resolver.parameters(pathParameters),
                resolver.parameters(operationParameters),
              )
              .map((entry) => entry.raw)
              .toList();
    if (inherited.isEmpty) {
      values.remove('path_item.parameters');
    } else {
      values['path_item.parameters'] = inherited;
    }
  }
  final refs = resolver.collect(values);
  return _OperationSnapshot(summary, {
    for (final entry in values.entries) entry.key: _canonical(entry.value),
    'referenced_definitions': _canonical(refs.targets),
  }, refs.unresolved + schemes.values.where((scheme) => scheme == null).length);
}

List<String> _changedKeys(
  Map<String, String> before,
  Map<String, String> after,
) => {
  ...before.keys,
  ...after.keys,
}.where((key) => before[key] != after[key]).toList()..sort();

String _canonical(Object? value) => jsonEncode(_ordered(value));

Object? _ordered(Object? value) {
  if (value is Map<String, dynamic>) {
    return {
      for (final key in value.keys.toList()..sort()) key: _ordered(value[key]),
    };
  }
  if (value is List) return value.map(_ordered).toList();
  return value;
}

final class _FragmentResolver {
  const _FragmentResolver(this.document, {this.swagger2 = false});

  final Map<String, dynamic> document;
  final bool swagger2;

  (Map<String, dynamic>, Map<String, dynamic>) operationObjects(
    Map<String, dynamic> paths,
    Map<String, Object?> summary,
  ) {
    // The service already validates Path Item references during inventory.
    var route = paths[summary['path']] as Map<String, dynamic>;
    while (route.containsKey(r'$ref')) {
      route = _target(route[r'$ref'] as String)!.value as Map<String, dynamic>;
    }
    final method = (summary['method'] as String).toLowerCase();
    return (route, route[method] as Map<String, dynamic>);
  }

  List<_ParameterEntry> parameters(Object? input) => input is List
      ? [for (final parameter in input) _resolveParameter(parameter)]
      : const [];

  List<_ParameterEntry> inheritedParameters(
    List<_ParameterEntry> pathParameters,
    List<_ParameterEntry> operationParameters,
  ) {
    if (pathParameters.isEmpty || operationParameters.isEmpty) {
      return pathParameters;
    }
    final overriding = operationParameters
        .map((entry) => entry.key)
        .whereType<_ParameterKey>()
        .toSet();
    if (overriding.isEmpty) return pathParameters;
    return [
      for (final parameter in pathParameters)
        if (!overriding.contains(parameter.key)) parameter,
    ];
  }

  _ParameterEntry _resolveParameter(Object? parameter) {
    var value = parameter;
    final visited = <String>{};
    while (value is Map<String, dynamic>) {
      if (value[r'$id'] is String ||
          value[r'$dynamicRef'] is String ||
          value[r'$recursiveRef'] is String) {
        return _ParameterEntry(parameter, diagnostic: 'unresolved_reference');
      }
      if (!value.containsKey(r'$ref')) {
        final name = value['name'];
        final location = value['in'];
        final locations = swagger2
            ? const {'path', 'query', 'header', 'body', 'formData'}
            : const {'path', 'query', 'header', 'cookie'};
        if (name is String &&
            name.isNotEmpty &&
            location is String &&
            locations.contains(location)) {
          return _ParameterEntry(
            parameter,
            key: (name: name, location: location),
            required: value.containsKey('required') ? value['required'] : false,
            resolved: value,
          );
        }
        break;
      }
      final reference = value[r'$ref'];
      if (reference is! String) break;
      if (swagger2) {
        final tokens = localJsonPointerTokens(reference);
        if (tokens == null ||
            tokens.length != 2 ||
            tokens.first != 'parameters' ||
            visited.length >= 32) {
          return _ParameterEntry(parameter, diagnostic: 'unresolved_reference');
        }
      }
      final target = _target(reference);
      if (target == null || !visited.add(target.pointer)) {
        return _ParameterEntry(parameter, diagnostic: 'unresolved_reference');
      }
      value = target.value;
    }
    return _ParameterEntry(parameter, diagnostic: 'malformed_parameter');
  }

  Map<String, Object?> securitySchemes(Object? requirements) {
    if (requirements is! List) return {};
    final components = document['components'];
    final schemes = components is Map ? components['securitySchemes'] : null;
    return {
      for (final requirement in requirements.whereType<Map<String, dynamic>>())
        for (final name in requirement.keys)
          name: schemes is Map ? schemes[name] : null,
    };
  }

  ({
    Map<String, Object?> targets,
    int unresolved,
    int visited,
    bool limitReached,
  })
  collect(Map<String, Object?> values, {int? nodeLimit, bool draft = false}) {
    final pending = <({Object? value, bool unknownScope, bool namedEntries})>[];
    final targets = <String, Object?>{};
    final accessed = <({String keyword, String value, bool unknownScope})>{};
    var unresolved = 0;
    var visited = 0;
    var limitReached = false;
    bool enqueue(Object? value, bool scope, {bool namedEntries = false}) {
      if (nodeLimit != null && visited + pending.length >= nodeLimit) {
        limitReached = true;
        return false;
      }
      pending.add((
        value: value,
        unknownScope: scope,
        namedEntries: namedEntries,
      ));
      return true;
    }

    enqueue(values, false);
    while (pending.isNotEmpty) {
      final item = pending.removeLast();
      visited++;
      final current = item.value;
      if (current is List) {
        for (final value in current) {
          if (!enqueue(value, item.unknownScope)) break;
        }
      }
      if (current is! Map<String, dynamic>) continue;
      final unknownScope =
          item.unknownScope ||
          (!item.namedEntries && current[r'$id'] is String);
      for (final entry in current.entries) {
        if (draft &&
            !item.namedEntries &&
            (_draftLiteralFields.contains(entry.key) ||
                entry.key.startsWith('x-'))) {
          continue;
        }
        if (!enqueue(
          entry.value,
          unknownScope,
          namedEntries:
              draft &&
              !item.namedEntries &&
              _draftNamedMaps.contains(entry.key),
        )) {
          break;
        }
      }
      if (item.namedEntries) continue;
      for (final keyword in const [r'$ref', r'$dynamicRef', r'$recursiveRef']) {
        final reference = current[keyword];
        if (reference is! String || (draft && reference.length > 4096)) {
          if (draft && current.containsKey(keyword)) unresolved++;
          continue;
        }
        if (!accessed.add((
          keyword: keyword,
          value: reference,
          unknownScope: unknownScope,
        ))) {
          continue;
        }
        final target = keyword == r'$ref' && !unknownScope
            ? _target(reference)
            : null;
        if (target == null) {
          unresolved++;
        } else if (!targets.containsKey(target.pointer)) {
          targets[target.pointer] = target.value;
          enqueue(target.value, false);
        }
      }
    }
    return (
      targets: targets,
      unresolved: unresolved,
      visited: visited,
      limitReached: limitReached,
    );
  }

  Map<String, dynamic>? componentObject(
    Map<String, dynamic> value,
    String section,
  ) {
    final resolved = componentValue(value, section);
    return resolved is Map<String, dynamic> ? resolved : null;
  }

  Object? componentValue(Map<String, dynamic> value, String section) {
    var owner = value;
    final visited = <String>{};
    while (true) {
      if (owner.containsKey(r'$id') ||
          owner.containsKey(r'$dynamicRef') ||
          owner.containsKey(r'$recursiveRef')) {
        return null;
      }
      if (!owner.containsKey(r'$ref')) return owner;
      if (section == 'schemas' &&
          owner.keys.any((key) => !_schemaReferenceFields.contains(key))) {
        return null;
      }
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
      final target = _target(reference);
      if (target == null || !visited.add(target.pointer)) {
        return null;
      }
      final next = target.value;
      if (next is bool && section == 'schemas') return next;
      if (next is! Map<String, dynamic>) return null;
      owner = next;
    }
  }

  ({String pointer, Object? value})? _target(String reference) {
    final tokens = localJsonPointerTokens(reference);
    if (tokens == null) return null;
    Object? target = document;
    for (final key in tokens) {
      if (target is Map<String, dynamic> && target.containsKey(key)) {
        target = target[key];
      } else if (target is List &&
          RegExp(r'^(?:0|[1-9][0-9]*)$').hasMatch(key)) {
        final index = int.tryParse(key);
        if (index == null || index >= target.length) return null;
        target = target[index];
      } else {
        return null;
      }
    }
    final pointer = tokens
        .map((key) => key.replaceAll('~', '~0').replaceAll('/', '~1'))
        .join('/');
    return (pointer: '/$pointer', value: target);
  }
}

const _draftLiteralFields = {
  'const',
  'default',
  'description',
  'enum',
  'example',
  'examples',
  'externalDocs',
  'summary',
};
const _draftNamedMaps = {
  'content',
  'dependentSchemas',
  'definitions',
  r'$defs',
  'headers',
  'patternProperties',
  'properties',
  'responses',
};
