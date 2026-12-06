import 'dart:convert';

import 'package:yaml/yaml.dart';

import 'project.dart';
import 'security.dart';
import 'snapshot_reader.dart';

/// Observes structures in a selected example without inferring API guarantees.
abstract final class JsonExampleInventory {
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
    var remaining = 10000;
    void consume() {
      if (remaining-- <= 0) {
        throw const FormatException(
          'JSON example exceeds the observation limit.',
        );
      }
    }

    final structure = _ExampleObservation()..observe(example, 0, consume);
    return {
      'authority': 'example_observation',
      'schema_compatibility': 'unverified',
      'source': {
        'format': 'json_example',
        'path': path,
        'sha256': snapshot.sha256,
      },
      'structure': structure.report(),
    };
  }
}

final _unsafeField = RegExp(r'[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]');

final class _ExampleObservation {
  final _types = <String, int>{};
  final _properties = <String, _ExampleObservation>{};
  _ExampleObservation? _items;
  var _withheldProperties = 0;

  void observe(Object? value, int depth, void Function() consume) {
    if (depth > 32) {
      throw const FormatException(
        'JSON example exceeds the observation depth.',
      );
    }
    consume();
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
        if (name.length > 128 ||
            name.isEmpty ||
            _unsafeField.hasMatch(name) ||
            name.contains('@') ||
            name.contains('://') ||
            containsRecognizedCredential(name)) {
          consume();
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
