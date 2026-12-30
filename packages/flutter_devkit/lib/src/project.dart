import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:pub_semver/pub_semver.dart';
import 'package:yaml/yaml.dart';

const configurationFile = 'devkit.yaml';
final profileIdentifierPattern = RegExp(r'^[a-z][a-z0-9_-]*$');
const maxProjectDocumentBytes = 16 * 1024 * 1024;

Map<String, dynamic> readYamlObject(
  File file, {
  bool boundExpandedText = false,
  int maxBytes = maxProjectDocumentBytes,
}) {
  final name = p.basename(file.path);
  if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
      FileSystemEntityType.file) {
    throw FormatException('Expected a regular document for $name.');
  }
  final input = file.openSync();
  final List<int> bytes;
  try {
    bytes = input.readSync(maxBytes + 1);
  } finally {
    input.closeSync();
  }
  if (bytes.length > maxBytes) {
    throw FormatException('$name exceeds the document size limit.');
  }
  return decodeProjectYamlObject(
    bytes,
    name,
    boundExpandedText: boundExpandedText,
  );
}

/// Decodes retained bytes with the project document size and structure limits.
Map<String, dynamic> decodeProjectYamlObject(
  List<int> bytes,
  String name, {
  required bool boundExpandedText,
}) {
  if (bytes.length > maxProjectDocumentBytes) {
    throw FormatException('$name exceeds the document size limit.');
  }
  final value = loadYaml(utf8.decode(bytes));
  if (value is! Map) {
    throw FormatException('$name must contain a mapping.');
  }
  return normalizeProjectDocument(value, boundExpandedText: boundExpandedText);
}

/// Applies the project document structure budget and optional expanded text
/// budget to a decoded or newly assembled document.
Map<String, dynamic> normalizeProjectDocument(
  Map<Object?, Object?> document, {
  bool boundExpandedText = false,
}) {
  var remaining = 500000;
  var textRemaining = maxProjectDocumentBytes;
  String checkText(String value) {
    if (boundExpandedText) {
      textRemaining -= value.length;
      if (textRemaining < 0) {
        throw const FormatException(
          'Expanded document text exceeds its limit.',
        );
      }
    }
    return value;
  }

  Object? normalize(Object? item, int depth) {
    if (depth > 96 || remaining-- <= 0) {
      throw const FormatException(
        'Expanded document structure exceeds its limit.',
      );
    }
    return switch (item) {
      Map() => <String, dynamic>{
        for (final entry in item.entries)
          checkText(_yamlKey(entry.key)): normalize(entry.value, depth + 1),
      },
      List() => [for (final child in item) normalize(child, depth + 1)],
      num() when !item.isFinite => throw const FormatException(
        'Document numbers must be finite.',
      ),
      String() => checkText(item),
      null || num() || bool() => item,
      _ => throw const FormatException('Unsupported YAML value.'),
    };
  }

  return normalize(document, 0) as Map<String, dynamic>;
}

bool sameProjectValue(Object? before, Object? after) {
  if (before is Map && after is Map) {
    return before.length == after.length &&
        before.entries.every(
          (entry) =>
              after.containsKey(entry.key) &&
              sameProjectValue(entry.value, after[entry.key]),
        );
  }
  if (before is List && after is List) {
    if (before.length != after.length) return false;
    for (var index = 0; index < before.length; index++) {
      if (!sameProjectValue(before[index], after[index])) return false;
    }
    return true;
  }
  return before == after;
}

String _yamlKey(Object? key) {
  if (key is String) return key;
  throw const FormatException('YAML mapping keys must be strings.');
}

final class Project {
  Project._(this.root);

  factory Project.find({String? path, Directory? start}) {
    var directory = Directory(path ?? (start ?? Directory.current).path);
    if (!directory.existsSync()) {
      throw FormatException(
        'Project directory does not exist: ${directory.path}',
      );
    }
    directory = Directory(directory.resolveSymbolicLinksSync());
    final initial = directory;
    if (path == null) {
      while (true) {
        if (File(p.join(directory.path, configurationFile)).existsSync() ||
            File(p.join(directory.path, 'pubspec.yaml')).existsSync()) {
          break;
        }
        final parent = directory.parent;
        if (parent.path == directory.path) {
          directory = initial;
          break;
        }
        directory = parent;
      }
    }
    return Project._(directory);
  }

