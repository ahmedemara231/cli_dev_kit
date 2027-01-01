import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'generation.dart';
import 'guidance.dart';
import 'infrastructure.dart' show normalizeProfileRoles;
import 'maintenance.dart';
import 'project.dart';
import 'rule_catalog.dart';
import 'security.dart' show containsRecognizedCredential;
import 'semantic_version.dart';

/// Validates logical references only. The project can supply their definitions
/// and generation checks the selected roles against discovered widget contracts.
Map<String, Map<String, String>> normalizeApiWidgetRoles(Object? value) {
  const slots = {
    'list': {'loading', 'empty', 'error', 'retry'},
    'form': {'submitting', 'error', 'success', 'submit'},
  };
  const invalid = FormatException('Invalid api_widget_roles configuration.');
  if (value is! Map) throw invalid;
  final controls = RegExp(r'[\x00-\x1f\x7f-\x9f\u2028-\u202e\u2066-\u2069]');
  final result = <String, Map<String, String>>{};
  for (final MapEntry(key: kind, value: selections) in value.entries) {
    final allowed = slots[kind];
    if (kind is! String || allowed == null || selections is! Map) throw invalid;
    final roles = <String, String>{};
    for (final MapEntry(key: slot, value: role) in selections.entries) {
      if (slot is! String ||
          !allowed.contains(slot) ||
          role is! String ||
          role.isEmpty ||
          role.trim() != role ||
          controls.hasMatch(role) ||
          containsRecognizedCredential(role)) {
        throw invalid;
      }
      roles[slot] = role;
    }
    result[kind] = roles;
  }
  return result;
}

/// Catalogs declarative profiles installed in the selected project.
final class ProfileCatalog {
  ProfileCatalog(this.project);

  final Project project;

  static const _directory = '.devkit/profiles';
  static final _id = profileIdentifierPattern;

  /// Plans an explicitly named local profile manifest for later import.
  Map<String, String> createManifest(String id, String version, String output) {
    _validateManifestOutput(output);
    final manifest = _parse({
      'schema_version': 1,
      'id': id,
      'version': version,
    });
    return {output: _encodeManifest(manifest)};
  }

  /// Plans a portable manifest for one exact installed catalog record.
  Map<String, String> exportManifest(String id, String version, String output) {
    _validateManifestOutput(output);
    if (output.toLowerCase().startsWith('$_directory/')) {
      throw const FormatException(
        'Export outside the installed profile catalog.',
      );
    }
    final manifest = normalizeProjectDocument(
      _load(id, version, maxBytes: maxProjectDocumentBytes),
    );
    final content = _encodeManifest(manifest);
    if (utf8.encode(content).length > maxProjectDocumentBytes) {
      throw const FormatException(
        'Export exceeds the profile import size limit.',
      );
    }
    return {output: content};
  }

  void _validateManifestOutput(String output) {
    const extensions = {'.yaml', '.yml', '.json'};
    if (!extensions.contains(p.posix.extension(output).toLowerCase())) {
      throw const FormatException(
        'Choose a YAML or JSON profile manifest output.',
      );
    }
    project.resolve(output);
  }

  static String _encodeManifest(Map<String, dynamic> manifest) =>
      '${const JsonEncoder.withIndent('  ').convert(manifest)}\n';

  /// Validates a local YAML or JSON manifest and plans an immutable record.
  Map<String, String> importProfile(String relativeSource) {
    final source = _regularFile(relativeSource);
    final Map<String, dynamic> document;
    try {
      document = readYamlObject(source);
    } on YamlException {
      throw const FormatException('Invalid profile manifest YAML or JSON.');
    }
    final manifest = _parse(document);
    final path = _path(manifest['id'] as String, manifest['version'] as String);
    project.resolve(path);
    return {path: _encodeManifest(manifest)};
  }

  /// Checks the exact profile member without installing or selecting it.
  Map<String, Object?> bundleManifestEvidence(List<int> bytes) {
    final (:id, :version, :destination, :sdk, normalized: _) = bundleManifest(
      bytes,
    );
    final absolute = project.resolve(destination);
    final occupied =
        FileSystemEntity.typeSync(absolute, followLinks: false) !=
        FileSystemEntityType.notFound;
    return {
      'id': id,
      'version': version,
      'destination': destination,
      'destination_status': occupied ? 'occupied' : 'available',
      ...sdk,
    };
  }

