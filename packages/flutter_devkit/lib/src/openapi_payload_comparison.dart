part of 'contract_catalog.dart';

Map<String, Object?>? _compareOpenApiPayloads(
  OpenApiPayloadEvidence before,
  OpenApiPayloadEvidence after,
) {
  final changes = <Map<String, Object?>>[];
  final gaps = <Map<String, Object?>>[];
  final propertyChanges = <Map<String, Object?>>[];
  final propertyGaps = <Map<String, Object?>>[];
  final priorBody =
      _openApiContentAt(before, null).schemas['body_requiredness'] as Map;
  final nextBody =
      _openApiContentAt(after, null).schemas['body_requiredness'] as Map;
  final bodyChanged = !sameProjectValue(priorBody, nextBody);
  final oldResponses = before.media['responses'] as Map<String, Object?>;
  final newResponses = after.media['responses'] as Map<String, Object?>;
  final statuses = {...oldResponses.keys, ...newResponses.keys}.toList()
    ..sort();
  for (final status in [null, ...statuses]) {
    final location = <String, Object?>{
      'in': status == null ? 'request' : 'response',
      if (status != null) 'response_status': status,
    };
    final previous = _openApiContentAt(before, status);
    final next = _openApiContentAt(after, status);
    final oldComplete = previous.media['status'] != 'partial';
    final newComplete = next.media['status'] != 'partial';
    if (!oldComplete || !newComplete) {
      gaps.add({
        ...location,
        'code': 'partial_media_declarations',
        'before': previous.media['status'],
        'after': next.media['status'],
      });
    }
    final oldMedia = (previous.media['types'] as List<String>).toSet();
    final newMedia = (next.media['types'] as List<String>).toSet();
    final oldShapes = oldComplete
        ? _openApiShapesByMedia(previous.schemas)
        : const <String, List<Map<String, Object?>>>{};
    final newShapes = newComplete
        ? _openApiShapesByMedia(next.schemas)
        : const <String, List<Map<String, Object?>>>{};
    final mediaTypes = {...oldMedia, ...newMedia}.toList()..sort();
    for (final media in mediaTypes) {
      final key = {...location, 'media_type': media};
      if (!oldMedia.contains(media)) {
        if (oldComplete) changes.add({...key, 'change': 'media_added'});
      } else if (!newMedia.contains(media)) {
        if (newComplete) changes.add({...key, 'change': 'media_removed'});
      } else {
        final oldEntries = oldShapes[media];
        final newEntries = newShapes[media];
        final (oldStatus, oldShape) = _openApiRootDeclaration(oldEntries);
        final (newStatus, newShape) = _openApiRootDeclaration(newEntries);
        if (oldShape == null || newShape == null) {
          gaps.add({
            ...key,
            'code': 'root_type_unavailable',
            'before': oldStatus,
            'after': newStatus,
          });
        } else {
          final fields = [
            for (final field in oldShape.keys)
              if (!sameProjectValue(oldShape[field], newShape[field])) field,
          ];
          if (fields.isNotEmpty) {
            changes.add({
              ...key,
              'change': 'root_declaration_changed',
              'changed_fields': fields,
              'before': oldShape,
              'after': newShape,
            });
          }
        }
        if ((oldEntries, newEntries) case ([final old], [final updated])) {
          _compareOpenApiProperties(
            old,
            updated,
            key,
            const [],
            propertyChanges,
            propertyGaps,
          );
        }
      }
    }
  }
  if (!bodyChanged &&
      changes.isEmpty &&
      gaps.isEmpty &&
      propertyChanges.isEmpty &&
      propertyGaps.isEmpty) {
    return null;
  }
  final reviewFindings = _openApiPayloadReview(changes, propertyChanges);
  if (nextBody['required'] == true &&
      (priorBody['required'] == false || priorBody['status'] == 'absent')) {
    reviewFindings.add({
      'in': 'request',
      'code': 'request_body_requirement_added',
    });
  }
  return {
    'comparison_scope': 'declared_payload_root_types',
    'schema_compatibility': 'unverified',
    'changes': changes,
    'unresolved': gaps,
    if (bodyChanged)
      'request_body_requiredness': {'before': priorBody, 'after': nextBody},
    if (propertyChanges.isNotEmpty || propertyGaps.isNotEmpty)
      'property_declarations': {
        'changes': propertyChanges,
        'unresolved': propertyGaps,
      },
    if (reviewFindings.isNotEmpty) 'review_findings': reviewFindings,
  };
}

List<Map<String, Object?>> _openApiPayloadReview(
  List<Map<String, Object?>> payloadChanges,
  List<Map<String, Object?>> propertyChanges,
) {
  final findings = <Map<String, Object?>>[];
  for (final change in payloadChanges) {
    if (change['change'] != 'root_declaration_changed') continue;
    final before = _openApiDeclaredTypes(change['before'] as Map);
    final after = _openApiDeclaredTypes(change['after'] as Map);
    final request = change['in'] == 'request';
    final affected = request
        ? before.difference(after)
        : after.difference(before);
    if (affected.isEmpty) continue;
    findings.add({
      ..._openApiReviewLocation(change),
      'code': request
          ? 'request_declared_types_removed'
          : 'response_declared_types_added',
      'types': affected.toList()..sort(),
    });
  }
  for (final change in propertyChanges) {
    final requirednessChanged =
        change['change'] == 'property_requiredness_changed';
    final request = change['in'] == 'request';
    final requestRequirementAdded =
        request &&
        (requirednessChanged && change['after'] == true ||
            change['change'] == 'property_added' &&
                change['declared_required'] == true);
    final responseGuaranteeRemoved =
        !request &&
        (requirednessChanged && change['before'] == true ||
            change['change'] == 'property_removed' &&
                change['declared_required'] == true);
    if (!requestRequirementAdded && !responseGuaranteeRemoved) continue;
    findings.add({
      ..._openApiReviewLocation(change),
      'path': change['path'],
      'code': requestRequirementAdded
          ? 'request_property_requirement_added'
          : 'response_property_guarantee_removed',
    });
  }
  return findings;
}

