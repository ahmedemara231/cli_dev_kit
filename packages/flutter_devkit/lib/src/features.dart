import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'profiles.dart';
import 'project.dart';
import 'semantic_version.dart';

/// Validates project-local feature specifications and reads recorded work.
///
/// Imported specifications record intent. Readiness stays pending until
/// implementation and verification can be established from separate evidence.
final class FeatureService {
  FeatureService(this.project);

  final Project project;

  static const _directory = '.devkit/features';
  static const _status = 'verification_pending';
  static final _name = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');

  /// Plans a create-only import. Any comments and YAML-specific syntax from
  /// the input are omitted from the normalized, JSON-compatible YAML document.
  Map<String, String> importSpec(String relativeSource) {
    final spec = _read(relativeSource);
    return {spec.path: _serialize(spec)};
  }

  /// Plans a create-only migration candidate outside the active catalog.
  Map<String, String> migrateToV2(
    String relativeSource,
    String relativeOutput,
  ) {
    final parts = validateRelativePath(relativeOutput);
    if (parts.length >= 2 &&
        parts[0].toLowerCase() == '.devkit' &&
        parts[1].toLowerCase() == 'features') {
      throw const FormatException(
        'Choose a migration output outside the active feature catalog.',
      );
    }
    final source = _read(relativeSource);
    if (source.data['schema_version'] != 1) {
      throw const FormatException('Migration requires a schema v1 source.');
    }
    final candidate = _FeatureSpec.parse({
      ...source.data,
      'schema_version': 2,
      'profile': null,
      'profile_version': null,
    });
    return {relativeOutput: _serialize(candidate)};
  }

  static String _serialize(_FeatureSpec spec) {
    final normalized = normalizeProjectDocument(
      spec.data,
      boundExpandedText: true,
    );
    final content =
        '${const JsonEncoder.withIndent('  ').convert(normalized)}\n';
    if (content.length > maxProjectDocumentBytes ||
        utf8.encode(content).length > maxProjectDocumentBytes) {
      throw const FormatException(
        'Normalized feature specification exceeds the document size limit.',
      );
    }
    return content;
  }

  /// Lists recorded features in scope and name order.
  List<Map<String, Object?>> list() => [
    for (final spec in _stored())
      {
        ...spec.summary,
        'unknowns': (spec.data['unknowns'] as List).length,
        'pending_enhancements':
            (spec.data['pending_enhancements'] as List).length,
      },
  ];

  Map<String, dynamic> inspect(String scope, String name) {
    final spec = _readStored(scope, name);
    return {...spec.data, ...spec.summary};
  }

  /// Checks a draft with the same schema validation used by import.
  Map<String, Object?> validateDraft(String relativeSource) =>
      _read(relativeSource).validation('draft');

  /// Checks a stored record, including its identity and catalog path.
  Map<String, Object?> validateStored(String scope, String name) =>
      _readStored(scope, name, exactPath: true).validation('stored');

  /// Checks an exact recorded identity without returning the feature contents.
  Map<String, String> referenceEvidence(String reference) {
    final parts = reference.split('/');
    if (parts.length != 2 || !parts.every(_name.hasMatch)) {
      return {'status': 'invalid_scope'};
    }
    final [scope, name] = parts;
    final expected = '$_directory/$scope/$name.yaml';
    try {
      validateRelativePath(expected);
    } on FormatException {
      return {'status': 'invalid_scope'};
    }
    try {
      if (!_hasExactStoredPath(expected, scope)) {
        return {'status': 'missing'};
      }
      return {'status': 'resolved', 'path': _readStored(scope, name).path};
    } on FormatException {
      return {'status': 'invalid_record'};
    } on FileSystemException {
      return {'status': 'invalid_record'};
    }
  }

  /// Returns all recorded enhancement items with their feature identity.
  List<Map<String, Object?>> pending() => [
    for (final spec in _stored())
      for (final enhancement
          in spec.data['pending_enhancements'] as List<Map<String, Object?>>)
        {
          'scope': spec.data['scope'],
          'name': spec.data['name'],
          ...enhancement,
          'status': 'pending',
        },
  ];

  Iterable<_FeatureSpec> _stored() sync* {
    final directoryPath = project.resolve(_directory);
    switch (FileSystemEntity.typeSync(directoryPath, followLinks: false)) {
      case FileSystemEntityType.notFound:
        return;
      case FileSystemEntityType.directory:
        break;
      default:
        throw const FormatException(
          'Expected a feature specification directory.',
        );
    }
    final scopes = _entries(directoryPath);
    for (final scope in scopes.where(_name.hasMatch)) {
      final scopePath = project.resolve('$_directory/$scope');
      if (FileSystemEntity.typeSync(scopePath, followLinks: false) !=
          FileSystemEntityType.directory) {
        throw const FormatException('Expected a feature scope directory.');
      }
      for (final entry in _entries(scopePath)) {
        if (!entry.endsWith('.yaml')) continue;
        final name = p.basenameWithoutExtension(entry);
        if (_name.hasMatch(name)) yield _readStored(scope, name);
      }
    }
  }