  /// Validates a bundle's profile and identifies its exact catalog record.
  ({
    String id,
    String version,
    String destination,
    String normalized,
    Map<String, Object?> sdk,
  })
  bundleManifest(List<int> bytes) {
    final manifest = _parse(
      decodeProjectYamlObject(
        bytes,
        'Profile bundle member',
        boundExpandedText: true,
      ),
    );
    final id = manifest['id'] as String;
    final version = manifest['version'] as String;
    return (
      id: id,
      version: version,
      destination: _path(id, version),
      normalized: _encodeManifest(manifest),
      sdk: _manifestSdkEvidence(manifest),
    );
  }

  /// Lists installed profiles in lexical identifier and version order.
  List<Map<String, Object?>> list() {
    final root = project.resolve(_directory);
    if (FileSystemEntity.typeSync(root, followLinks: false) ==
        FileSystemEntityType.notFound) {
      return [];
    }

    final entries = <Map<String, Object?>>[];
    for (final id in _entries(root).where(_id.hasMatch)) {
      for (final file in _entries(project.resolve('$_directory/$id'))) {
        if (!file.endsWith('.json')) continue;
        final version = p.basenameWithoutExtension(file);
        if (!isExactSemanticVersion(version)) continue;
        final profile = load(id, version);
        entries.add({
          'id': id,
          'version': version,
          'path': _path(id, version),
          if (profile.containsKey('description'))
            'description': profile['description'],
        });
      }
    }
    return entries;
  }

  /// Observes exact installed identities for init without choosing a profile.
  Future<Map<String, Object?>> initializationEvidence() async {
    const limit = 128;
    const unavailable = {'status': 'unavailable'};
    const limited = {
      'status': 'unavailable',
      'reason': 'catalog_limit',
      'limit': limit,
    };
    final profiles = <Map<String, String>>[];
    var remaining = limit;
    var skipped = 0;

    Future<List<FileSystemEntity>?> entries(String relative) async {
      final directory = Directory(project.resolve(relative));
      final found = await directory
          .list(followLinks: false)
          .take(remaining + 1)
          .toList();
      if (found.length > remaining) return null;
      remaining -= found.length;
      return found..sort((a, b) => a.path.compareTo(b.path));
    }

    try {
      final root = project.resolve(_directory);
      if (FileSystemEntity.typeSync(root, followLinks: false) ==
          FileSystemEntityType.notFound) {
        return const {'status': 'missing'};
      }
      final identifiers = await entries(_directory);
      if (identifiers == null) return limited;
      for (final entry in identifiers) {
        final id = p.basename(entry.path);
        if (id.length > 64 || !_id.hasMatch(id)) continue;
        if (entry is! Directory) {
          skipped++;
          continue;
        }
        final List<FileSystemEntity>? records;
        try {
          records = await entries('$_directory/$id');
        } on FormatException {
          skipped++;
          continue;
        } on FileSystemException {
          skipped++;
          continue;
        }
        if (records == null) return limited;
        for (final record in records) {
          if (!record.path.endsWith('.json')) continue;
          final version = p.basenameWithoutExtension(record.path);
          if (version.length > 128 || !isExactSemanticVersion(version)) {
            continue;
          }
          try {
            _load(id, version, maxBytes: 64 * 1024);
            profiles.add({'id': id, 'version': version});
          } on FormatException {
            skipped++;
          } on FileSystemException {
            skipped++;
          } on StackOverflowError {
            skipped++;
          }
        }
      }
    } on FormatException {
      return unavailable;
    } on FileSystemException {
      return unavailable;
    }
    return {
      'status': skipped == 0 ? 'available' : 'partial',
      'profiles': profiles,
      'skipped': skipped,
    };
  }

  /// Loads and validates a record at the exact requested identifier and version.
  Map<String, dynamic> load(String id, String version) => _load(id, version);

