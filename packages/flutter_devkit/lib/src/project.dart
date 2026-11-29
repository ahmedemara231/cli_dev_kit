import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

const configurationFile = 'devkit.yaml';

Map<String, dynamic> readYamlObject(File file) {
  final value = loadYaml(file.readAsStringSync());
  if (value is! Map) {
    throw FormatException('${p.basename(file.path)} must contain a mapping.');
  }
  return _normalizeYaml(value) as Map<String, dynamic>;
}

Object? _normalizeYaml(Object? value) {
  return switch (value) {
    Map() => <String, dynamic>{
        for (final entry in value.entries)
          _yamlKey(entry.key): _normalizeYaml(entry.value),
      },
    List() => [for (final item in value) _normalizeYaml(item)],
    null || String() || num() || bool() => value,
    _ => throw const FormatException('Unsupported YAML value.'),
  };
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
          'Project directory does not exist: ${directory.path}');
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

  bool get initialized =>
      FileSystemEntity.typeSync(
        p.join(path, configurationFile),
        followLinks: false,
      ) ==
      FileSystemEntityType.file;

  Map<String, dynamic> config({bool required = true}) {
    final file = File(resolve(configurationFile));
    if (!file.existsSync()) {
      if (required) {
        throw const FormatException('Run devkit init in the project first.');
      }
      return {};
    }
    final config = readYamlObject(file);
    if (config['schema_version'] != 1) {
      throw const FormatException(
          'Unsupported devkit.yaml schema_version. Expected 1.');
    }
    if (config['profile'] is! String ||
        !RegExp(r'^[a-z][a-z0-9_-]*$').hasMatch(config['profile'] as String)) {
      throw const FormatException(
          'devkit.yaml profile must be a profile identifier.');
    }
    final roots = config['infrastructure_roots'];
    if (roots != null) {
      for (final relative in stringList(roots, 'infrastructure_roots')) {
        resolve(relative);
      }
    }
    for (final relative
        in stringList(config['protected_paths'], 'protected_paths')) {
      validateRelativePath(relative);
    }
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
            'Project path crosses a symbolic link: $relative');
      }
      if (i + 1 < parts.length &&
          type != FileSystemEntityType.directory &&
          type != FileSystemEntityType.notFound) {
        throw FormatException(
            'A parent of the project path is not a directory: $relative');
      }
    }
    return current;
  }
}

List<String> validateRelativePath(String relative) {
  final parts = relative.split('/');
  final reserved = RegExp(
    r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$)',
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