  final Directory root;

  String get path => root.path;

  static String get runningDartVersion => Platform.version.split(' ').first;

  bool get initialized =>
      FileSystemEntity.typeSync(
        p.join(path, configurationFile),
        followLinks: false,
      ) ==
      FileSystemEntityType.file;

  /// Observes package identity and existing directories for init's review.
  Future<Map<String, Object?>> initializationEvidence() async => {
    'manifest': await _initializationManifest(),
    'platform_directories': platformDirectories(),
    'infrastructure_candidates': infrastructureCandidates(),
  };

  static const platformNames = [
    'android',
    'ios',
    'linux',
    'macos',
    'web',
    'windows',
  ];

  /// Reports observed local platform directories, excluding linked targets.
  List<String> platformDirectories() => observedPlatforms(root);

  static List<String> observedPlatforms(Directory root) => [
    for (final name in platformNames)
      if (FileSystemEntity.typeSync(
            p.join(root.path, name),
            followLinks: false,
          ) ==
          FileSystemEntityType.directory)
        name,
  ];

  static final _packageName = RegExp(r'^[a-z_][a-z0-9_]{0,63}(?![\s\S])');

  Future<Map<String, Object?>> _initializationManifest() async {
    const unavailable = {'status': 'unavailable'};
    try {
      final manifest = readYamlObject(
        File(resolve('pubspec.yaml')),
        boundExpandedText: true,
      );
      final name = manifest['name'];
      if (name is! String || !_packageName.hasMatch(name)) return unavailable;

      final flutter = _flutterSdkDeclared(manifest);
      final workspace = manifest['workspace'];
      final environment = manifest['environment'];
      final declarationValid =
          workspace is List &&
          workspace.every((member) => member is String && member.isNotEmpty);
      return {
        'status': 'available',
        'name': name,
        if (flutter != null) 'flutter_sdk_declared': flutter,
        if (environment is Map && environment.containsKey('sdk'))
          'dart_sdk': dartSdkConstraintEvidence(environment['sdk']),
        if (!manifest.containsKey('workspace'))
          'workspace_declared': false
        else if (declarationValid)
          'workspace_declared': true,
        if (declarationValid) 'workspace': await _workspaceEvidence(workspace),
        if (manifest['resolution'] == 'workspace')
          'workspace_resolution_declared': true,
      };
    } on FormatException {
      return unavailable;
    } on FileSystemException {
      return unavailable;
    } on StackOverflowError {
      return unavailable;
    }
  }

  static const _maxWorkspaceMembers = 64;
  static final _workspaceWildcard = RegExp(r'[*?\[\]{}]');
  static const _workspaceLimit = {
    'status': 'unavailable',
    'reason': 'member_limit',
    'limit': _maxWorkspaceMembers,
  };

  Future<Map<String, Object?>> _workspaceEvidence(
    List<Object?> declarations,
  ) async {
    if (declarations.length > _maxWorkspaceMembers) return _workspaceLimit;
    final members = <Map<String, Object?>>[];
    final seen = <String>{};
    final expanded = <String>{};
    var unresolved = 0;
    var count = 0;
    for (final declaration in declarations.cast<String>()) {
      List<String> paths;
      try {
        if (declaration.length > 240 ||
            declaration.split('/').length > 16 ||
            !expanded.add(declaration.toLowerCase())) {
          unresolved++;
          continue;
        }
        paths = await _workspacePaths(declaration);
      } on FormatException {
        unresolved++;
        continue;
      } on FileSystemException {
        unresolved++;
        continue;
      }
      if (paths.isEmpty) {
        unresolved++;
        continue;
      }
      count += paths.length;
      if (count > _maxWorkspaceMembers) return _workspaceLimit;
      for (final path in paths) {
        if (!seen.add(path.toLowerCase())) {
          unresolved++;
          continue;
        }
        try {
          members.add(_workspaceMember(path));
        } on FormatException {
          unresolved++;
        } on FileSystemException {
          unresolved++;
        } on StackOverflowError {
          unresolved++;
        }
      }
    }
    return {
      'status':
          unresolved != 0 ||
              members.any((row) => row['status'] == 'unavailable')
          ? 'partial'
          : 'available',
      'members': members,
      'unresolved_count': unresolved,
    };
  }

