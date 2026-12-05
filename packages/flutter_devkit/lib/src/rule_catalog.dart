import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'guidance.dart';
import 'project.dart';
import 'security.dart' show secretFindings;
import 'semantic_version.dart';

/// Plans create-only imports and reads the project-local versioned rule catalog.
final class RuleCatalog {
  RuleCatalog(this.project);

  final Project project;

  static const storageDirectory = '.devkit/rule-versions';
  static const _directory = storageDirectory;
  static final _recordName = RegExp(r'^[a-f0-9]{64}\.yaml$');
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
    final record = _readRecord(relativeSource);
    final path = _pathForRecord(record);
    project.resolve(path);

    final content = '${const JsonEncoder.withIndent('  ').convert(record)}\n';
    if (content.length > maxProjectDocumentBytes ||
        utf8.encode(content).length > maxProjectDocumentBytes) {
      throw const FormatException(
        'Normalized rule manifest exceeds the document size limit.',
      );
    }
    return {path: content};
  }

  /// Reads the stored definition for one exact identity and version.
  Map<String, Object?> inspect(String id, String version) {
    if (!isExactSemanticVersion(version)) {
      throw const FormatException('Expected an exact semantic rule version.');
    }
    final path = _recordPath(id, version);
    try {
      final directory = _catalogDirectory();
      if (directory == null ||
          !_hasExactEntry(directory, p.posix.basename(path))) {
        throw const FormatException('Managed rule version was not found.');
      }
      final record = _readStoredRecord(path);
      final rule = record['rule'] as Map<String, dynamic>;
      if (rule['id'] != id || record['version'] != version) {
        throw const FormatException(
          'Managed rule version identity does not match.',
        );
      }
      return {...record, 'path': path};
    } on FileSystemException {
      throw const FormatException('Could not read the managed rule version.');
    }
  }

  /// Inventories bounded metadata and counts records that could not be included.
  Future<Map<String, Object?>> listVersions() async {
    const maxEntries = 1024;
    const maxBytes = 64 * 1024 * 1024;
    final rules = <Map<String, Object?>>[];
    final skipped = <String, int>{};
    void skip(String reason) =>
        skipped.update(reason, (count) => count + 1, ifAbsent: () => 1);
    Map<String, Object?> result() => {
      'status': skipped.isEmpty ? 'complete' : 'partial',
      'rules': rules,
      'skipped': {
        for (final key in skipped.keys.toList()..sort()) key: skipped[key],
      },
    };
    Map<String, Object?> overflow(String reason) => {
      'status': 'partial',
      'rules': const <Map<String, Object?>>[],
      'skipped': {reason: 1},
    };

    final names = <String>[];
    try {
      final directory = _catalogDirectory();
      if (directory == null) return result();
      var visited = 0;
      await for (final entry in directory.list(followLinks: false)) {
        if (++visited > maxEntries) return overflow('entry_limit');
        final name = p.basename(entry.path);
        if (entry is! File ||
            await FileSystemEntity.type(entry.path, followLinks: false) !=
                FileSystemEntityType.file) {
          skip('unsafe_entry');
        } else if (_recordName.stringMatch(name) != name) {
          skip('invalid_record');
        } else {
          names.add(name);
        }
      }
    } on FormatException {
      skip('unsafe_entry');
      return result();
    } on FileSystemException {
      skip('unsafe_entry');
      return result();
    }

    var remaining = maxBytes;
    for (final name in names..sort()) {
      final path = '$_directory/$name';
      try {
        final record = _readStoredRecord(
          path,
          charge: (size) {
            if (size > remaining) throw const _CatalogByteLimit();
            remaining -= size;
          },
        );
        final rule = record['rule'] as Map<String, dynamic>;
        rules.add({
          'id': rule['id'],
          'version': record['version'],
          'severity': rule['severity'],
          'enforcement': rule['enforcement'],
          'path': path,
        });
      } on _CatalogByteLimit {
        return overflow('byte_limit');
      } on FormatException {
        skip('invalid_record');
      } on FileSystemException {
        skip('invalid_record');
      }
    }
    rules.sort((first, second) {
      final id = (first['id'] as String).compareTo(second['id'] as String);
      return id != 0
          ? id
          : (first['version'] as String).compareTo(second['version'] as String);
    });
    return result();
  }

  Directory? _catalogDirectory() {
    final path = project.resolve(_directory);
    final type = FileSystemEntity.typeSync(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    final catalog = Directory(path);
    if (!_hasExactEntry(
          catalog.parent.parent,
          p.basename(catalog.parent.path),
        ) ||
        !_hasExactEntry(catalog.parent, p.basename(path))) {
      return null;
    }
    if (type != FileSystemEntityType.directory) {
      throw const FormatException('Expected a regular managed rule directory.');
    }
    return catalog;
  }

  bool _hasExactEntry(Directory parent, String name) => parent
      .listSync(followLinks: false)
      .any((entry) => p.basename(entry.path) == name);

  Map<String, dynamic> _readStoredRecord(
    String path, {
    void Function(int)? charge,
  }) {
    final record = _readRecord(path, charge: charge);
    if (_pathForRecord(record) != path) {
      throw const FormatException(
        'Managed rule version identity does not match.',
      );
    }
    return record;
  }

  Map<String, dynamic> _readRecord(
    String relativeSource, {
    void Function(int)? charge,
  }) {
    final source = File(project.resolve(relativeSource));
    final Map<String, dynamic> input;
    try {
      input = charge == null
          ? readYamlObject(source, boundExpandedText: true)
          : _readBudgetedRecord(source, charge);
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
    return {'schema_version': schema, 'version': version, 'rule': definition};
  }

  Map<String, dynamic> _readBudgetedRecord(
    File source,
    void Function(int) charge,
  ) {
    if (FileSystemEntity.typeSync(source.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const FormatException('Expected a regular managed rule manifest.');
    }
    final file = source.openSync();
    final List<int> bytes;
    try {
      final size = file.lengthSync();
      charge(size);
      if (size > maxProjectDocumentBytes) {
        throw const FormatException(
          'Managed rule manifest exceeds the document size limit.',
        );
      }
      bytes = file.readSync(size);
      if (bytes.length != size || file.lengthSync() != size) {
        throw const FormatException(
          'Managed rule manifest changed while reading.',
        );
      }
    } finally {
      file.closeSync();
    }
    final input = loadYaml(utf8.decode(bytes));
    if (input is! Map) {
      throw const FormatException('Expected a managed rule manifest mapping.');
    }
    return normalizeProjectDocument(input, boundExpandedText: true);
  }

  static String _pathForRecord(Map<String, dynamic> record) => _recordPath(
    (record['rule'] as Map<String, dynamic>)['id'] as String,
    record['version'] as String,
  );

  /// Reports the identity of a managed pin from a resolved effective config.
  static Map<String, String> activeProvenance(
    Map<String, dynamic> effectiveConfig,
    String id,
  ) {
    final pins = effectiveConfig['rule_versions'];
    final version = pins is Map<String, dynamic> ? pins[id] : null;
    return version is String
        ? {'version': version, 'path': _recordPath(id, version)}
        : const {};
  }

  static String _recordPath(String id, String version) {
    final key = sha256.convert(utf8.encode(jsonEncode([id, version])));
    return '$_directory/$key.yaml';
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
    final options = GuidanceService.validatorOptions(
      rule['validator'] as String,
    );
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

final class _CatalogByteLimit implements Exception {
  const _CatalogByteLimit();
}