  List<String> _entries(String directoryPath) =>
      Directory(directoryPath)
          .listSync(followLinks: false)
          .map((file) => p.basename(file.path))
          .toList()
        ..sort();

  bool _hasExactStoredPath(String expected, String scope) {
    final path = project.resolve(expected);
    if (FileSystemEntity.typeSync(path, followLinks: false) ==
        FileSystemEntityType.notFound) {
      return false;
    }
    // Case-insensitive filesystems can resolve paths the catalog would skip.
    return _entries(project.resolve(_directory)).contains(scope) &&
        _entries(p.dirname(path)).contains(p.posix.basename(expected));
  }

  _FeatureSpec _readStored(
    String scope,
    String name, {
    bool exactPath = false,
  }) {
    _identifier(scope, 'scope');
    _identifier(name, 'name');
    final expected = '$_directory/$scope/$name.yaml';
    if (exactPath && !_hasExactStoredPath(expected, scope)) {
      throw const FormatException('Exact stored feature path was not found.');
    }
    final spec = _read(expected);
    if (spec.path != expected) {
      throw const FormatException(
        'Stored feature scope and name must match its path.',
      );
    }
    return spec;
  }

  _FeatureSpec _read(String relativePath) {
    final source = project.resolve(relativePath);
    if (FileSystemEntity.typeSync(source, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const FormatException(
        'Expected a regular feature specification file.',
      );
    }
    final Map<String, dynamic> input;
    try {
      input = readYamlObject(File(source), boundExpandedText: true);
    } on YamlException {
      throw const FormatException('Invalid feature specification YAML.');
    }
    return _FeatureSpec.parse(input);
  }

  static String _identifier(Object? value, String field) {
    if (value is! String || !_name.hasMatch(value)) {
      throw FormatException('$field must be a lower_snake_case identifier.');
    }
    return _FeatureSpec._text(value, field);
  }
}

final class _FeatureSpec {
  _FeatureSpec(this.data);

  factory _FeatureSpec.parse(Map<String, dynamic> input) {
    const fields = {
      'schema_version',
      'name',
      'scope',
      'type',
      'requirements',
      'acceptance',
      'unknowns',
      'pending_enhancements',
      'design_refs',
    };
    final schema = input['schema_version'];
    if (schema is! int || (schema != 1 && schema != 2)) {
      throw const FormatException('Expected feature schema_version: 1 or 2.');
    }
    _checkFields(
      input,
      schema == 1 ? fields : {...fields, 'profile', 'profile_version'},
      'feature specification',
    );
    final name = FeatureService._identifier(input['name'], 'name');
    final scope = FeatureService._identifier(input['scope'], 'scope');
    // Check platform-specific reserved names before returning any plan.
    validateRelativePath('${FeatureService._directory}/$scope/$name.yaml');

    return _FeatureSpec({
      'schema_version': schema,
      'name': name,
      'scope': scope,
      'type': FeatureService._identifier(input['type'], 'type'),
      if (schema == 2) ..._profileProvenance(input),
      'requirements': _texts(
        input['requirements'],
        'requirements',
        required: true,
      ),
      'acceptance': _texts(input['acceptance'], 'acceptance', required: true),
      'unknowns': _texts(input['unknowns'], 'unknowns'),
      'pending_enhancements': _enhancements(input['pending_enhancements']),
      'design_refs': _designRefs(input['design_refs']),
    });
  }

  final Map<String, dynamic> data;

  String get path =>
      "${FeatureService._directory}/${data['scope']}/${data['name']}.yaml";

  Map<String, Object?> get summary => {
    'scope': data['scope'],
    'name': data['name'],
    'type': data['type'],
    'path': path,
    'status': FeatureService._status,
  };

  Map<String, Object?> validation(String source) => {
    'valid': true,
    'validation_scope': 'schema',
    'source': source,
    for (final field in ['schema_version', 'scope', 'name', 'type'])
      field: data[field],
    if (data['schema_version'] == 2) ...{
      'profile': data['profile'],
      'profile_version': data['profile_version'],
    },
    for (final field in [
      'requirements',
      'acceptance',
      'unknowns',
      'pending_enhancements',
    ])
      field: (data[field] as List).length,
  };