  Future<List<String>> _workspacePaths(String declaration) async {
    if (!_workspaceWildcard.hasMatch(declaration)) return [declaration];
    if (!declaration.endsWith('/*')) return [];
    final prefix = declaration.substring(0, declaration.length - 2);
    if (_workspaceWildcard.hasMatch(prefix)) return [];
    final parent = Directory(resolve(prefix));
    final entries = await parent
        .list(followLinks: false)
        .take(_maxWorkspaceMembers + 1)
        .toList();
    if (entries.length > _maxWorkspaceMembers) return [];
    return [
      for (final directory in entries.whereType<Directory>())
        '$prefix/${p.basename(directory.path)}',
    ]..sort();
  }

  Map<String, Object?> _workspaceMember(String relative) {
    if (relative.length > 240) {
      throw const FormatException('Workspace member path exceeds its limit.');
    }
    final directory = resolve(relative);
    final file = File(resolve('$relative/pubspec.yaml'));
    if (FileSystemEntity.typeSync(directory, followLinks: false) !=
            FileSystemEntityType.directory ||
        FileSystemEntity.typeSync(file.path, followLinks: false) !=
            FileSystemEntityType.file) {
      return {'path': relative, 'status': 'unavailable'};
    }
    final member = readYamlObject(
      file,
      boundExpandedText: true,
      maxBytes: 64 * 1024,
    );
    final name = member['name'];
    return {
      'path': relative,
      'status': name is String && _packageName.hasMatch(name)
          ? 'observed'
          : 'unavailable',
      if (name is String && _packageName.hasMatch(name)) 'name': name,
      if (member['resolution'] == 'workspace')
        'workspace_resolution_declared': true,
    };
  }

  static Map<String, Object?> dartSdkConstraintEvidence(Object? raw) =>
      sdkConstraintEvidence(raw, runningDartVersion);

  static Map<String, Object?> sdkConstraintEvidence(
    Object? raw,
    String? version,
  ) {
    const unavailable = {'status': 'unavailable'};
    if (raw is! String || raw.isEmpty || raw.length > 256) return unavailable;
    final VersionConstraint constraint;
    try {
      constraint = VersionConstraint.parse(raw);
    } on FormatException {
      return unavailable;
    }
    final evidence = {'constraint': constraint.toString()};
    try {
      final runtime = version == null ? null : Version.parse(version);
      return {
        ...evidence,
        'status': runtime == null
            ? 'unavailable'
            : constraint.allows(runtime)
            ? 'compatible'
            : 'incompatible',
      };
    } on FormatException {
      return {...evidence, ...unavailable};
    }
  }

  static bool? _flutterSdkDeclared(Map<String, dynamic> manifest) {
    var identifiable = true;
    for (final field in ['dependencies', 'dev_dependencies']) {
      if (!manifest.containsKey(field)) continue;
      final dependencies = manifest[field];
      if (dependencies is! Map) {
        identifiable = false;
        continue;
      }
      for (final dependency in dependencies.values.whereType<Map>()) {
        if (!dependency.containsKey('sdk')) continue;
        final sdk = dependency['sdk'];
        if (sdk == 'flutter') return true;
        if (sdk is! String) identifiable = false;
      }
    }
    return identifiable ? false : null;
  }

  /// Suggests existing project-relative infrastructure directories for review.
  /// Checks the types of common paths under `lib` and `lib/src`.
  List<String> infrastructureCandidates() {
    const names = ['common', 'config', 'core', 'shared', 'shared_widgets'];
    final candidates = <String>[];
    for (final parent in ['lib', 'lib/src']) {
      for (final name in names) {
        final relative = '$parent/$name';
        final String absolute;
        try {
          absolute = resolve(relative);
        } on FormatException {
          // A linked path or non-directory parent is ineligible.
          continue;
        }
        if (FileSystemEntity.typeSync(absolute, followLinks: false) ==
            FileSystemEntityType.directory) {
          candidates.add(relative);
        }
      }
    }
    return candidates..sort();
  }

  Map<String, dynamic> config({bool required = true}) {
    final file = File(resolve(configurationFile));
    if (!file.existsSync()) {
      if (required) {
        throw const FormatException('Run devkit init in the project first.');
      }
      return {};
    }
    return _validateConfig(readYamlObject(file));
  }