  String exactRecordPath(String id, String version) =>
      _path(_profileId(id), _version(version));

  Map<String, dynamic> _load(String id, String version, {int? maxBytes}) {
    final path = exactRecordPath(id, version);
    final file = _regularFile(path);
    final Map<String, dynamic> manifest;
    try {
      manifest = _parse(_readRecord(file, maxBytes: maxBytes));
    } on FormatException catch (error) {
      throw FormatException('Invalid profile at $path. ${error.message}');
    }
    if (manifest['id'] != id || manifest['version'] != version) {
      throw FormatException(
        'Profile identity at $path must be $id@$version. '
        'Found ${manifest['id']}@${manifest['version']}.',
      );
    }
    return manifest;
  }

  /// Compares two exact versions without exposing manifest contents.
  Map<String, Object?> diff(String id, String before, String after) {
    final profileId = _profileId(id);
    final beforeVersion = _version(before);
    final afterVersion = _version(after);
    try {
      final baseline = _load(
        profileId,
        beforeVersion,
        maxBytes: maxProjectDocumentBytes,
      );
      final candidate = _load(
        profileId,
        afterVersion,
        maxBytes: maxProjectDocumentBytes,
      );
      final fields = <String, Object?>{
        for (final key in [
          'description',
          'dart_sdk',
          'flutter_sdk',
          'generators',
          'infrastructure_roles',
          'api_widget_roles',
          'rules',
          'protected_paths',
        ])
          if (!sameProjectValue(baseline[key], candidate[key]))
            key: !baseline.containsKey(key)
                ? 'added'
                : !candidate.containsKey(key)
                ? 'removed'
                : 'changed',
      };
      return {
        'id': profileId,
        'before': {
          'version': beforeVersion,
          'path': _path(profileId, beforeVersion),
        },
        'after': {
          'version': afterVersion,
          'path': _path(profileId, afterVersion),
        },
        'status': fields.isEmpty ? 'equivalent' : 'changed',
        'fields': fields,
        if (fields.containsKey('generators'))
          'generators': _diffNames(
            _generatorMap(baseline['generators']),
            _generatorMap(candidate['generators']),
          ),
        if (fields.containsKey('infrastructure_roles'))
          'infrastructure_roles': _diffNames(
            baseline['infrastructure_roles'] as Map<String, Object?>? ??
                const {},
            candidate['infrastructure_roles'] as Map<String, Object?>? ??
                const {},
          ),
        if (fields.containsKey('api_widget_roles'))
          'api_widget_roles': _diffNames(
            _widgetSlots(baseline),
            _widgetSlots(candidate),
          ),
        if (fields.containsKey('rules'))
          'rules': _diffNames(
            _groupRules(baseline['rules']),
            _groupRules(candidate['rules']),
          ),
      };
    } on FormatException {
      throw const FormatException(
        'Could not compare the exact installed profile records.',
      );
    } on FileSystemException {
      throw const FormatException(
        'Could not read the exact installed profile records.',
      );
    } on StackOverflowError {
      throw const FormatException(
        'An installed profile record is nested too deeply.',
      );
    }
  }

  static Map<String, String> _widgetSlots(Map<String, dynamic> manifest) {
    final roles =
        manifest['api_widget_roles'] as Map<String, Map<String, String>>?;
    return {
      if (roles != null)
        for (final kind in roles.entries)
          for (final slot in kind.value.entries)
            '${kind.key}.${slot.key}': slot.value,
    };
  }

