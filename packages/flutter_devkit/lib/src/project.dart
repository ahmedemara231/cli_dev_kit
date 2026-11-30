import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

const configurationFile = 'devkit.yaml';
const maxProjectDocumentBytes = 16 * 1024 * 1024;

Map<String, dynamic> readYamlObject(
  File file, {
  bool boundExpandedText = false,
}) {
  final name = p.basename(file.path);
  if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
      FileSystemEntityType.file) {
    throw FormatException('Expected a regular document for $name.');
  }
  final input = file.openSync();
  final List<int> bytes;
  try {
    bytes = input.readSync(maxProjectDocumentBytes + 1);
  } finally {
    input.closeSync();
  }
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

  bool get initialized =>
      FileSystemEntity.typeSync(
        p.join(path, configurationFile),
        followLinks: false,
      ) ==
      FileSystemEntityType.file;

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
    final config = readYamlObject(file);
    if (config['schema_version'] != 1) {
      throw const FormatException(
        'Unsupported devkit.yaml schema_version. Expected 1.',
      );
    }
    if (config['profile'] is! String ||
        !RegExp(r'^[a-z][a-z0-9_-]*$').hasMatch(config['profile'] as String)) {
      throw const FormatException(
        'devkit.yaml profile must be a profile identifier.',
      );
    }
    final roots = config['infrastructure_roots'];
    if (roots != null) {
      for (final relative in stringList(roots, 'infrastructure_roots')) {
        resolve(relative);
      }
    }
    for (final relative in stringList(
      config['protected_paths'],
      'protected_paths',
    )) {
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
