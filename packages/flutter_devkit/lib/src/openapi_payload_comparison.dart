part of 'contract_catalog.dart';

Map<String, Object?>? _compareOpenApiPayloads(
  OpenApiPayloadEvidence before,
  OpenApiPayloadEvidence after,
) {
  final changes = <Map<String, Object?>>[];
  final gaps = <Map<String, Object?>>[];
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
        final (oldStatus, oldShape) = _openApiRootDeclaration(oldShapes[media]);
        final (newStatus, newShape) = _openApiRootDeclaration(newShapes[media]);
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
      }
    }
  }
  if (changes.isEmpty && gaps.isEmpty) return null;
  return {
    'comparison_scope': 'declared_payload_root_types',
    'schema_compatibility': 'unverified',
    'changes': changes,
    'unresolved': gaps,
  };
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