  static const _invalidCandidatePath = FormatException(
    'Expected a readable, regular project-relative configuration candidate file.',
  );

  /// Reads one explicitly selected project-local configuration for validation.
  Map<String, dynamic> configCandidate(String relative) {
    final String path;
    try {
      path = resolve(relative);
      if (FileSystemEntity.typeSync(path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw _invalidCandidatePath;
      }
    } on FormatException {
      throw _invalidCandidatePath;
    } on FileSystemException {
      throw _invalidCandidatePath;
    }
    return _parseConfigCandidate(
      () => readYamlObject(File(path), boundExpandedText: true),
    );
  }

  /// Validates the exact candidate bytes already captured for review.
  Map<String, dynamic> configCandidateBytes(List<int> bytes) =>
      _parseConfigCandidate(
        () => decodeProjectYamlObject(
          bytes,
          'Configuration candidate',
          boundExpandedText: true,
        ),
      );

  Map<String, dynamic> _parseConfigCandidate(
    Map<String, dynamic> Function() decode,
  ) {
    final Map<String, dynamic> config;
    const invalidDocument = FormatException(
      'Configuration candidate must contain a bounded YAML mapping.',
    );
    try {
      config = decode();
    } on YamlException {
      throw YamlException('Invalid YAML syntax.', null);
    } on FormatException {
      throw invalidDocument;
    } on FileSystemException {
      throw _invalidCandidatePath;
    } on StackOverflowError {
      throw invalidDocument;
    }
    return _validateConfig(config, redactPaths: true);
  }

  Map<String, dynamic> _validateConfig(
    Map<String, dynamic> config, {
    bool redactPaths = false,
  }) {
    if (config['schema_version'] != 1) {
      throw const FormatException(
        'Unsupported devkit.yaml schema_version. Expected 1.',
      );
    }
    if (config['profile'] is! String ||
        !profileIdentifierPattern.hasMatch(config['profile'] as String)) {
      throw const FormatException(
        'devkit.yaml profile must be a profile identifier.',
      );
    }
    void checkPaths(String field, void Function(String) validate) {
      for (final relative in stringList(config[field], field)) {
        try {
          validate(relative);
        } on Exception catch (error) {
          if (!redactPaths ||
              (error is! FormatException && error is! FileSystemException)) {
            rethrow;
          }
          throw FormatException(
            '$field contains an unsafe project-relative path.',
          );
        }
      }
    }

    checkPaths('infrastructure_roots', resolve);
    checkPaths('protected_paths', validateRelativePath);
    return config;
  }

  String resolve(String relative) {
    final parts = validateRelativePath(relative);
    var current = path;
    for (var i = 0; i < parts.length; i++) {
      current = p.join(current, parts[i]);
      final type = FileSystemEntity.typeSync(current, followLinks: false);
      if (type == FileSystemEntityType.link) {
        throw FormatException(
          'Project path crosses a symbolic link: $relative',
        );
      }
      if (i + 1 < parts.length &&
          type != FileSystemEntityType.directory &&
          type != FileSystemEntityType.notFound) {
        throw FormatException(
          'A parent of the project path is not a directory: $relative',
        );
      }
    }
    return current;
  }
}

List<String> validateRelativePath(String relative) {
  final parts = relative.split('/');
  final reserved = RegExp(
    r'^(con|prn|aux|nul|com[1-9¹²³]|lpt[1-9¹²³])(?:\.|$)',
    caseSensitive: false,
  );
  if (parts.any(
    (part) =>
        part.isEmpty ||
        part == '.' ||
        part == '..' ||
        part.endsWith('.') ||
        part.endsWith(' ') ||
        part.toLowerCase() == '.git' ||
        RegExp(r'[\x00-\x1f<>:"\\|?*]').hasMatch(part) ||
        reserved.hasMatch(part),
  )) {
    throw FormatException('Expected a safe project-relative path: $relative');
  }
  return parts;
}

List<String> stringList(Object? value, String field) {
  if (value == null) return [];
  if (value is! List || value.any((item) => item is! String || item.isEmpty)) {
    throw FormatException('$field must be a sequence of nonempty strings.');
  }
  return value.cast<String>();
}