  static Map<String, String?> _profileProvenance(Map<String, dynamic> input) {
    if (!input.containsKey('profile') ||
        !input.containsKey('profile_version')) {
      throw const FormatException(
        'Feature schema version 2 requires profile and profile_version. '
        'Use null for unknown values.',
      );
    }
    final profile = input['profile'];
    final version = input['profile_version'];
    if (profile != null &&
        (profile is! String || !ProfileCatalog.isIdentifier(profile))) {
      throw const FormatException('Expected a lowercase profile identifier.');
    }
    if (version != null &&
        (profile == null ||
            version is! String ||
            !isExactSemanticVersion(version))) {
      throw const FormatException(
        'A profile version requires a profile ID and an exact semantic version.',
      );
    }
    return {
      'profile': profile == null ? null : _text(profile, 'profile'),
      'profile_version': version == null
          ? null
          : _text(version, 'profile_version'),
    };
  }

  static List<Map<String, Object?>> _enhancements(Object? input) {
    const fields = {'id', 'area', 'reason', 'required_inputs'};
    final enhancements = <Map<String, Object?>>[];
    final ids = <String>{};
    for (final entry in _objects(input, 'pending_enhancements')) {
      _checkFields(entry, fields, 'pending enhancement');
      final id = FeatureService._identifier(entry['id'], 'enhancement id');
      if (!ids.add(id)) {
        throw const FormatException(
          'An enhancement id must be unique within a feature.',
        );
      }
      enhancements.add({
        'id': id,
        'area': FeatureService._identifier(entry['area'], 'enhancement area'),
        'reason': _text(entry['reason'], 'enhancement reason'),
        'required_inputs': _texts(entry['required_inputs'], 'required_inputs'),
      });
    }
    return enhancements;
  }

  static List<Map<String, Object?>> _designRefs(Object? input) => [
    for (final entry in _objects(input, 'design_refs')) _designRef(entry),
  ];

  static Map<String, Object?> _designRef(Map<Object?, Object?> entry) {
    _checkFields(entry, {'url', 'role'}, 'design reference');
    final url = _text(entry['url'], 'design reference URL');
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        !const {'figma.com', 'www.figma.com'}.contains(uri.host) ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        uri.hasFragment ||
        !RegExp(r'^/(?:design|file)/[a-zA-Z0-9]+(?:/[^/]+)?/?$')
            .hasMatch(uri.path) ||
        (uri.hasQuery &&
            !RegExp(r'^node-id=[0-9]+(?:[-:]|%3[Aa])[0-9]+$')
                .hasMatch(uri.query))) {
      throw const FormatException(
        'Design references must be HTTPS Figma file or design links with '
        'an optional node-id query parameter.',
      );
    }
    return {
      'url': url,
      'role': FeatureService._identifier(
        entry['role'],
        'design reference role',
      ),
    };
  }

  static List<Map<Object?, Object?>> _objects(Object? input, String field) {
    if (input == null) return [];
    if (input is! List || input.any((value) => value is! Map)) {
      throw FormatException('$field must be a list of mappings.');
    }
    return input.cast<Map<Object?, Object?>>();
  }

  static void _checkFields(
    Map<Object?, Object?> input,
    Set<String> allowed,
    String context,
  ) {
    if (input.keys.any((key) => !allowed.contains(key))) {
      throw FormatException('Unsupported fields in $context.');
    }
  }

  static List<String> _texts(
    Object? input,
    String field, {
    bool required = false,
  }) {
    if (input == null && !required) return [];
    if (input is! List || (required && input.isEmpty)) {
      throw FormatException(
        '$field must be a ${required ? 'nonempty ' : ''}list of strings.',
      );
    }
    return [for (final value in input) _text(value, field)];
  }

  static final _credential = RegExp(
    r'-----BEGIN [A-Z ]*PRIVATE KEY-----|\b(?:gh[pousr]_[a-z0-9_]{20,}|'
    r'github_pat_[a-z0-9_]{20,}|xox[baprs]-[a-z0-9-]{12,}|'
    r'figd_[a-z0-9_-]{20,}|sk-[a-z0-9_-]{20,}|(?:akia|asia)[a-z0-9]{16})\b|'
    r'\bbearer\s+[a-z0-9_./+~-]{20,}|'
    r'\b(?:password|api[_ -]?key|(?:access|refresh|api)[_ -]?token|client[_ -]?secret)'
    r'''\s*[:=]\s*["']?[^\s"',;]{4,}''',
    caseSensitive: false,
  );

  static String _text(Object? input, String field) {
    if (input is! String || input.trim().isEmpty) {
      throw FormatException('$field entries must be nonempty strings.');
    }
    if (_credential.hasMatch(input)) {
      throw FormatException('$field contains a possible live credential.');
    }
    return input;
  }
}
