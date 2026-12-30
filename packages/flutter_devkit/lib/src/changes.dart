import 'dart:io';

import 'package:path/path.dart' as p;

import 'project.dart';

enum CreateDestinationStatus { available, protected, occupied }

/// Preflights and creates files. Each target is reserved exclusively before
/// writing. Earlier files remain on disk if a later write fails.
final class CreateFiles {
  CreateFiles(this.project, {Iterable<String> protectedPaths = const []})
    : _protected = protectedPaths.map((path) => path.toLowerCase()).toSet();

  final Project project;
  final Set<String> _protected;

  /// Checks one destination without creating it. Unsafe paths fail resolution.
  CreateDestinationStatus destinationStatus(String relative) =>
      _destinationStatus(relative.toLowerCase(), project.resolve(relative));

  CreateDestinationStatus _destinationStatus(String key, String target) {
    if (_protected.any((root) => key == root || key.startsWith('$root/'))) {
      return CreateDestinationStatus.protected;
    }
    return FileSystemEntity.typeSync(target, followLinks: false) ==
            FileSystemEntityType.notFound
        ? CreateDestinationStatus.available
        : CreateDestinationStatus.occupied;
  }

  List<String> preflight(Iterable<String> paths, {String? publishLast}) {
    final names = <String>{};
    final parents = <String, String>{};
    final relativePaths = paths.toList()..sort();
    for (final relative in relativePaths) {
      final target = project.resolve(relative);
      final key = relative.toLowerCase();
      if (!names.add(key)) {
        throw FormatException('Output paths conflict: $relative');
      }
      switch (_destinationStatus(key, target)) {
        case CreateDestinationStatus.protected:
          throw FormatException('Output targets a protected path: $relative');
        case CreateDestinationStatus.occupied:
          throw FormatException('Output already exists: $relative');
        case CreateDestinationStatus.available:
          break;
      }
      final parentParts = relative.split('/')..removeLast();
      var parent = '';
      for (final part in parentParts) {
        parent = parent.isEmpty ? part : '$parent/$part';
        final parentKey = parent.toLowerCase();
        final spelling = parents.putIfAbsent(parentKey, () => parent);
        if (spelling != parent) {
          throw FormatException(
            'Output directories differ only by case: $spelling and $parent',
          );
        }
        if (names.contains(parentKey)) {
          throw FormatException('Output overlaps a parent path: $relative');
        }
      }
    }
    // The original spelling's sort order may place an upper-case child before
    // its lower-case parent on a case-insensitive filesystem.
    for (final key in names) {
      for (var i = key.indexOf('/'); i != -1; i = key.indexOf('/', i + 1)) {
        if (names.contains(key.substring(0, i))) {
          throw FormatException('Output overlaps a parent path: $key');
        }
      }
    }
    if (publishLast != null) {
      if (!relativePaths.remove(publishLast)) {
        throw const FormatException(
          'Publication marker must be a planned file.',
        );
      }
      relativePaths.add(publishLast);
    }
    return relativePaths;
  }

  /// Calls [onCreated] after each successful, flushed file write.
  List<String> apply(
    Map<String, String> files, {
    void Function(String relative)? onCreated,
  }) => _write(
    preflight(files.keys),
    (file, relative) => file.writeAsStringSync(files[relative]!, flush: true),
    onCreated: onCreated,
  );

  /// Creates exact byte copies, publishing the discoverable marker last.
  List<String> applyBytes(
    Map<String, List<int>> files, {
    required String publishLast,
    void Function(String relative)? onCreated,
  }) => _write(
    preflight(files.keys, publishLast: publishLast),
    (file, relative) => file.writeAsBytesSync(files[relative]!, flush: true),
    onCreated: onCreated,
  );

  List<String> _write(
    List<String> paths,
    void Function(File file, String relative) write, {
    void Function(String relative)? onCreated,
  }) {
    final created = <String>[];
    for (final relative in paths) {
      try {
        final target = project.resolve(relative);
        Directory(p.dirname(target)).createSync(recursive: true);
        final file = File(project.resolve(relative));
        file.createSync(exclusive: true);
        created.add(relative);
        write(file, relative);
        onCreated?.call(relative);
      } on FileSystemException catch (error) {
        throw WriteFailure(relative, created, error.osError?.message);
      } on FormatException catch (error) {
        throw WriteFailure(relative, created, error.message);
      }
    }
    return created;
  }
}

final class WriteFailure implements Exception {
  WriteFailure(
    this.path,
    List<String> created,
    this.reason, {
    this.transactionId,
  }) : created = List.unmodifiable(created);

  final String path;
  final List<String> created;
  final String? reason;
  final String? transactionId;
}

Future<Map<String, String>> formatDartFiles(
  Map<String, String> draft, {
  void Function(Directory)? validateStage,
}) async {
  final files = Map<String, String>.of(draft);
  if (validateStage != null &&
      (files.isEmpty || files.keys.any((path) => !path.endsWith('.dart')))) {
    throw const FormatException(
      'Staged generator checks require Dart outputs.',
    );
  }
  if (!files.keys.any((path) => path.endsWith('.dart'))) return files;
  final stage = Directory.systemTemp.createTempSync('devkit-format-');
  try {
    for (final entry in files.entries.where(
      (entry) => entry.key.endsWith('.dart'),
    )) {
      final parts = validateRelativePath(entry.key);
      final file = File(p.joinAll([stage.path, ...parts]));
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(entry.value);
    }
    final result = await Process.run(Platform.resolvedExecutable, [
      'format',
      stage.path,
    ]);
    if (result.exitCode != 0) {
      throw const FormatException(
        'Generated Dart could not be formatted. Check the source template.',
      );
    }
    validateStage?.call(stage);
    for (final path in files.keys.where((path) => path.endsWith('.dart'))) {
      files[path] = File(p.joinAll([stage.path, ...path.split('/')]))
          .readAsStringSync();
    }
    return files;
  } finally {
    stage.deleteSync(recursive: true);
  }
}
