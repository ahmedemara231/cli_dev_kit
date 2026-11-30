import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:yaml/yaml.dart';

import 'guidance.dart';
import 'project.dart';
import 'security.dart' show secretFindings;
import 'semantic_version.dart';

/// Plans create-only imports into the project-local versioned rule catalog.
final class RuleCatalog {
  RuleCatalog(this.project);

  final Project project;

  static const _directory = '.devkit/rule-versions';
  static const _fields = [
    'id',
    'severity',
    'enforcement',
    'description',
    'scope',
    'exceptions',
  ];

  /// Plans a normalized record for one exact rule identity and version.
  Map<String, String> add(String relativeSource) {
    final source = File(project.resolve(relativeSource));
    final Map<String, dynamic> input;
    try {
      input = readYamlObject(source, boundExpandedText: true);
    } on YamlException {
      throw const FormatException('Invalid rule manifest YAML.');
    }

    final schema = input['schema_version'];
    final version = input['version'];
    final rule = input['rule'];
    if (schema is! int || schema != 1) {
      throw const FormatException('Expected rule manifest schema_version: 1.');
    }
    if (input.keys.any(
      (key) => !const {'schema_version', 'version', 'rule'}.contains(key),
    )) {
      throw const FormatException('Unsupported rule manifest field.');
    }
    if (version is! String || !isExactSemanticVersion(version)) {
      throw const FormatException('Expected an exact semantic rule version.');
    }
    if (rule is! Map<String, dynamic>) {
      throw const FormatException('Expected a rule definition mapping.');
    }
    if (_containsCredentialShape(input)) {
      throw const FormatException(
        'Rule manifest contains possible credentials.',
      );
    }
    final definition = _validateRule(rule);
    final id = definition['id'] as String;
    final key = sha256
        .convert(utf8.encode(jsonEncode([id, version])))
        .toString();
    final path = '$_directory/$key.yaml';
    project.resolve(path);

    final record = {
      'schema_version': schema,
      'version': version,
      'rule': definition,
    };
    final content = '${const JsonEncoder.withIndent('  ').convert(record)}\n';
    if (content.length > maxProjectDocumentBytes ||
        utf8.encode(content).length > maxProjectDocumentBytes) {
      throw const FormatException(
        'Normalized rule manifest exceeds the document size limit.',
      );
    }
    return {path: content};
  }

  Map<String, dynamic> _validateRule(Map<String, dynamic> rule) {
    final fields = [
      ..._fields,
      if (rule['enforcement'] == 'deterministic') ...['validator', 'config'],
    ];
    if (rule.keys.any((key) => !fields.contains(key))) {
      throw const FormatException('Unsupported rule definition field.');
    }
    try {
      GuidanceService(project.root, {
        'rules': [rule],
      }).listRules().single;
    } on FormatException {
      throw const FormatException('Invalid rule definition.');
    }

    final config = rule['config'] as Map<String, dynamic>?;
    if (config == null) {
      return {
        for (final field in fields)
          if (rule.containsKey(field)) field: rule[field],
      };
    }
    final options = rule['validator'] == 'file_name_pattern'
        ? const ['pattern', 'regex', 'target']
        : const ['paths'];
    if (config.keys.any((key) => !options.contains(key))) {
      throw const FormatException('Unsupported rule validator option.');
    }
    return {
      for (final field in fields)
        if (rule.containsKey(field) && field != 'config') field: rule[field],
      'config': {
        for (final option in options)
          if (config.containsKey(option)) option: config[option],
      },
    };
  }

  static bool _containsCredentialShape(Object? value) => switch (value) {
    String() => secretFindings(value, '').isNotEmpty,
    Map() => value.values.any(_containsCredentialShape),
    List() => value.any(_containsCredentialShape),
    _ => false,
  };
}
