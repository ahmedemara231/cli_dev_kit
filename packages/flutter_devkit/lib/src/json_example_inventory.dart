import 'dart:convert';

import 'package:yaml/yaml.dart';

import 'project.dart';
import 'security.dart';
import 'snapshot_reader.dart';

/// Observes structures in a selected example without inferring API guarantees.
abstract final class JsonExampleInventory {
  static const storageKind = 'json_example_observation';
  static const _invalid = FormatException(
    'Invalid stored JSON example evidence.',
  );
  static final _sha256 = RegExp(r'^[0-9a-f]{64}(?![\s\S])');

  static Map<String, Object?> inspect(Project project, String path) {
    if (path.length > 2048 ||
        _unsafeField.hasMatch(path) ||
        containsRecognizedCredential(path)) {
      throw const FormatException(
        'Select a safe project-relative JSON example.',
      );
    }
    final snapshot = readSnapshotRecord(
      project,
      path,
      (bytes) => {'bytes': bytes},
      const FormatException('Expected a bounded local JSON example.'),
      maxBytes: 2 * 1024 * 1024,
    );
    final Object? example;
    try {
      final raw = utf8.decode(snapshot.record['bytes'] as List<int>);
      example = jsonDecode(raw);
      // The strict JSON decoder accepts duplicate keys. Reject that ambiguity.
      loadYaml(raw);
    } on YamlException {
      throw const FormatException(
        'The selected JSON example has ambiguous structure.',
      );
    } on FormatException {
      throw const FormatException(
        'The selected example must contain valid JSON.',
      );
    } on StackOverflowError {
      throw const FormatException(
        'The selected JSON example exceeds nesting limits.',
      );
    }
    final structure = _ExampleObservation()..observe(example, 0, _budget());
    return _report(path, snapshot.sha256, structure.report());
  }

  static Map<String, Object?> record(Map<String, Object?> report) => {
    'devkit_kind': storageKind,
    'schema_version': 1,
    'source': report['source'],
    'structure': report['structure'],
  };

  static Map<String, Object?> replay(Map<String, dynamic> record) {
    final source = record['source'];
    if (record['schema_version'] != 1 ||
        source is! Map ||
        source['format'] != 'json_example') {
      throw _invalid;
    }
    final path = source['path'];
    final digest = source['sha256'];
    if (path is! String ||
        path.length > 2048 ||
        _unsafeField.hasMatch(path) ||
        containsRecognizedCredential(path) ||
        digest is! String ||
        !_sha256.hasMatch(digest)) {
      throw _invalid;
    }
    validateRelativePath(path);
    final structure = record['structure'];
    if (_validateStructure(structure, 0, _budget()) != 1) throw _invalid;
    return _report(path, digest, structure as Map<String, dynamic>);
  }

  static Map<String, Object?> _report(
    String path,
    String digest,
    Map<String, Object?> structure,
  ) => {
    'authority': 'example_observation',
    'schema_compatibility': 'unverified',
    'source': {'format': 'json_example', 'path': path, 'sha256': digest},
    'structure': structure,
  };

  static void Function(int) _budget() {
    var remaining = 10000;
    return (count) {
      remaining -= count;
      if (remaining < 0) {
        throw const FormatException(
          'JSON example exceeds the observation limit.',
        );
      }
    };
  }

  static int _validateStructure(
    Object? value,
    int depth,
    void Function(int) consume, {
    int? objectCount,
  }) {
    if (depth > 32 || value is! Map<String, dynamic>) throw _invalid;
    final types = value['type_counts'];
    if (types is! Map ||
        types.isEmpty ||
        types.entries.any(
          (entry) =>
              !const {
                'array',
                'boolean',
                'null',
                'number',
                'object',
                'string',
              }.contains(entry.key) ||
              entry.value is! int ||
              (entry.value as int) < 1 ||
              (entry.value as int) > 10000,
        )) {
      throw _invalid;
    }
    final count = types.values.cast<int>().fold<int>(0, (a, b) => a + b);
    consume(count);
    if (objectCount != null &&
        (value['present_count'] is! int ||
            value['present_count'] != count ||
            count > objectCount)) {
      throw _invalid;
    }
    final allowed = {
      'type_counts',
      if (objectCount != null) 'present_count',
      if (types.containsKey('object')) ...{
        'properties',
        'withheld_property_count',
      },
      if (types.containsKey('array')) 'items',
    };
    if (value.keys.any((key) => !allowed.contains(key))) throw _invalid;
    if (types['object'] case final int objects) {
      final properties = value['properties'];
      if (properties is! Map || properties.length > 128) throw _invalid;
      for (final entry in properties.entries) {
        if (entry.key is! String || !_safeProperty(entry.key as String)) {
          throw _invalid;
        }
        _validateStructure(
          entry.value,
          depth + 1,
          consume,
          objectCount: objects,
        );
      }
      if (value.containsKey('withheld_property_count')) {
        final withheld = value['withheld_property_count'];
        if (withheld is! int || withheld <= 0 || withheld > 10000) {
          throw _invalid;
        }
        consume(withheld);
      }
    }
    if (types.containsKey('array')) {
      if (!value.containsKey('items')) throw _invalid;
      if (value['items'] case final items?) {
        _validateStructure(items, depth + 1, consume);
      }
    }
    return count;
  }
}

final _unsafeField = RegExp(r'[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]');

bool _safeProperty(String name) =>
    name.length <= 128 &&
    name.isNotEmpty &&
    !_unsafeField.hasMatch(name) &&
    !name.contains('@') &&
    !name.contains('://') &&
    !containsRecognizedCredential(name);

final class _ExampleObservation {
  final _types = <String, int>{};
  final _properties = <String, _ExampleObservation>{};
  _ExampleObservation? _items;
  var _withheldProperties = 0;

  void observe(Object? value, int depth, void Function(int) consume) {
    if (depth > 32) {
      throw const FormatException(
        'JSON example exceeds the observation depth.',
      );
    }
    consume(1);
    final type = switch (value) {
      null => 'null',
      bool() => 'boolean',
      String() => 'string',
      num() when value.isFinite => 'number',
      List() => 'array',
      Map() => 'object',
      _ => throw const FormatException(
        'JSON example has an unsupported value.',
      ),
    };
    _types.update(type, (count) => count + 1, ifAbsent: () => 1);
    if (value is List) {
      for (final item in value) {
        (_items ??= _ExampleObservation()).observe(item, depth + 1, consume);
      }
    } else if (value is Map<String, dynamic>) {
      for (final entry in value.entries) {
        final name = entry.key;
        if (!_safeProperty(name)) {
          consume(1);
          _withheldProperties++;
          continue;
        }
        if (!_properties.containsKey(name) && _properties.length >= 128) {
          throw const FormatException(
            'JSON example exceeds the property observation limit.',
          );
        }
        _properties
            .putIfAbsent(name, _ExampleObservation.new)
            .observe(entry.value, depth + 1, consume);
      }
    }
  }

  Map<String, Object?> report() => {
    'type_counts': {
      for (final type in _types.keys.toList()..sort()) type: _types[type],
    },
    if (_types.containsKey('object')) ...{
      'properties': {
        for (final name in _properties.keys.toList()..sort())
          name: {
            'present_count': _properties[name]!._types.values.fold<int>(
              0,
              (a, b) => a + b,
            ),
            ..._properties[name]!.report(),
          },
      },
      if (_withheldProperties != 0)
        'withheld_property_count': _withheldProperties,
    },
    if (_types.containsKey('array')) 'items': _items?.report(),
  };
}
