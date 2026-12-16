import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'config_edit_writer.dart';
import 'contract_catalog.dart';
import 'guidance.dart';
import 'profiles.dart';
import 'project.dart';
import 'security.dart';
import 'semantic_version.dart';
import 'snapshot_reader.dart';

Map<String, Object?> featureRequirementEvidence(
  List<Map<String, String?>>? entries,
) {
  final unknown = entries?.where((entry) => entry.values.contains(null)).length;
  return {
    'status': switch (entries?.length) {
      null => 'unknown',
      0 => 'none',
      _ when unknown == 0 => 'recorded',
      _ => 'partial',
    },
    'entries': entries?.length,
    'unknown_entries': unknown,
  };
}

Map<String, Object?> featurePresentationEvidence(
  Map<String, Object?>? presentation,
) {
  final fields = presentation?['fields'] as Map<String, Object?>?;
  final incompleteField = fields?.values.any(
    (field) => field == null || (field as Map).values.contains(null),
  );
  return {
    'status': switch (presentation) {
      null => 'unknown',
      _ when presentation.values.contains(null) || incompleteField == true =>
        'partial',
      _ => 'recorded',
    },
    'field_count': fields?.length,
  };
}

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

  /// Plans a version 2 candidate from a version 1 specification.
  Map<String, String> migrateToV2(
    String relativeSource,
    String relativeOutput,
  ) => migrate(relativeSource, relativeOutput, targetVersion: 2);

  /// Plans a create-only migration candidate outside the active catalog.
  Map<String, String> migrate(
    String relativeSource,
    String relativeOutput, {
    required int targetVersion,
  }) {
    if (targetVersion < 2 || targetVersion > 12) {
      throw const FormatException(
        'Expected feature migration target 2 through 12.',
      );
    }
    final parts = validateRelativePath(relativeOutput);
    if (parts.length >= 2 &&
        parts[0].toLowerCase() == '.devkit' &&
        parts[1].toLowerCase() == 'features') {
      throw const FormatException(
        'Choose a migration output outside the active feature catalog.',
      );
    }
    final source = _read(relativeSource);
    final sourceVersion = source.data['schema_version'] as int;
    if (sourceVersion >= targetVersion) {
      throw FormatException(switch (targetVersion) {
        2 => 'Migration requires a schema v1 source.',
        3 => 'Migration requires a schema v1 or v2 source.',
        4 => 'Migration requires a schema v1, v2 or v3 source.',
        5 => 'Migration requires a schema v1, v2, v3 or v4 source.',
        6 => 'Migration requires a schema v1, v2, v3, v4 or v5 source.',
        7 => 'Migration requires a schema v1 through v6 source.',
        8 => 'Migration requires a schema v1 through v7 source.',
        9 => 'Migration requires a schema v1 through v8 source.',
        10 => 'Migration requires a schema v1 through v9 source.',
        11 => 'Migration requires a schema v1 through v10 source.',
        _ => 'Migration requires a schema v1 through v11 source.',
      });
    }
    final candidate = _FeatureSpec.parse({
      ...source.data,
      'schema_version': targetVersion,
      if (sourceVersion == 1) ...{'profile': null, 'profile_version': null},
      if (targetVersion >= 3 && sourceVersion < 3) ...{
        'navigation': null,
        'permissions': null,
      },
      if (targetVersion >= 4 && sourceVersion < 4) 'apis': null,
      if (targetVersion >= 5 && sourceVersion < 5) 'business_rules': null,
      if (targetVersion >= 6 && sourceVersion < 6) 'related_features': null,
      if (targetVersion >= 7 && sourceVersion < 7) 'tests': null,
      if (targetVersion >= 8 && sourceVersion < 8) ...{
        'skill_versions': null,
        'rule_versions': null,
      },
      if (targetVersion >= 9 && sourceVersion < 9) 'presentation': null,
      if (targetVersion >= 10 && sourceVersion < 10) 'role_bindings': null,
      if (targetVersion >= 11 && sourceVersion < 11) ...{
        'pagination': null,
        'cache': null,
        'forms': null,
      },
      if (targetVersion == 12) ...{
        'design_requirements': null,
        'pending_implementation': null,
      },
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

  /// Reports the identity and fingerprint of an exact active feature capture.
  Map<String, Object?> captureIdentity(String scope, String name) {
    final captured = _captureActive(scope, name);
    return _identity(scope, name, captured.spec.path, captured.sha256);
  }

  /// Reads the specification and its fingerprint from one exact active capture.
  ({Map<String, dynamic> spec, String sha256}) captureSpecification(
    String scope,
    String name,
  ) {
    final captured = _captureActive(scope, name);
    return (
      spec: {...captured.spec.data, ...captured.spec.summary},
      sha256: captured.sha256,
    );
  }

  /// Selects a complete API binding from the same bytes used for provenance.
  ({Map<String, Object?> feature, String contract, String operation})
  captureApiBinding(String scope, String name, String binding) {
    final id = _identifier(binding, 'API binding id');
    final captured = _captureActive(scope, name);
    final selection = _selectApiBinding(captured.spec, id);
    return (
      feature: _identity(scope, name, captured.spec.path, captured.sha256),
      contract: selection.contract,
      operation: selection.operation,
    );
  }

  /// Selects preview inputs and provenance from a single exact feature capture.
  ({
    Map<String, Object?> feature,
    String? contract,
    String? operation,
    ({String title, String? subtitle})? presentation,
  })
  capturePreview(
    String scope,
    String name, {
    String? apiBinding,
    required bool useFeaturePresentation,
  }) {
    final id = apiBinding == null
        ? null
        : _identifier(apiBinding, 'API binding id');
    final captured = _captureActive(scope, name);
    final api = id == null ? null : _selectApiBinding(captured.spec, id);
    return (
      feature: _identity(scope, name, captured.spec.path, captured.sha256),
      contract: api?.contract,
      operation: api?.operation,
      presentation: useFeaturePresentation
          ? _listPresentation(captured.spec)
          : null,
    );
  }

  static ({String contract, String operation}) _selectApiBinding(
    _FeatureSpec spec,
    String id,
  ) {
    final apis = spec.data['apis'] as List<Map<String, String?>>?;
    final selected = apis?.where((entry) => entry['id'] == id).firstOrNull;
    final contract = selected?['contract'];
    final operation = selected?['operation'];
    if (contract == null || operation == null) {
      throw const FormatException(
        'Select a recorded API binding with both contract and operation.',
      );
    }
    return (contract: contract, operation: operation);
  }

  static ({String title, String? subtitle}) _listPresentation(
    _FeatureSpec spec,
  ) {
    final presentation = spec.data['presentation'] as Map<String, Object?>?;
    final title = presentation?['title_field'];
    if (presentation == null ||
        presentation['type'] != 'list' ||
        title is! String) {
      throw const FormatException(
        'Select an active feature with a recorded list title field.',
      );
    }
    final subtitle = presentation['subtitle_field'] as String?;
    final fields = presentation['fields'] as Map<String, Object?>?;
    if ([
      title,
      if (subtitle != null) subtitle,
    ].any((name) => (fields?[name] as Map?)?['visible'] == false)) {
      throw const FormatException(
        'Preview title and subtitle fields must be visible.',
      );
    }
    return (title: title, subtitle: subtitle);
  }

  ({_FeatureSpec spec, List<int> bytes, String sha256}) _captureActive(
    String scope,
    String name,
  ) {
    if (containsRecognizedCredential('$scope/$name')) {
      throw const FormatException('Select a safe feature identifier.');
    }
    final path = _storedPath(scope, name, exactPath: true);
    final captured = _capture(path, 'active feature specification');
    if (captured.spec.path != path) {
      throw const FormatException(
        'Stored feature scope and name must match its path.',
      );
    }
    return captured;
  }

  static Map<String, Object?> _identity(
    String scope,
    String name,
    String path,
    String sha256,
  ) => {'scope': scope, 'name': name, 'path': path, 'sha256': sha256};

  /// Reviews exact, local bytes for replacing an existing feature record.
  Map<String, Object?> previewEdit(
    String scope,
    String name,
    String candidatePath, {
    required Iterable<String> protectedPaths,
  }) => captureEdit(
    scope,
    name,
    candidatePath,
    protectedPaths: protectedPaths,
  ).evidence;

  /// Retains the same bytes used to validate and review a feature edit.
  ({
    Map<String, Object?> evidence,
    List<int> baselineBytes,
    List<int> candidateBytes,
  })
  captureEdit(
    String scope,
    String name,
    String candidatePath, {
    required Iterable<String> protectedPaths,
  }) {
    final path = _storedPath(scope, name, exactPath: true);
    final active = _capture(path, 'active feature specification');
    if (active.spec.path != path) {
      throw const FormatException(
        'Stored feature scope and name must match its path.',
      );
    }
    final candidate = _capture(candidatePath, 'feature edit candidate');
    if (candidate.spec.path != path) {
      throw const FormatException(
        'Feature edit candidate must have the selected scope and name.',
      );
    }
    final unchanged = active.sha256 == candidate.sha256;
    if (!unchanged &&
        ConfigEditWriter.forFeature(
          project,
          scope,
          name,
        ).protectsReplacement(protectedPaths)) {
      throw const FormatException(
        'The active feature specification or its recovery storage is protected.',
      );
    }
    final before = active.spec.data;
    final after = candidate.spec.data;
    final fields = {...before.keys, ...after.keys};
    final changed =
        fields
            .where(
              (field) =>
                  before.containsKey(field) != after.containsKey(field) ||
                  !sameProjectValue(before[field], after[field]),
            )
            .toList()
          ..sort();
    return (
      evidence: {
        'dry_run': true,
        'status': unchanged ? 'unchanged' : 'proposed',
        'scope': scope,
        'name': name,
        'path': path,
        'baseline_sha256': active.sha256,
        'candidate_sha256': candidate.sha256,
        'baseline_schema_version': before['schema_version'],
        'candidate_schema_version': after['schema_version'],
        'changed_fields': changed,
      },
      baselineBytes: active.bytes,
      candidateBytes: candidate.bytes,
    );
  }

  /// Finds compact recorded evidence for an exact name or scoped identity.
  Future<Map<String, Object?>> lookup(String query) async {
    final parts = query.split('/');
    if (parts.length > 2 ||
        !parts.every((part) => _name.matchAsPrefix(part)?.end == part.length)) {
      throw const FormatException(
        'Provide an exact feature name or SCOPE/NAME.',
      );
    }
    final entryName = '${parts.last}.yaml';
    final candidates = <Map<String, Object?>>[];
    final findings = <String, int>{};
    var remainingEntries = 4096;
    var remainingBytes = 64 * 1024 * 1024;
    void note(String status) =>
        findings.update(status, (count) => count + 1, ifAbsent: () => 1);

    Map<String, Object?> result({bool unavailable = false}) {
      final coverage = unavailable
          ? 'unavailable'
          : findings.isEmpty
          ? 'available'
          : 'partial';
      final match = unavailable
          ? 'not_evaluated'
          : switch (candidates.length) {
              0 => 'missing',
              1 => 'resolved',
              _ => 'ambiguous',
            };
      return {
        'status': coverage == 'available' ? match : coverage,
        'match': match,
        'query': query,
        'coverage': {
          'status': coverage,
          'scope': 'recorded_feature_catalog',
          'finding_counts': {
            for (final key in findings.keys.toList()..sort())
              key: findings[key],
          },
        },
        'candidates': candidates,
        'limitations': [
          'The query reads matching records in the scoped feature catalog.',
          'Recorded specifications describe intent and leave implementation and verification pending.',
          'The query is bounded to 4,096 directory entries and 64 MiB of observed record sizes.',
        ],
      };
    }

    Future<List<String>?> entries(String path) async {
      final children = await Directory(path)
          .list(followLinks: false)
          .take(remainingEntries + 1)
          .map((entry) => p.basename(entry.path))
          .toList();
      if (children.length > remainingEntries) {
        note('entry_budget_exceeded');
        return null;
      }
      remainingEntries -= children.length;
      return children..sort();
    }

    final List<String>? scopes;
    try {
      final root = project.resolve(_directory);
      final type = FileSystemEntity.typeSync(root, followLinks: false);
      if (type == FileSystemEntityType.notFound) return result();
      if (type != FileSystemEntityType.directory) {
        note('catalog_unavailable');
        return result(unavailable: true);
      }
      scopes = await entries(root);
    } on FormatException {
      note('catalog_unavailable');
      return result(unavailable: true);
    } on FileSystemException {
      note('catalog_unavailable');
      return result(unavailable: true);
    }
    if (scopes == null) return result();

    for (final scope in scopes) {
      if (!_name.hasMatch(scope) || parts.length == 2 && scope != parts.first) {
        continue;
      }
      final List<String>? names;
      try {
        names = await entries(project.resolve('$_directory/$scope'));
      } on FormatException {
        note('unavailable_scope');
        continue;
      } on FileSystemException {
        note('unavailable_scope');
        continue;
      }
      if (names == null) break;
      if (!names.contains(entryName)) continue;
      try {
        final path = project.resolve('$_directory/$scope/$entryName');
        final stat = FileStat.statSync(path);
        if (stat.type != FileSystemEntityType.file ||
            stat.size > maxProjectDocumentBytes) {
          note('invalid_record');
          continue;
        }
        if (stat.size > remainingBytes) {
          note('record_budget_exceeded');
          break;
        }
        remainingBytes -= stat.size;
        final spec = _readStored(scope, parts.last);
        final validation = spec.validation('stored');
        candidates.add({
          'id': '$scope/${parts.last}',
          ...spec.summary,
          'schema_version': validation['schema_version'],
          'counts': {
            for (final key in [
              'requirements',
              'acceptance',
              'unknowns',
              'pending_enhancements',
            ])
              key: validation[key],
          },
        });
      } on FormatException {
        note('invalid_record');
      } on FileSystemException {
        note('invalid_record');
      }
    }
    return result();
  }

  /// Checks a draft with the same schema validation used by import.
  Map<String, Object?> validateDraft(String relativeSource) =>
      _read(relativeSource).validation('draft');

  /// Validates and fingerprints the exact bytes selected for feature generation.
  Map<String, Object?> captureDraft(String relativeSource) {
    if (containsRecognizedCredential(relativeSource)) {
      throw const FormatException('Select a safe feature specification path.');
    }
    final captured = _capture(relativeSource, 'feature specification draft');
    return {
      ...captured.spec.validation('draft'),
      'path': relativeSource,
      'sha256': captured.sha256,
    };
  }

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
    final expected = _storedPath(scope, name, exactPath: exactPath);
    final spec = _read(expected);
    if (spec.path != expected) {
      throw const FormatException(
        'Stored feature scope and name must match its path.',
      );
    }
    return spec;
  }

  String _storedPath(String scope, String name, {required bool exactPath}) {
    _identifier(scope, 'scope');
    _identifier(name, 'name');
    final path = '$_directory/$scope/$name.yaml';
    if (exactPath && !_hasExactStoredPath(path, scope)) {
      throw const FormatException('Exact stored feature path was not found.');
    }
    return path;
  }

  ({_FeatureSpec spec, List<int> bytes, String sha256}) _capture(
    String path,
    String label,
  ) {
    final invalid = FormatException('Could not capture a valid $label.');
    try {
      final snapshot = readSnapshotRecord(
        project,
        path,
        (bytes) => {
          'bytes': bytes,
          'spec': _FeatureSpec.parse(
            decodeProjectYamlObject(bytes, label, boundExpandedText: true),
          ),
        },
        invalid,
      );
      return (
        spec: snapshot.record['spec'] as _FeatureSpec,
        bytes: snapshot.record['bytes'] as List<int>,
        sha256: snapshot.sha256,
      );
    } on YamlException {
      throw invalid;
    }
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
    if (schema is! int || schema < 1 || schema > 12) {
      throw const FormatException(
        'Expected feature schema_version: 1 through 12.',
      );
    }
    _checkFields(input, {
      ...fields,
      if (schema >= 2) ...{'profile', 'profile_version'},
      if (schema >= 3) ...{'navigation', 'permissions'},
      if (schema >= 4) 'apis',
      if (schema >= 5) 'business_rules',
      if (schema >= 6) 'related_features',
      if (schema >= 7) 'tests',
      if (schema >= 8) ...{'skill_versions', 'rule_versions'},
      if (schema >= 9) 'presentation',
      if (schema >= 10) 'role_bindings',
      if (schema >= 11) ...{'pagination', 'cache', 'forms'},
      if (schema == 12) ...{'design_requirements', 'pending_implementation'},
    }, 'feature specification');
    final name = FeatureService._identifier(input['name'], 'name');
    final scope = FeatureService._identifier(input['scope'], 'scope');
    // Check platform-specific reserved names before returning any plan.
    validateRelativePath('${FeatureService._directory}/$scope/$name.yaml');

    return _FeatureSpec({
      'schema_version': schema,
      'name': name,
      'scope': scope,
      'type': FeatureService._identifier(input['type'], 'type'),
      if (schema >= 2) ..._profileProvenance(input),
      'requirements': _texts(
        input['requirements'],
        'requirements',
        required: true,
      ),
      'acceptance': _texts(input['acceptance'], 'acceptance', required: true),
      'unknowns': _texts(input['unknowns'], 'unknowns'),
      'pending_enhancements': _enhancements(input['pending_enhancements']),
      'design_refs': _designRefs(input['design_refs']),
      if (schema >= 3) ...{
        'navigation': _requirements(input, 'navigation', 'destination'),
        'permissions': _requirements(input, 'permissions', 'requirement'),
      },
      if (schema >= 4) 'apis': _apiBindings(input),
      if (schema >= 5)
        'business_rules': _requirements(input, 'business_rules', 'requirement'),
      if (schema >= 6) 'related_features': _relatedFeatures(input),
      if (schema >= 7) 'tests': _requirements(input, 'tests', 'requirement'),
      if (schema >= 8) ...{
        'skill_versions': _guidanceVersions(
          input,
          'skill_versions',
          skill: true,
        ),
        'rule_versions': _guidanceVersions(
          input,
          'rule_versions',
          skill: false,
        ),
      },
      if (schema >= 9) 'presentation': _presentation(input),
      if (schema >= 10) 'role_bindings': _roleBindings(input),
      if (schema >= 11) ...{
        'pagination': _pagination(input),
        'cache': _requirements(input, 'cache', 'requirement'),
        'forms': _requirements(input, 'forms', 'requirement'),
      },
      if (schema == 12) ...{
        'design_requirements': _designRequirements(input),
        'pending_implementation': _requirements(
          input,
          'pending_implementation',
          'requirement',
        ),
      },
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
    if (data.containsKey('profile')) ...{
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
    for (final field in [
      'navigation',
      'permissions',
      'apis',
      'business_rules',
      'related_features',
      'tests',
      'skill_versions',
      'rule_versions',
      'role_bindings',
      'pagination',
      'cache',
      'forms',
      'design_requirements',
      'pending_implementation',
    ])
      if (data.containsKey(field))
        field: featureRequirementEvidence(
          data[field] as List<Map<String, String?>>?,
        ),
    if (data.containsKey('presentation'))
      'presentation': featurePresentationEvidence(
        data['presentation'] as Map<String, Object?>?,
      ),
  };

  static List<Map<String, String?>>? _designRequirements(
    Map<String, dynamic> input,
  ) {
    final entries = _requirements(
      input,
      'design_requirements',
      'role',
      extraDetail: 'requirement',
    );
    if (entries == null) return null;
    for (final entry in entries) {
      if (entry['role'] case final String role) {
        FeatureService._identifier(role, 'design requirement role');
      }
    }
    return entries;
  }

  static List<Map<String, String?>>? _pagination(Map<String, dynamic> input) {
    final entries = _requirements(
      input,
      'pagination',
      'mode',
      extraDetail: 'api_binding',
    );
    if (entries == null) return null;
    for (final entry in entries) {
      final mode = entry['mode'];
      if (mode != null && !const {'cursor', 'offset', 'page'}.contains(mode)) {
        throw const FormatException(
          'Expected pagination mode cursor, offset, page or null.',
        );
      }
      if (entry['api_binding'] case final String binding) {
        FeatureService._identifier(binding, 'pagination API binding id');
      }
    }
    return entries;
  }

  static List<Map<String, String?>>? _roleBindings(Map<String, dynamic> input) {
    if (!input.containsKey('role_bindings')) {
      throw const FormatException(
        'Specify role_bindings or use null for unknown.',
      );
    }
    final value = input['role_bindings'];
    if (value == null) return null;
    final ids = <String>{};
    final bindings = <Map<String, String?>>[];
    for (final entry in _objects(value, 'role_bindings')) {
      _checkFields(entry, const {'id', 'role', 'contract_id'}, 'role binding');
      final id = FeatureService._identifier(entry['id'], 'role binding id');
      if (!ids.add(id)) {
        throw const FormatException('Role binding ids must be unique.');
      }
      if (!entry.containsKey('role') || !entry.containsKey('contract_id')) {
        throw const FormatException(
          'Specify role and contract_id or use null for unknown.',
        );
      }
      final role = entry['role'];
      final roleName = role == null ? null : _text(role, 'infrastructure role');
      if (roleName != null &&
          (roleName.trim() != roleName ||
              _controlCharacters.hasMatch(roleName))) {
        throw const FormatException(
          'Expected an exact infrastructure role name.',
        );
      }
      final contract = entry['contract_id'];
      bindings.add({
        'id': id,
        'role': roleName,
        'contract_id': contract == null ? null : _roleContractId(contract),
      });
    }
    return bindings;
  }

  static final _controlCharacters = RegExp(r'[\x00-\x1f\x7f-\x9f]');
  static final _publicSymbolName = RegExp(
    r'^[\p{L}$][\p{L}\p{N}_$]*=?$',
    unicode: true,
  );
  static final _packageName = RegExp(r'^[a-z_][a-z0-9_]*$');

  static String _roleContractId(Object? value) {
    final id = _text(value, 'role binding contract_id');
    const invalid = FormatException(
      'Expected an exact package or project Dart contract identity.',
    );
    final separator = id.lastIndexOf('#');
    if (separator == -1 || _controlCharacters.hasMatch(id)) throw invalid;
    final library = id.substring(0, separator);
    final symbol = id.substring(separator + 1);
    if (_publicSymbolName.stringMatch(symbol) != symbol) throw invalid;
    final String path;
    if (library.startsWith('project:')) {
      path = library.substring('project:'.length);
    } else if (library.startsWith('package:')) {
      final uri = Uri.tryParse(library);
      if (uri == null ||
          uri.hasAuthority ||
          uri.hasQuery ||
          uri.hasFragment ||
          uri.toString() != library ||
          uri.pathSegments.length < 2 ||
          !_packageName.hasMatch(uri.pathSegments.first) ||
          uri.pathSegments.any((segment) => segment.contains('/'))) {
        throw invalid;
      }
      path = uri.pathSegments.join('/');
    } else {
      throw invalid;
    }
    if (!path.endsWith('.dart') || _controlCharacters.hasMatch(path)) {
      throw invalid;
    }
    try {
      validateRelativePath(path);
    } on FormatException {
      throw invalid;
    }
    return id;
  }

  static Map<String, Object?>? _presentation(Map<String, dynamic> input) {
    if (!input.containsKey('presentation')) {
      throw const FormatException(
        'Specify presentation or use null for unknown.',
      );
    }
    final presentation = input['presentation'];
    if (presentation == null) return null;
    if (presentation is! Map || !presentation.containsKey('type')) {
      throw const FormatException(
        'Expected a presentation mapping with a type or null type.',
      );
    }
    const displayFields = ['title_field', 'subtitle_field', 'image_field'];
    _checkFields(presentation, {
      'type',
      ...displayFields,
      'fields',
    }, 'presentation');
    final type = presentation['type'];
    return {
      'type': type == null
          ? null
          : FeatureService._identifier(type, 'presentation type'),
      for (final field in displayFields)
        if (presentation.containsKey(field))
          field: presentation[field] == null
              ? null
              : _presentationFieldName(presentation[field]),
      if (presentation.containsKey('fields'))
        'fields': _presentationFields(presentation['fields']),
    };
  }

  static Map<String, Object?>? _presentationFields(Object? value) {
    if (value == null) return null;
    if (value is! Map) {
      throw const FormatException('Presentation fields must be a mapping.');
    }
    return {
      for (final MapEntry(key: field, value: options) in value.entries)
        _presentationFieldName(field): _presentationFieldOptions(options),
    };
  }

  static String _presentationFieldName(Object? value) {
    final name = _text(value, 'presentation field name');
    if (name.length > 256 || _displayFieldName.stringMatch(name) != name) {
      throw const FormatException('Expected a safe presentation field name.');
    }
    return name;
  }

  static final _displayFieldName = RegExp(
    r'^[\p{L}\p{N}_][\p{L}\p{N}_. -]*$',
    unicode: true,
  );

  static Map<String, Object?>? _presentationFieldOptions(Object? value) {
    if (value == null) return null;
    if (value is! Map || value.isEmpty) {
      throw const FormatException(
        'Expected a nonempty presentation field options mapping or null.',
      );
    }
    const identifiers = ['format', 'component'];
    _checkFields(value, {
      ...identifiers,
      'visible',
    }, 'presentation field options');
    final visible = value['visible'];
    if (visible != null && visible is! bool) {
      throw const FormatException(
        'Presentation field visibility must be boolean or null.',
      );
    }
    return {
      for (final option in identifiers)
        if (value.containsKey(option))
          option: value[option] == null
              ? null
              : FeatureService._identifier(
                  value[option],
                  'presentation field $option',
                ),
      if (value.containsKey('visible')) 'visible': visible,
    };
  }

  static List<Map<String, String?>>? _guidanceVersions(
    Map<String, dynamic> input,
    String section, {
    required bool skill,
  }) {
    final acceptsId = skill
        ? GuidanceService.isSkillName
        : GuidanceService.isRuleId;
    final acceptsVersion = skill
        ? GuidanceService.isManagedSkillVersion
        : isExactSemanticVersion;
    final entries = _requirements(
      input,
      section,
      'version',
      parseId: (value, field) {
        final id = _text(value, field);
        if (!acceptsId(id)) throw FormatException('Expected a valid $field.');
        if (skill) validateRelativePath('$id/SKILL.md');
        return id;
      },
    );
    if (entries == null) return null;
    for (final entry in entries) {
      final version = entry['version'];
      if (version != null && !acceptsVersion(version)) {
        throw FormatException('Expected an exact semantic $section version.');
      }
    }
    return entries;
  }

  static List<Map<String, String?>>? _relatedFeatures(
    Map<String, dynamic> input,
  ) {
    final entries = _requirements(input, 'related_features', 'feature');
    if (entries == null) return null;
    for (final entry in entries) {
      final feature = entry['feature'];
      if (feature == null) continue;
      final parts = feature.split('/');
      if (parts.length != 2 ||
          !parts.every(
            (part) =>
                FeatureService._name.matchAsPrefix(part)?.end == part.length,
          )) {
        throw const FormatException('Expected a related feature SCOPE/NAME.');
      }
      validateRelativePath('${FeatureService._directory}/$feature.yaml');
    }
    return entries;
  }

  static List<Map<String, String?>>? _apiBindings(Map<String, dynamic> input) {
    if (!input.containsKey('apis')) {
      throw const FormatException('Specify apis or use null for unknown.');
    }
    final value = input['apis'];
    if (value == null) return null;
    final ids = <String>{};
    final bindings = <Map<String, String?>>[];
    for (final entry in _objects(value, 'apis')) {
      _checkFields(entry, const {'id', 'contract', 'operation'}, 'API binding');
      final id = FeatureService._identifier(entry['id'], 'API binding id');
      if (!ids.add(id)) {
        throw const FormatException('API binding ids must be unique.');
      }
      if (!entry.containsKey('contract') || !entry.containsKey('operation')) {
        throw const FormatException(
          'Specify API binding contract and operation or use null for unknown.',
        );
      }
      final contract = entry['contract'];
      if (contract != null) {
        if (contract is! String ||
            contract.length > 128 ||
            containsRecognizedCredential(contract)) {
          throw const FormatException(
            'Expected a safe API binding contract ID.',
          );
        }
        ContractCatalog.pathFor(contract);
      }
      final operation = entry['operation'];
      if (operation != null &&
          (operation is! String ||
              !ContractCatalog.isFixtureOperationId(operation) ||
              operation.trim() != operation ||
              operation.contains('://'))) {
        throw const FormatException(
          'Expected a safe API binding operation ID.',
        );
      }
      bindings.add({
        'id': id,
        'contract': contract as String?,
        'operation': operation as String?,
      });
    }
    return bindings;
  }

  static Map<String, String?> _profileProvenance(Map<String, dynamic> input) {
    if (!input.containsKey('profile') ||
        !input.containsKey('profile_version')) {
      throw FormatException(
        'Feature schema version ${input['schema_version']} requires profile '
        'and profile_version. '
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

  static List<Map<String, String?>>? _requirements(
    Map<String, dynamic> input,
    String section,
    String detail, {
    String? extraDetail,
    String Function(Object?, String) parseId = FeatureService._identifier,
  }) {
    if (!input.containsKey(section)) {
      throw FormatException('Specify $section or use null for unknown.');
    }
    final value = input[section];
    if (value == null) return null;

    final navigation = section == 'navigation';
    final details = [detail, if (extraDetail != null) extraDetail];
    final fields = {'id', if (navigation) 'kind', ...details};
    final ids = <String>{};
    final entries = <Map<String, String?>>[];
    for (final entry in _objects(value, section)) {
      _checkFields(entry, fields, section);
      final id = parseId(entry['id'], '$section id');
      if (!ids.add(id)) throw FormatException('$section ids must be unique.');
      final kind = entry['kind'];
      if (navigation &&
          (kind is! String ||
              !const {'entry', 'transition', 'post_success'}.contains(kind))) {
        throw const FormatException(
          'Navigation kind must be entry, transition or post_success.',
        );
      }
      for (final field in details) {
        if (!entry.containsKey(field)) {
          throw FormatException(
            'Specify $section $field or use null for unknown.',
          );
        }
      }
      entries.add({
        'id': id,
        if (navigation) 'kind': kind as String,
        for (final field in details)
          field: entry[field] == null
              ? null
              : _text(entry[field], '$section $field'),
      });
    }
    return entries;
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
