import 'dart:convert';

import 'package:yaml/yaml.dart';

import 'contract_catalog.dart';
import 'project.dart';
import 'security.dart';
import 'snapshot_reader.dart';

/// Inspects a selected local Swagger 2 document without following external refs.
abstract final class SwaggerOperationInventory {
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

  static Map<String, Object?> inspect(Project project, String path) {
    if (containsRecognizedCredential(path)) {
      throw const FormatException('Select a project-local Swagger document.');
    }
    final snapshot = readSnapshotRecord(
      project,
      path,
      (bytes) => {'bytes': bytes},
      const FormatException(
        'Expected a readable, bounded local Swagger document.',
      ),
    );
    final document = _decode(snapshot.record['bytes'] as List<int>);
    final summaries = <Map<String, Object?>>[];
    final ids = <String>{};
    final paths = document['paths'] as Map<String, dynamic>;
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
            if (response[r'$ref'] is! String) {
              throw const FormatException(
                'Swagger response references must be strings.',
              );
            }
            diagnostics.add({
              'code': 'unresolved_response_reference',
              'status': code,
            });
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
          'response_diagnostics': diagnostics,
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
          (operation['response_diagnostics'] as List).isNotEmpty;
    }
    return {
      'status': partial ? 'partial' : 'observed',
      'source': {
        'format': 'swagger',
        'version': '2.0',
        'path': path,
        'sha256': snapshot.sha256,
      },
      'operations': operations,
    };
  }

  static Map<String, dynamic> _decode(List<int> bytes) {
    final raw = loadYaml(utf8.decode(bytes));
    if (raw is! Map || raw['swagger'] != '2.0' || raw.containsKey('openapi')) {
      throw const FormatException('Expected a Swagger 2.0 document.');
    }
    final paths = raw['paths'];
    if (paths is! Map || paths.length > 256) {
      throw const FormatException(
        'Swagger requires a mapping of up to 256 paths.',
      );
    }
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
        if (item.containsKey('parameters')) 'parameters': item['parameters'],
        for (final method in _methods)
          if (item.containsKey(method)) method: _operation(item[method]),
      };
    }
    return normalizeProjectDocument({
      'paths': observed,
      if (raw.containsKey('parameters')) 'parameters': raw['parameters'],
    }, boundExpandedText: true);
  }

  static Map<String, Object?> _operation(Object? value) {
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
      final response = entry.value;
      observed[key] = response is Map
          ? {
              if (response.containsKey(r'$ref')) r'$ref': response[r'$ref'],
              if (response.containsKey('description'))
                'description': response['description'],
            }
          : response;
    }
    return {
      if (value.containsKey('operationId')) 'operationId': value['operationId'],
      if (value.containsKey('parameters')) 'parameters': value['parameters'],
      'responses': observed,
    };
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
      value.trim().isNotEmpty &&
      value.length <= limit &&
      !_unsafeText.hasMatch(value) &&
      !containsRecognizedCredential(value);
}