  Map<String, List<Map<String, dynamic>>> _groupRules(Object? value) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final rule in _ruleList(value)) {
      groups.putIfAbsent(rule['id'] as String, () => []).add(rule);
    }
    return groups;
  }

  static Map<String, List<String>> _diffNames(
    Map<String, Object?> before,
    Map<String, Object?> after,
  ) {
    final names = {...before.keys, ...after.keys}.toList()..sort();
    return {
      'added': names.where((name) => !before.containsKey(name)).toList(),
      'removed': names.where((name) => !after.containsKey(name)).toList(),
      'changed': [
        for (final name in names)
          if (before.containsKey(name) &&
              after.containsKey(name) &&
              !sameProjectValue(before[name], after[name]))
            name,
      ],
    };
  }

  Map<String, Object?> sdkEvidence(String id, String version) =>
      _manifestSdkEvidence(load(id, version));

  // A bundle under review may differ from an installed record with the same
  // identity. Always evaluate the constraints on the exact parsed manifest.
  Map<String, Object?> _manifestSdkEvidence(Map<String, Object?> manifest) {
    final dart = manifest['dart_sdk'];
    final flutter = manifest['flutter_sdk'];
    final flutterVersion = flutter == null
        ? null
        : MaintenanceService(project).flutterSdkEvidence()['flutter_version']
              as String?;
    return {
      if (dart != null) 'dart_sdk': Project.dartSdkConstraintEvidence(dart),
      if (flutter != null)
        'flutter_sdk': {
          ...Project.sdkConstraintEvidence(flutter, flutterVersion),
          if (flutterVersion != null) 'cached_version': flutterVersion,
        },
    };
  }

  /// Validates the active profile or an exact installed profile in place.
  ///
  /// The active profile includes project overrides. When an [id] and [version]
  /// are supplied, only that catalog record is loaded.
  Map<String, Object?> validate({String? id, String? version}) {
    if (id != null || version != null) {
      if (id == null || version == null) {
        throw const FormatException(
          'Supply both a profile identifier and an exact version.',
        );
      }
      final sdk = sdkEvidence(id, version);
      return {
        'valid': true,
        'id': id,
        'version': version,
        'source': 'catalog',
        ...sdk,
      };
    }

    try {
      final config = project.config(required: false);
      final effective = effectiveConfig(config);
      GenerationService(project.root, effective);
      GuidanceService(project.root, effective).listRules();
      final active = config['profile'] ?? 'minimal';
      final pin = config['profile_version'];
      final sdk = pin is String
          ? sdkEvidence(_profileId(active), pin)
          : const <String, Object?>{};
      return {
        'valid': true,
        'id': active,
        'version': pin,
        'source': pin != null
            ? 'catalog'
            : active == 'minimal'
            ? 'built-in'
            : 'project',
        ...sdk,
      };
    } on YamlException {
      throw const FormatException('Invalid YAML syntax in $configurationFile.');
    } on FormatException catch (error) {
      throw FormatException(
        'Invalid active profile for $configurationFile. ${error.message}',
      );
    }
  }

  /// Applies explicit local profile and rule pins to configuration in memory.
  ///
  /// Project generator and rule definitions replace profile definitions of the
  /// same identifier. API widget roles override individual slots. Protected
  /// paths from both scopes always apply.
  Map<String, dynamic> effectiveConfig(Map<String, dynamic> projectConfig) {
    final widgetRoles = projectConfig.containsKey('api_widget_roles')
        ? normalizeApiWidgetRoles(projectConfig['api_widget_roles'])
        : const <String, Map<String, String>>{};
    final profilePinned = projectConfig.containsKey('profile_version');
    final pins = projectConfig.containsKey('rule_versions')
        ? projectConfig['rule_versions']
        : const <String, dynamic>{};
    if (pins is! Map<String, dynamic>) {
      throw const FormatException(
        'rule_versions must map IDs to exact versions.',
      );
    }
    if (!profilePinned && pins.isEmpty) return projectConfig;
    final manifest = profilePinned
        ? load(
            _profileId(projectConfig['profile']),
            _version(projectConfig['profile_version']),
          )
        : null;
    final generators = manifest == null
        ? null
        : {
            ..._generatorMap(manifest['generators']),
            ..._generatorMap(projectConfig['generators']),
          };
    final inline = _ruleList(projectConfig['rules']);
    final inlineIds = {for (final rule in inline) rule['id'] as String};
    final rules = <String, Map<String, dynamic>>{
      for (final rule in _ruleList(manifest?['rules']))
        rule['id'] as String: rule,
      for (final rule in inline) rule['id'] as String: rule,
    };
    final catalog = RuleCatalog(project);
    for (final MapEntry(key: id, value: version) in pins.entries) {
      if (inlineIds.contains(id)) {
        throw const FormatException(
          'A project rule has both an inline definition and a managed version pin.',
        );
      }
      if (version is! String || !isExactSemanticVersion(version)) {
        throw const FormatException('Expected an exact managed rule version.');
      }
      final record = catalog.inspect(id, version);
      rules[id] = record['rule'] as Map<String, dynamic>;
    }

    return {
      ...projectConfig,
      if (generators != null) 'generators': generators,
      if (manifest?['infrastructure_roles'] case final Map defaults)
        'infrastructure_roles': _mergeRoles(defaults, projectConfig),
      if (manifest?['api_widget_roles']
          case final Map<String, Map<String, String>> defaults)
        'api_widget_roles': {
          ...defaults,
          for (final entry in widgetRoles.entries)
            entry.key: {...?defaults[entry.key], ...entry.value},
        },
      'rules': rules.values.toList(),
      if (manifest != null)
        'protected_paths': [
          ...stringList(manifest['protected_paths'], 'protected_paths'),
          ..._protectedPaths(projectConfig['protected_paths']),
        ],
    };
  }

  // Project selectors replace a complete identity. Never retain an old
  // source or library URI when the project remaps a role to another type.
  Map<String, dynamic> _mergeRoles(Map defaults, Map<String, dynamic> config) {
    final roles = Map<String, dynamic>.from(defaults);
    if (!config.containsKey('infrastructure_roles')) return roles;
    final local = normalizeProfileRoles(config['infrastructure_roles']);
    for (final entry in local.entries) {
      final inherited = defaults[entry.key] as Map?;
      roles[entry.key] = {
        for (final key in [
          'required_methods',
          'required_static_fields',
          'required_variable_type',
        ])
          if (inherited?[key] case final requirement?) key: requirement,
        ...entry.value,
      };
    }
    // A local member requirement may conflict with a pinned variable role.
    return normalizeProfileRoles(roles);
  }

  Map<String, dynamic> _parse(Map<String, dynamic> document) {
    _checkFields(document, const {
      'schema_version',
      'id',
      'version',
      'description',
      'dart_sdk',
      'flutter_sdk',
      'generators',
      'infrastructure_roles',
      'api_widget_roles',
      'rules',
      'protected_paths',
    }, 'profile manifest');
    final schema = document['schema_version'];
    if (schema is! int || schema != 1) {
      throw const FormatException('Expected profile schema_version: 1.');
    }
    final id = _profileId(document['id']);
    final version = _version(document['version']);
    final description = document['description'];
    if (document.containsKey('description') &&
        (description is! String || description.trim().isEmpty)) {
      throw const FormatException(
        'Profile description must be a nonempty string.',
      );
    }

    final constraints = <String, Object?>{};
    for (final field in ['dart_sdk', 'flutter_sdk']) {
      if (!document.containsKey(field)) continue;
      final normalized = Project.sdkConstraintEvidence(
        document[field],
        null,
      )['constraint'];
      if (normalized == null) {
        throw FormatException('Expected a valid SDK constraint in $field.');
      }
      constraints[field] = normalized;
    }

    final generators = _generatorMap(document['generators']);
    for (final definition in generators.values) {
      if (definition is! Map ||
          definition.containsKey('template') ||
          definition['content'] is! String ||
          (definition['content'] as String).trim().isEmpty) {
        throw const FormatException(
          'Installed profile generators require nonempty inline content.',
        );
      }
    }
    // Reuse the CLI's generator parser. Render-time variables and Dart code are
    // validated by the generation/write pipeline with the caller's real inputs.
    GenerationService(project.root, {
      'profile': id,
      'generators': generators,
    }).validateCatalogTemplates();

    final rules = _ruleList(document['rules']);
    for (final rule in rules) {
      _validateManifestRule(rule);
    }
    return {
      'schema_version': schema,
      'id': id,
      'version': version,
      if (description != null) 'description': description,
      ...constraints,
      'generators': generators,
      if (document.containsKey('infrastructure_roles'))
        'infrastructure_roles': normalizeProfileRoles(
          document['infrastructure_roles'],
        ),
      if (document.containsKey('api_widget_roles'))
        'api_widget_roles': normalizeApiWidgetRoles(
          document['api_widget_roles'],
        ),
      'rules': rules,
      'protected_paths': _protectedPaths(document['protected_paths']),
    };
  }

  List<Map<String, dynamic>> _ruleList(Object? value) {
    if (value == null) return [];
    if (value is! List ||
        value.any((entry) => entry is! Map<String, dynamic>)) {
      throw const FormatException('Profile rules must be a list of mappings.');
    }
    final rules = value.cast<Map<String, dynamic>>();
    // listRules validates structure and duplicate identifiers without evaluating
    // rules or inspecting project source.
    GuidanceService(project.root, {'rules': rules}).listRules();
    return rules;
  }

  static void _validateManifestRule(Map<String, dynamic> rule) {
    const common = {
      'id',
      'severity',
      'enforcement',
      'description',
      'scope',
      'exceptions',
    };
    if (rule['enforcement'] != 'deterministic') {
      _checkFields(rule, common, 'profile rule');
      return;
    }

    _checkFields(rule, {...common, 'validator', 'config'}, 'profile rule');
    final config = rule['config'] as Map;
    final fields = GuidanceService.validatorOptions(
      rule['validator'] as String,
    );
    _checkFields(config, fields, 'profile rule configuration');
  }

  static List<String> _protectedPaths(Object? value) {
    final paths = stringList(value, 'protected_paths');
    for (final path in paths) {
      validateRelativePath(path);
    }
    return paths;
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

  static Map<String, dynamic> _generatorMap(Object? value) {
    if (value == null) return {};
    if (value is! Map || value.keys.any((key) => key is! String)) {
      throw const FormatException('Profile generators must be a mapping.');
    }
    return value.cast<String, dynamic>();
  }

  /// Checks profile identity syntax independently of installed definitions.
  static bool isIdentifier(String value) => _id.stringMatch(value) == value;

  static String _profileId(Object? value) {
    if (value is! String || !isIdentifier(value)) {
      throw const FormatException('Expected a lowercase profile identifier.');
    }
    return value;
  }

  static String _version(Object? value) {
    if (value is! String || !isExactSemanticVersion(value)) {
      throw const FormatException(
        'Expected an exact semantic profile version.',
      );
    }
    return value;
  }

  static String _path(String id, String version) =>
      '$_directory/$id/$version.json';

  List<String> _entries(String path) {
    if (FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FormatException('Expected a profile catalog directory.');
    }
    return Directory(path)
        .listSync(followLinks: false)
        .map((entry) => p.basename(entry.path))
        .toList()
      ..sort();
  }

  File _regularFile(String relative) {
    final absolute = project.resolve(relative);
    if (FileSystemEntity.typeSync(absolute, followLinks: false) !=
        FileSystemEntityType.file) {
      throw FormatException('Expected a regular profile file at $relative.');
    }
    return File(absolute);
  }

  static Map<String, dynamic> _readRecord(File file, {int? maxBytes}) {
    final List<int> bytes;
    if (maxBytes == null) {
      bytes = file.readAsBytesSync();
    } else {
      final handle = file.openSync();
      try {
        bytes = handle.readSync(maxBytes + 1);
      } finally {
        handle.closeSync();
      }
      if (bytes.length > maxBytes) {
        throw const FormatException(
          'Profile record exceeds the discovery limit.',
        );
      }
    }
    // The reviver sees each property before duplicate keys are collapsed.
    var lostProperties = 0;
    final Object? decoded;
    try {
      decoded = jsonDecode(
        utf8.decode(bytes),
        reviver: (key, value) {
          if (key is String) lostProperties++;
          if (value is Map<String, dynamic>) lostProperties -= value.length;
          return value;
        },
      );
    } on FormatException {
      throw const FormatException('Invalid profile record JSON.');
    }
    if (decoded is! Map<String, dynamic> || lostProperties != 0) {
      throw const FormatException(
        'Expected a profile JSON object with unique keys.',
      );
    }
    return decoded;
  }
}