Set<String> _openApiDeclaredTypes(Map shape) {
  final types = (shape['types'] as List<String>).toSet();
  if (types.contains('number')) types.add('integer');
  if (shape['nullable_by_type'] == true) types.add('null');
  return types;
}

Map<String, Object?> _openApiReviewLocation(Map<String, Object?> change) => {
  'in': change['in'],
  if (change.containsKey('response_status'))
    'response_status': change['response_status'],
  'media_type': change['media_type'],
};

void _compareOpenApiProperties(
  Map<String, Object?> before,
  Map<String, Object?> after,
  Map<String, Object?> location,
  List<Map<String, Object>> path,
  List<Map<String, Object?>> changes,
  List<Map<String, Object?>> gaps,
) {
  final old = _openApiProperties(before);
  final updated = _openApiProperties(after);
  if ((!old.complete || !updated.complete) &&
      (before.containsKey('object_properties') ||
          after.containsKey('object_properties'))) {
    gaps.add({
      ...location,
      'path': path,
      'code': 'partial_property_declarations',
      'before_complete': old.complete,
      'after_complete': updated.complete,
    });
  }
  final names = {...old.entries.keys, ...updated.entries.keys}.toList()..sort();
  for (final name in names) {
    final propertyPath = [
      ...path,
      {'property': name},
    ];
    final coordinate = {...location, 'path': propertyPath};
    final prior = old.entries[name];
    final next = updated.entries[name];
    if (prior == null || next == null) {
      final complete = prior == null ? old.complete : updated.complete;
      if (!complete) {
        gaps.add({...coordinate, 'code': 'property_declaration_unavailable'});
      } else {
        changes.add({
          ...coordinate,
          'change': prior == null ? 'property_added' : 'property_removed',
          'declared_required': (prior ?? next)?['declared_required'],
        });
      }
      continue;
    }
    final beforeRequired = prior['declared_required'];
    final afterRequired = next['declared_required'];
    if (beforeRequired == null || afterRequired == null) {
      gaps.add({
        ...coordinate,
        'code': 'property_requiredness_unavailable',
        'before': beforeRequired,
        'after': afterRequired,
      });
    } else if (beforeRequired != afterRequired) {
      changes.add({
        ...coordinate,
        'change': 'property_requiredness_changed',
        'before': beforeRequired,
        'after': afterRequired,
      });
    }
    _compareOpenApiProperties(
      prior,
      next,
      location,
      propertyPath,
      changes,
      gaps,
    );
  }
  final beforeItems = before['array_items'];
  final afterItems = after['array_items'];
  if (beforeItems is Map<String, Object?> &&
      afterItems is Map<String, Object?>) {
    _compareOpenApiProperties(
      beforeItems,
      afterItems,
      location,
      [
        ...path,
        {'array_items': true},
      ],
      changes,
      gaps,
    );
  }
}

({Map<String, Map<String, Object?>> entries, bool complete}) _openApiProperties(
  Map<String, Object?> shape,
) {
  final properties = shape['object_properties'];
  if (properties is! Map<String, Object?>) {
    return (entries: const {}, complete: shape['status'] == 'observed');
  }
  return (
    entries: {
      for (final entry in properties['entries'] as List<Map<String, Object?>>)
        entry['name'] as String: entry,
    },
    complete:
        (properties['diagnostics'] as List).isEmpty &&
        properties['withheld_property_count'] == 0,
  );
}

OpenApiPayloadEvidence _openApiContentAt(
  OpenApiPayloadEvidence evidence,
  String? status,
) {
  if (status == null) {
    return (
      media: evidence.media['request'] as Map<String, Object?>,
      schemas: evidence.schemas['request'] as Map<String, Object?>,
    );
  }
  final media = (evidence.media['responses'] as Map)[status];
  if (media == null) return _emptyPayload('none');
  return (
    media: media as Map<String, Object?>,
    schemas:
        (evidence.schemas['responses'] as Map)[status] as Map<String, Object?>,
  );
}

Map<String, List<Map<String, Object?>>> _openApiShapesByMedia(
  Map<String, Object?> evidence,
) {
  if ((evidence['diagnostics'] as List).contains('schema_observation_limit')) {
    return const {};
  }
  final grouped = <String, List<Map<String, Object?>>>{};
  for (final entry in evidence['entries'] as List<Map<String, Object?>>) {
    grouped.putIfAbsent(entry['media_type'] as String, () => []).add(entry);
  }
  return grouped;
}

(String, Map<String, Object?>?) _openApiRootDeclaration(
  List<Map<String, Object?>>? entries,
) {
  if (entries == null) return ('unavailable', null);
  if (entries.length != 1) return ('ambiguous', null);
  final entry = entries.single;
  final types = entry['types'] as List<String>;
  if (types.isEmpty) return (entry['status'] as String, null);
  return (
    'observed',
    {'types': types, 'nullable_by_type': entry['nullable_by_type']},
  );
}
