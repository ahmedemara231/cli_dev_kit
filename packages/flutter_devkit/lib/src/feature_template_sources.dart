import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'project.dart';
import 'security.dart';
import 'snapshot_reader.dart';

/// Selects a named feature without guessing a custom architecture or emitting
/// its implementation. Non-Dart files are never read.
final class FeatureTemplateSources {
  FeatureTemplateSources(this.project);

  final Project project;
  static const _invalid = FormatException(
    'Choose an exact project feature directory with safe, bounded Dart sources.',
  );
  static const _limit = FormatException(
    'Feature review exceeds its traversal or source limits.',
  );
  static final _name = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');

  Future<Map<String, Object?>> review(String feature, String parent) async {
    if (!_name.hasMatch(feature)) throw _invalid;
    final directory = '$parent/$feature';
    try {
      final components = _safePath(directory);
      var budget = 4096;
      // Require exact case even on case-insensitive hosts.
      var current = project.path;
      for (final part in components) {
        var found = false;
        await for (final entry in Directory(current).list(followLinks: false)) {
          if (--budget < 0) throw _limit;
          if (p.basename(entry.path) == part) {
            if (entry is! Directory) throw _invalid;
            found = true;
          }
        }
        if (!found) throw _invalid;
        current = p.join(current, part);
      }

      final pending = [directory];
      final paths = <String>[];
      final seen = <String>{};
      while (pending.isNotEmpty) {
        final relative = pending.removeLast();
        final root = Directory(project.resolve(relative));
        await for (final entry in root.list(followLinks: false)) {
          if (--budget < 0) throw _limit;
          final path = '$relative/${p.basename(entry.path)}';
          if (entry is Link) throw _invalid;
          if (entry is File && !path.endsWith('.dart')) continue;
          _safePath(path);
          if (!seen.add(path.toLowerCase())) throw _invalid;
          if (entry is Directory) {
            pending.add(path);
          } else if (entry is File) {
            if (paths.length >= 128) throw _limit;
            paths.add(path);
          } else {
            throw _invalid;
          }
        }
      }
      if (paths.isEmpty) throw _invalid;
      paths.sort();
      var remaining = maxProjectDocumentBytes;
      final sources = <Map<String, Object?>>[];
      for (final path in paths) {
        final snapshot = readSnapshotRecord(
          project,
          path,
          (bytes) {
            final text = utf8.decode(bytes);
            if (text.trim().isEmpty ||
                text.contains('{{') ||
                containsRecognizedCredential(text)) {
              throw _invalid;
            }
            remaining -= bytes.length;
            return {'path': path, 'bytes': bytes.length};
          },
          _invalid,
          maxBytes: remaining,
        );
        sources.add({...snapshot.record, 'sha256': snapshot.sha256});
      }
      return {
        'feature': feature,
        'directory': directory,
        'sources': sources,
        'source_sha256': sha256
            .convert(utf8.encode(jsonEncode(sources)))
            .toString(),
      };
    } on FileSystemException {
      throw _invalid;
    } on FormatException catch (error) {
      if (identical(error, _limit)) rethrow;
      // Do not echo a discovered file name or invalid source content.
      throw _invalid;
    }
  }

  static List<String> _safePath(String relative) {
    final components = validateRelativePath(relative);
    if (components.length > 32 || relative.length > 4096) throw _limit;
    if (components.any((part) => part.startsWith('.')) ||
        containsRecognizedCredential(relative)) {
      throw _invalid;
    }
    return components;
  }
}
